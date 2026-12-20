function edge_map = edge_detection(img, method)
    switch method
        case 'sobel'
            edge_map = edge(img, 'sobel', 0.05);
            
        case 'canny'
            %自适应双阈值：根据图像梯度中位数动态计算
            %避免白天/夜间/阴天使用同一套固定阈值
            gx = imfilter(double(img), fspecial('sobel')', 'replicate');
            gy = imfilter(double(img), fspecial('sobel'),  'replicate');
            mag  = sqrt(gx.^2 + gy.^2);
            med  = median(mag(:));      %梯度中位数（比均值更抗噪）
            mx   = max(mag(:));
            if mx == 0, mx = 1; end
            
            %低阈值：基于中位数，保底 0.015，封顶 0.12
            low  = max(0.015, (med / mx) * 1.2);
            low  = min(low, 0.12);
            %高阈值：经典 3 倍关系，封顶 0.35
            high = min(0.35, low * 3);
            
            edge_map = edge(img, 'canny', [low, high]);
            
        otherwise
            error('unknown method');
    end
end