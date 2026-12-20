function occupied = parking_judge(roi_edge, gray_img, mask, varargin)
    p = inputParser;
    addParameter(p, 'method', 'edge_density', @ischar);
    parse(p, varargin{:});
    
    total_pixels = sum(mask(:));
    if total_pixels == 0
        occupied = false;
        return;
    end
    
    %1. 边缘密度（原有特征）
    edge_density = sum(roi_edge(:)) / total_pixels;
    
    %2. 亮度方差（空车位地面均匀→方差小；有车纹理丰富→方差大）
    roi_gray = double(gray_img) .* double(mask);
    mean_val = sum(roi_gray(:)) / total_pixels;
    variance = sum((roi_gray(:) - mean_val).^2 .* double(mask(:))) / total_pixels;
    
    %3. 自适应阈值（根据全局亮度动态调整）
    global_mean = mean(double(gray_img(:)));
    base_thresh = 0.03 + 0.04 * (global_mean / 128);   %128 为中间灰度
    base_thresh = min(max(base_thresh, 0.02), 0.10);   %限制在 [0.02, 0.10]
    
    %4. 联合打分（边缘密度权重 0.6，方差权重 0.4）
    %variance 经验范围：空车位 100~800，有车 3000~15000
    norm_var = min(variance / 6000, 1.5);   %归一化并封顶
    score = edge_density * 0.6 + norm_var * 0.4;
    
    occupied = score > base_thresh;
    
    %调试输出（看控制台，根据实际数据微调权重/阈值）
    fprintf('车位判断: 边缘密度=%.4f | 方差=%.1f | 归一化方差=%.3f | 阈值=%.4f | 得分=%.4f | 占用=%d\n', ...
        edge_density, variance, norm_var, base_thresh, score, occupied);
end