% 半自动标注新图片（使用相对路径）

% ========== 用户配置 ==========
image_filename = 'test021.jpg';   % 请修改为实际图像文件名（位于 data/raw 下）
% ========== 自动路径 ==========
current_dir = fileparts(mfilename('fullpath'));
project_root = fileparts(current_dir);   % 项目根目录（假设脚本在 parkinglot_project 内）
img_path = fullfile(project_root, 'data', 'raw', image_filename);
ann_path = fullfile(project_root, 'data', 'annotations', strrep(image_filename, '.jpg', '.mat'));

% 读取图像并标注
img = imread(img_path);
imshow(img); title('左键画多边形，按回车完成一个车位，空格结束');

spots = [];
idx = 1;
while true
    fprintf('画车位 %d (按空格结束所有)\n', idx);
    h = drawpolygon('Color','red');
    if isempty(h.Position)
        break;
    end
    spots(idx).polygon = h.Position;
    idx = idx + 1;
    answer = input('继续添加？(y/n): ', 's');
    if strcmpi(answer, 'n')
        break;
    end
end
% 保存标注文件
save(ann_path, 'spots');
fprintf('标注已保存至: %s\n', ann_path);