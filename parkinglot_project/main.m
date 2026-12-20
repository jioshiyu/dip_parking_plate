clear; close all; clc;

%用户配置 
image_filename = 'data/raw/test035.jpg';          %测试图像
anno_filename  = 'data/annotations/test035.mat';  %手动标注（回退用）
use_deep_parking = true;
use_deep_plate   = true;

%自动路径（请勿修改） 
%当前脚本所在目录（parkinglot_project/）
current_dir = fileparts(mfilename('fullpath'));
%项目根目录（parkinglot_project 的上一级）
project_root = fileparts(current_dir);

img_path = fullfile(project_root, image_filename);
ann_path = fullfile(project_root, anno_filename);

%输出目录
[~, img_name, ~] = fileparts(image_filename);
out_dir = fullfile(project_root, 'result', img_name);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

%Python 解释器（请改为你的虚拟环境 python.exe 的完整路径）
python_exe = '<YOUR_VENV>\Scripts\python.exe';
py_script = fullfile(current_dir, 'python', 'detect_parking_plate.py');

%检查图像
if ~exist(img_path, 'file')
    error('测试图像不存在: %s', img_path);
end

img = imread(img_path);
[h_img, w_img, ~] = size(img);

%1. 车位检测 
spots = [];
if use_deep_parking
    cmd = sprintf('"%s" "%s" parking "%s"', python_exe, py_script, img_path);
    [status, cmdout] = system(cmd);
    fprintf('Python 输出: %s\n', cmdout);

    if status == 0 && ~isempty(strtrim(cmdout))
        try
            data = jsondecode(cmdout);
            if isnumeric(data) && size(data,2) >= 5
                tmp = cell(size(data,1),1);
                for k = 1:size(data,1)
                    tmp{k} = data(k,:);
                end
                data = tmp;
            end
            if iscell(data) && ~isempty(data)
                for k = 1:length(data)
                    box = data{k};
                    if length(box) < 5, continue; end
                    x = box(1); y = box(2); w = box(3); h = box(4); cls = box(5);
                    if w<=0 || h<=0, continue; end
                    poly = [x,y; x+w,y; x+w,y+h; x,y+h];
                    spots(k).polygon = poly;
                    spots(k).occupied = (cls == 1);
                end
                fprintf('深度学习车位检测成功，共 %d 个车位\n', length(spots));
            else
                warning('JSON解析结果为空或格式不正确');
            end
        catch ME
            warning('解析车位检测输出失败: %s', getReport(ME));
        end
    else
        warning('深度学习车位检测未返回有效结果，status=%d', status);
    end
end

%回退手动标注
if isempty(spots)
    if exist(ann_path, 'file')
        warning('使用手动标注文件: %s', ann_path);
        spots = load_parking_spots(ann_path);
        for i = 1:length(spots)
            if ~isfield(spots(i), 'occupied')
                spots(i).occupied = false;
            end
        end
    else
        error('无有效车位信息');
    end
end

%2. 预处理与边缘检测 
[gray, filtered] = preprocess(img);
edges_sobel = edge_detection(filtered, 'sobel');
edges_canny = edge_detection(filtered, 'canny');
edge_map = edges_canny;
imwrite(gray, fullfile(out_dir,'01_gray.png'));
imwrite(filtered, fullfile(out_dir,'02_filtered.png'));
imwrite(edges_sobel, fullfile(out_dir,'03_sobel.png'));
imwrite(edges_canny, fullfile(out_dir,'04_canny.png'));

%3. 占用判断 
use_morphology = true;
for i = 1:length(spots)
    if ~isfield(spots(i),'occupied') || isempty(spots(i).occupied)
        mask = poly2mask(spots(i).polygon(:,1), spots(i).polygon(:,2), h_img, w_img);
        roi_edge = double(edge_map) .* double(mask);
        if use_morphology
            se = strel('square',3);
            roi_edge = imclose(roi_edge,se);
            roi_edge = imopen(roi_edge,se);
            morph_edge_img = uint8(roi_edge*255);
            imwrite(morph_edge_img, fullfile(out_dir, sprintf('morph_edge_roi_%d.png',i)));
            imwrite(morph_edge_img, fullfile(out_dir, sprintf('morph_optimized_edge_%d.png',i)));
        end
        occupied = parking_judge(roi_edge, gray, mask, 'method', 'edge_density');
        spots(i).occupied = occupied;
    end
    fprintf('车位 %d: occupied = %d\n', i, spots(i).occupied);
end

%4. 车牌检测 
plates = [];
if use_deep_plate
    for i = 1:length(spots)
        if spots(i).occupied
            mask = poly2mask(spots(i).polygon(:,1), spots(i).polygon(:,2), h_img, w_img);
            [rows,cols]=find(mask);
            if isempty(rows), continue; end
            r_min=min(rows); r_max=max(rows); c_min=min(cols); c_max=max(cols);
            roi_color = img(r_min:r_max, c_min:c_max, :);
            %形态学中间结果（车牌二值）
            roi_gray = rgb2gray(roi_color);
            bw = imbinarize(roi_gray);
            se_close = strel('rectangle',[5,15]);
            bw = imclose(bw,se_close);
            se_open = strel('square',3);
            bw = imopen(bw,se_open);
            imwrite(bw, fullfile(out_dir, sprintf('morph_roi_%d.png',i)));
            %车牌检测（原始彩色）
            temp_roi = fullfile(out_dir, sprintf('temp_roi_%d.png',i));
            imwrite(roi_color, temp_roi);
            cmd = sprintf('"%s" "%s" plate "%s"', python_exe, py_script, temp_roi);
            [status, cmdout] = system(cmd);
            delete(temp_roi);
            if status==0 && ~isempty(strtrim(cmdout))
                try
                    data = jsondecode(cmdout);
                    if isnumeric(data) && length(data)>=4
                        bbox = round(data(1:4));
                        fig = figure('Visible','off');
                        imshow(roi_color); hold on;
                        rectangle('Position',bbox,'EdgeColor','r','LineWidth',2);
                        title(sprintf('车位%d车牌检测框',i));
                        saveas(fig, fullfile(out_dir, sprintf('plate_detection_%d.png',i)));
                        close(fig);
                        bbox_orig = [c_min+bbox(1)-1, r_min+bbox(2)-1, bbox(3), bbox(4)];
                        if bbox_orig(1)>=1 && bbox_orig(2)>=1 && ...
                           bbox_orig(1)+bbox_orig(3)-1<=w_img && ...
                           bbox_orig(2)+bbox_orig(4)-1<=h_img
                            plates(end+1).bbox = bbox_orig;
                            plates(end).color_img = img(bbox_orig(2):bbox_orig(2)+bbox_orig(4)-1, ...
                                                        bbox_orig(1):bbox_orig(1)+bbox_orig(3)-1, :);
                            fprintf('车位%d:车牌检测成功\n',i);
                        end
                    end
                catch
                    warning('车位%d:解析失败',i);
                end
            end
        end
    end
    fprintf('共检测到%d个车牌\n',length(plates));
end

%5. 频域增强 
for k = 1:length(plates)
    bbox = plates(k).bbox;
    x1 = max(1,bbox(1)); y1 = max(1,bbox(2));
    x2 = min(w_img,bbox(1)+bbox(3)); y2 = min(h_img,bbox(2)+bbox(4));
    x1 = max(1,round(x1-0.05*bbox(3))); y1 = max(1,round(y1-0.05*bbox(4)));
    x2 = min(w_img,round(x2+0.05*bbox(3))); y2 = min(h_img,round(y2+0.05*bbox(4)));
    plate_color = img(y1:y2,x1:x2,:);
    plate_gray = rgb2gray(plate_color);
    [enh_gauss, enh_homo] = freq_enhance(plate_gray);
    imwrite(plate_color, fullfile(out_dir, sprintf('plate_%d_color.png',k)));
    imwrite(enh_gauss, fullfile(out_dir, sprintf('plate_%d_gauss.png',k)));
    imwrite(enh_homo, fullfile(out_dir, sprintf('plate_%d_enhanced.png',k)));
    plates(k).color_img = plate_color;
end

%6. 合并显示 
figure('Name','最终结果合并图','NumberTitle','off','Position',[100,100,1200,600]);
subplot(1,2,1); imshow(img); hold on;
for i=1:length(spots)
    poly=spots(i).polygon;
    if spots(i).occupied, color='r'; else color='g'; end
    plot(poly(:,1),poly(:,2),'Color',color,'LineWidth',2);
    text(mean(poly(:,1)),mean(poly(:,2))-10,sprintf('Spot %d',i),'Color','y');
end
title('停车位占用检测'); hold off;
subplot(1,2,2);
if ~isempty(plates)
    n=length(plates); cols=min(3,n); rows=ceil(n/cols);
    for k=1:n, subplot(rows,cols,k); imshow(plates(k).color_img); title(sprintf('车牌%d',k)); end
    sgtitle('提取到的彩色车牌');
else
    text(0.5,0.5,'未检测到车牌','HorizontalAlignment','center'); title('车牌提取结果');
end
saveas(gcf, fullfile(out_dir,'final_merged_result.png'));

%7. 车位框单独图 
fig_occ = figure('Visible','off');
imshow(img); hold on;
for i=1:length(spots)
    poly=spots(i).polygon;
    if spots(i).occupied, color='r'; else color='g'; end
    plot(poly(:,1),poly(:,2),'Color',color,'LineWidth',2);
    text(mean(poly(:,1)),mean(poly(:,2))-10,sprintf('Spot %d',i),'Color','y');
end
title('停车位占用检测');
saveas(fig_occ, fullfile(out_dir,'parking_occupancy.png'));
close(fig_occ);

%8. 其他 
visualize(img, spots, out_dir);
figure; imshow(img); hold on;
for i=1:length(spots)
    poly=spots(i).polygon;
    if spots(i).occupied, color='r'; else color='g'; end
    plot(poly(:,1),poly(:,2),'Color',color,'LineWidth',2);
    text(mean(poly(:,1)),mean(poly(:,2))-10,sprintf('Spot %d',i),'Color','y');
end
title('车位占用检测'); saveas(gcf, fullfile(out_dir,'occupancy_display.png'));
if ~isempty(plates)
    figure; n=length(plates); cols=min(3,n); rows=ceil(n/cols);
    for k=1:n, subplot(rows,cols,k); imshow(plates(k).color_img); title(sprintf('车牌%d',k)); end
    sgtitle('提取到的彩色车牌'); saveas(gcf, fullfile(out_dir,'plate_display.png'));
else
    figure; text(0.5,0.5,'未检测到车牌'); saveas(gcf, fullfile(out_dir,'plate_display.png'));
end
fprintf('处理完成！结果保存在: %s\n', out_dir);