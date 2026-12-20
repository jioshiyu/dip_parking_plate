clear; close all; clc;

%用户配置 
%请修改以下两个相对路径（相对于项目根目录）
image_filename = 'data/raw/test033.jpg';          %测试图像
anno_filename  = 'data/annotations/test033.mat';  %手动标注文件
use_deep_plate = true;   %是否使用深度学习车牌检测（在ROI上）

%自动获取路径（请勿修改） 
%获取当前脚本所在目录（假设脚本位于 parkinglot_project/ 下）
current_dir = fileparts(mfilename('fullpath'));
%项目根目录（假设 parkinglot_project 位于项目根目录下）
project_root = fileparts(current_dir);

%构建完整路径
img_path = fullfile(project_root, image_filename);
ann_path = fullfile(project_root, anno_filename);

%输出目录（在项目根目录下创建 result/图像名_manual_roi）
[~, img_name, ~] = fileparts(image_filename);
out_dir = fullfile(project_root, 'result', [img_name '_manual_roi']);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

%Python 解释器（请根据实际环境修改，可使用虚拟环境完整路径，或留空为 'python'）
%若使用虚拟环境，取消注释下一行并注释掉后一行
%python_exe = '<YOUR_VENV>\Scripts\python.exe';
python_exe = 'python';   %前提是老师的电脑已将 Python 加入 PATH
py_script = fullfile(current_dir, 'python', 'detect_parking_plate.py');

%读取数据 
%检查手动标注文件是否存在
if ~exist(ann_path, 'file')
    error('手动标注文件不存在: %s', ann_path);
end
img = imread(img_path);
spots = load_parking_spots(ann_path);   %加载手动标注

%预处理与边缘检测（用于占用判断）
[gray, filtered] = preprocess(img);
edges_sobel = edge_detection(filtered, 'sobel');
edges_canny = edge_detection(filtered, 'canny');
edge_map = edges_canny;

%保存中间结果（与传统流程一致）
imwrite(gray, fullfile(out_dir, '01_gray.png'));
imwrite(filtered, fullfile(out_dir, '02_filtered.png'));
imwrite(edges_sobel, fullfile(out_dir, '03_sobel.png'));
imwrite(edges_canny, fullfile(out_dir, '04_canny.png'));

%形态学处理开关 
use_morphology = true;   %是否对边缘图进行形态学优化（闭运算+开运算）

%遍历每个手动标注的车位 
plates = [];   %存储检测到的车牌信息

for i = 1:length(spots)
    %获取当前车位多边形
    poly = spots(i).polygon;
    mask = poly2mask(poly(:,1), poly(:,2), size(img,1), size(img,2));
    roi_edge = double(edge_map) .* double(mask);
    
    %----- 形态学处理：连接断裂边缘 + 去除孤立噪点 -----
    if use_morphology
        se_close = strel('disk', 2);  % 圆形核，比square更适合连接边缘
        se_open = strel('disk', 1);   % 开运算用更小的核，避免删太多
        roi_edge = imclose(roi_edge, se_close);
        roi_edge = imopen(roi_edge, se_open);         %开运算：去除细小噪点
            
        %保存形态学处理后的边缘图（用于报告展示）
        morph_edge_img = uint8(roi_edge * 255);      %转为 uint8，边缘为白
        morph_edge_path = fullfile(out_dir, sprintf('morph_edge_roi_%d.png', i));
        imwrite(morph_edge_img, morph_edge_path);
        
        %额外保存一份优化后的边缘图（强调形态学优化结果）
        optimized_edge_path = fullfile(out_dir, sprintf('morph_optimized_edge_%d.png', i));
        imwrite(morph_edge_img, optimized_edge_path);
    end
    
    %占用判断（传统边缘密度法）
    occupied = parking_judge(roi_edge, gray, mask, 'method', 'edge_density');
    spots(i).occupied = occupied;
    fprintf('车位 %d: occupied = %d\n', i, occupied);
    
    %车牌检测（基于 ROI 的深度学习） 
    if occupied && use_deep_plate
        %裁剪 ROI 彩色图像
        [rows, cols] = find(mask);
        if isempty(rows), continue; end
        r_min = min(rows); r_max = max(rows);
        c_min = min(cols); c_max = max(cols);
        roi_color = img(r_min:r_max, c_min:c_max, :);
        imwrite(roi_color, fullfile(out_dir, sprintf('roi_spot%d.png', i)));
        
        %车牌二值化形态学处理（仅用于展示中间结果）
        roi_gray = rgb2gray(roi_color);
        bw = imbinarize(roi_gray);
        se_close_plate = strel('rectangle', [5, 15]);
        bw = imclose(bw, se_close_plate);
        se_open_plate = strel('square', 3);
        bw = imopen(bw, se_open_plate);
        %保存形态学处理后的二值化车牌区域图（用于报告展示）
        morph_plate_path = fullfile(out_dir, sprintf('morph_roi_%d.png', i));
        imwrite(bw, morph_plate_path);
        
        %车牌检测仍使用原始彩色 ROI（或灰度图，建议用彩色）
        temp_roi = fullfile(out_dir, sprintf('temp_roi_%d.png', i));
        imwrite(roi_color, temp_roi);
        cmd = sprintf('"%s" "%s" plate "%s"', python_exe, py_script, temp_roi);
        [status, cmdout] = system(cmd);
        delete(temp_roi);
        
        if status == 0 && ~isempty(strtrim(cmdout))
            try
                data = jsondecode(cmdout);
                if isnumeric(data) && length(data) >= 4
                    bbox = round(data(1:4));   %[x, y, w, h] 相对 ROI
                    %在 ROI 上绘制检测框并保存（调试用）
                    fig = figure('Visible', 'off');
                    imshow(roi_color); hold on;
                    rectangle('Position', bbox, 'EdgeColor', 'r', 'LineWidth', 2);
                    title(sprintf('车位 %d 车牌检测框', i));
                    saveas(fig, fullfile(out_dir, sprintf('plate_detection_%d.png', i)));
                    close(fig);
                    
                    %映射回原图坐标
                    bbox_orig = [c_min + bbox(1) - 1, r_min + bbox(2) - 1, bbox(3), bbox(4)];
                    %边界检查
                    if bbox_orig(1) >= 1 && bbox_orig(2) >= 1 && ...
                       bbox_orig(1)+bbox_orig(3)-1 <= size(img,2) && ...
                       bbox_orig(2)+bbox_orig(4)-1 <= size(img,1)
                        plates(end+1).bbox = bbox_orig;
                        plates(end).spot_id = i;
                        %裁剪车牌彩色图（外扩5%）
                        x1 = max(1, round(bbox_orig(1) - 0.05*bbox_orig(3)));
                        y1 = max(1, round(bbox_orig(2) - 0.05*bbox_orig(4)));
                        x2 = min(size(img,2), round(bbox_orig(1)+bbox_orig(3) + 0.05*bbox_orig(3)));
                        y2 = min(size(img,1), round(bbox_orig(2)+bbox_orig(4) + 0.05*bbox_orig(4)));
                        plate_color = img(y1:y2, x1:x2, :);
                        plates(end).color_img = plate_color;
                        fprintf('车位 %d: 车牌检测成功\n', i);
                    end
                end
            catch ME
                warning('车位 %d: 解析车牌输出失败: %s', i, ME.message);
            end
        else
            fprintf('车位 %d: 未检测到车牌\n', i);
        end
    end
end

%对检测到的车牌进行频域增强并保存 
for k = 1:length(plates)
    plate_color = plates(k).color_img;
    plate_gray = rgb2gray(plate_color);
    [enh_gauss, enh_homo] = freq_enhance(plate_gray);
    %保存彩色原车牌
    imwrite(plate_color, fullfile(out_dir, sprintf('plate_spot%d_color.png', plates(k).spot_id)));
    %保存高斯低通增强结果（可选，便于比较）
    imwrite(enh_gauss, fullfile(out_dir, sprintf('plate_spot%d_gauss.png', plates(k).spot_id)));
    %保存同态滤波增强结果
    imwrite(enh_homo, fullfile(out_dir, sprintf('plate_spot%d_enhanced.png', plates(k).spot_id)));
end

%可视化：车位占用图（单独保存，不包含车牌） 
figure('Name', '车位占用检测结果', 'NumberTitle', 'off');
imshow(img); hold on;
for i = 1:length(spots)
    poly = spots(i).polygon;
    if spots(i).occupied
        color = 'r';
    else
        color = 'g';
    end
    plot(poly(:,1), poly(:,2), 'Color', color, 'LineWidth', 2);
    text(mean(poly(:,1)), mean(poly(:,2))-10, sprintf('Spot %d', i), ...
        'Color', 'y', 'FontSize', 10, 'HorizontalAlignment', 'center');
end
title('停车位占用检测（红=占用，绿=空）');
hold off;
saveas(gcf, fullfile(out_dir, 'occupancy_result.png'));
close(gcf);

%单独显示车牌汇总 
if ~isempty(plates)
    figure('Name', '手动ROI版本-车牌汇总', 'NumberTitle', 'off');
    n = length(plates);
    cols = min(3, n);
    rows = ceil(n / cols);
    for k = 1:n
        subplot(rows, cols, k);
        imshow(plates(k).color_img);
        title(sprintf('车位 %d', plates(k).spot_id));
    end
    sgtitle('提取到的彩色车牌（手动标注ROI）');
    saveas(gcf, fullfile(out_dir, 'plate_summary.png'));
else
    fprintf('未检测到任何车牌，跳过汇总图。\n');
end

fprintf('手动标注ROI版本处理完成！结果保存在: %s\n', out_dir);