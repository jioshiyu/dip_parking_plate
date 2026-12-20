function bbox = plate_extract(roi_rgb)
    %固定阈值：适合蓝色车牌（可调整）
    hsv = rgb2hsv(roi_rgb);
    h = hsv(:,:,1);
    s = hsv(:,:,2);
    v = hsv(:,:,3);
    
    %蓝色车牌范围（可根据实际颜色微调）
    mask_color = (h > 0.5 & h < 0.7) & (s > 0.3) & (v > 0.3);
    
    %形态学处理
    se = strel('rectangle', [5, 15]);
    closed = imclose(mask_color, se);
    filled = imfill(closed, 'holes');
    
    stats = regionprops(filled, 'BoundingBox', 'Area');
    if isempty(stats)
        bbox = [];
        return;
    end
    
    [H, W] = size(mask_color);
    total_area = H * W;
    
    %筛选符合条件的连通域
    valid = [];
    for k = 1:length(stats)
        bb = stats(k).BoundingBox;
        w = bb(3); h = bb(4);
        if w < 20 || h < 10, continue; end
        ar = w / h;
        area_ratio = stats(k).Area / total_area;
        cy = bb(2) + h/2;
        if ar > 2 && ar < 5 && area_ratio > 0.002 && area_ratio < 0.1 && cy > 0.3*H
            valid = bb;
            break;
        end
    end
    
    %如果颜色未检测到，尝试基于边缘密度的后备方案
    if isempty(valid)
        edge_map = edge(rgb2gray(roi_rgb), 'canny', [0.1, 0.2]);
        se = strel('rectangle', [5, 15]);
        closed = imclose(edge_map, se);
        filled = imfill(closed, 'holes');
        stats2 = regionprops(filled, 'BoundingBox', 'Area');
        for k = 1:length(stats2)
            bb = stats2(k).BoundingBox;
            w = bb(3); h = bb(4);
            if w < 20 || h < 10, continue; end
            ar = w / h;
            area_ratio = stats2(k).Area / total_area;
            if ar > 1.8 && ar < 6 && area_ratio > 0.005 && area_ratio < 0.1
                valid = bb;
                fprintf('使用边缘检测后备方案提取车牌\n');
                break;
            end
        end
    end
    
    bbox = valid;
end