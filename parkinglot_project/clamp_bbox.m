function bbox = clamp_bbox(bbox, img_h, img_w)
%将边界框限制在图像内部，并保证最小尺寸
    if isempty(bbox)
        return;
    end
    
    x = max(1, round(bbox(1)));
    y = max(1, round(bbox(2)));
    w = max(10, round(bbox(3)));   %车牌不可能小于 10×10
    h = max(10, round(bbox(4)));
    
    w = min(img_w - x + 1, w);
    h = min(img_h - y + 1, h);
    
    if w <= 0 || h <= 0
        bbox = [];
    else
        bbox = [x, y, w, h];
    end
end