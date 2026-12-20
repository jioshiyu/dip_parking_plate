function [bbox, best_scale, best_corr] = plate_match_multiscale(roi_gray, template_gray)
%多尺度模板匹配：解决车距变化导致车牌大小不一的问题
%输出: bbox [x, y, w, h]（相对于 roi_gray 的坐标），best_scale, best_corr

    scales = 0.7:0.1:1.5;   %模板缩放范围，覆盖近/中/远距离
    best_corr = -inf;
    best_bbox = [];
    best_scale = 1;
    
    [rh, rw] = size(roi_gray);
    
    for idx = 1:length(scales)
        s = scales(idx);
        templ_resized = imresize(template_gray, s);
        [th, tw] = size(templ_resized);
        
        %跳过比搜索图还大的尺度
        if th > rh || tw > rw
            continue;
        end
        
        corr = normxcorr2(templ_resized, roi_gray);
        [max_val, max_idx] = max(corr(:));
        
        if max_val > best_corr
            best_corr = max_val;
            best_scale = s;
            [ypeak, xpeak] = ind2sub(size(corr), max_idx);
            x = xpeak - tw + 1;
            y = ypeak - th + 1;
            best_bbox = [x, y, tw, th];
        end
    end
    
    %可信度过滤：匹配分数太低则认为失败
    if best_corr < 0.45
        bbox = [];
    else
        bbox = best_bbox;
    end
end