function [bbox, debug_info] = plate_extract_v2(roi_rgb, spot_id, out_dir)
    [H, W, ~] = size(roi_rgb);
    total_area = H * W;
    bbox = [];
    debug_info = struct('method', 'none', 'best_score', 0, 'reason', '');
    
    if H < 30 || W < 60, return; end
    
    hsv = rgb2hsv(roi_rgb);
    h = hsv(:,:,1); s = hsv(:,:,2); v = hsv(:,:,3);
    
    mask_color = (h > 0.55 & h < 0.68) & (s > 0.25 & s < 0.90) & (v > 0.20 & v < 0.92);
    mask_clean = bwareaopen(mask_color, 15);
    
    y_start = max(1, round(H*0.40));
    y_end   = min(H, round(H*0.70));
    mask_roi = mask_clean(y_start:y_end, :);
    
    col_sum = sum(double(mask_roi), 1);
    
    %提高阈值，减少碎片平台
    min_val = 4;
    min_width = 40;
    
    platforms = [];
    i = 1;
    while i <= length(col_sum)
        if col_sum(i) >= min_val
            start_idx = i;
            while i <= length(col_sum) && col_sum(i) >= min_val
                i = i + 1;
            end
            end_idx = i - 1;
            width = end_idx - start_idx + 1;
            peak_val = max(col_sum(start_idx:end_idx));
            
            if width >= min_width
                platforms = [platforms; start_idx, end_idx, width, peak_val];
            end
        else
            i = i + 1;
        end
    end
    
    if isempty(platforms)
        fprintf('车位 %d: 无合格平台区\n', spot_id);
        return;
    end
    
    candidates = [];
    
    for p = 1:size(platforms, 1)
        left = platforms(p, 1);
        right = platforms(p, 2);
        
        %精确定位：在平台范围内，找原始颜色掩膜的密集子区
        local_color = mask_roi(:, left:right);
        col_sum_local = sum(double(local_color), 1);
        [local_peak, local_idx] = max(col_sum_local);
        
        %从子峰值向左右扩展
        local_th = max(2, local_peak * 0.25);
        l_bound = local_idx;
        while l_bound > 1 && col_sum_local(l_bound) >= local_th, l_bound = l_bound - 1; end
        r_bound = local_idx;
        while r_bound < length(col_sum_local) && col_sum_local(r_bound) >= local_th, r_bound = r_bound + 1; end
        
        cand_w = r_bound - l_bound + 1;
        cand_x = left + l_bound - 1;
        
        %垂直方向
        roi_cols = mask_roi(:, cand_x:(cand_x+cand_w-1));
        row_sum = sum(double(roi_cols), 2);
        
        min_rval = 2;
        r_platforms = [];
        j = 1;
        while j <= length(row_sum)
            if row_sum(j) >= min_rval
                r_start = j;
                while j <= length(row_sum) && row_sum(j) >= min_rval
                    j = j + 1;
                end
                r_end = j - 1;
                r_width = r_end - r_start + 1;
                if r_width >= 8
                    r_platforms = [r_platforms; r_start, r_end, r_width];
                end
            else
                j = j + 1;
            end
        end
        
        if isempty(r_platforms), continue; end
        
        [~, best_r] = max(r_platforms(:, 3));
        top = r_platforms(best_r, 1);
        bottom = r_platforms(best_r, 2);
        cand_h = bottom - top + 1;
        cand_y = y_start + top - 1;
        
        ar = cand_w / cand_h;
        area_ratio = (cand_w * cand_h) / total_area;
        cy = cand_y + cand_h/2;
        y_ratio = cy / H;
        cx = cand_x + cand_w/2;
        x_ratio = cx / W;
        
        fprintf('  平台%d: x=%d,y=%d,w=%d,h=%d,ar=%.2f,y=%.2f,area_ratio=%.4f\n', ...
            p, cand_x, cand_y, cand_w, cand_h, ar, y_ratio, area_ratio);
        
        if ar < 2.0 || ar > 8.0, continue; end
        if cand_w < 50 || cand_h < 12, continue; end
        if cand_w > 200 || cand_h > 60, continue; end
        if area_ratio < 0.005 || area_ratio > 0.08, continue; end
        if y_ratio < 0.40 || y_ratio > 0.70, continue; end
        if x_ratio < 0.15 || x_ratio > 0.85, continue; end
        
        score = max(0, 1 - abs(ar - 3.5)/2.0) * 30;
        score = score + max(0, 1 - abs(y_ratio - 0.55)/0.15) * 25;
        score = score + max(0, 1 - abs(cand_w - 140)/60) * 25;
        
        candidates = [candidates, struct('x', cand_x, 'y', cand_y, 'w', cand_w, 'h', cand_h, ...
            'ar', ar, 'y_ratio', y_ratio, 'score', score)];
        
        fprintf('  -> 合格候选: score=%.1f\n', score);
    end
    
    if isempty(candidates)
        fprintf('车位 %d: 无合格候选\n', spot_id);
        return;
    end
    
    [~, idx] = sort([candidates.score], 'descend');
    best = candidates(idx(1));
    
    if best.score < 20
        fprintf('车位 %d: 最佳候选得分%.1f过低\n', spot_id, best.score);
        return;
    end
    
    %外扩 5%
    pad_x = round(best.w * 0.05);
    pad_y = round(best.h * 0.05);
    new_x = max(1, best.x - pad_x);
    new_y = max(1, best.y - pad_y);
    new_w = min(W - new_x + 1, best.w + 2*pad_x);
    new_h = min(H - new_y + 1, best.h + 2*pad_y);
    
    bbox = [new_x, new_y, new_w, new_h];
    debug_info.method = 'platform_refined';
    debug_info.best_score = best.score;
    
    fprintf('车位 %d: 选中平台%d, bbox=[%d,%d,%d,%d], ar=%.2f, y=%.2f, score=%.1f\n', ...
        spot_id, idx(1), new_x, new_y, new_w, new_h, best.ar, best.y_ratio, best.score);
    
    if ~isempty(out_dir)
        fig = figure('Visible', 'off');
        imshow(roi_rgb); hold on;
        rectangle('Position', bbox, 'EdgeColor', 'r', 'LineWidth', 2);
        text(new_x, new_y-5, sprintf('ar=%.2f,y=%.2f', best.ar, best.y_ratio), 'Color', 'r', 'FontSize', 10);
        hold off;
        saveas(fig, fullfile(out_dir, sprintf('dbg_plate_detect.png')));
        close(fig);
    end
end