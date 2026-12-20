停车位占用检测与车牌区域增强系统 - 运行说明

1. 环境要求
   - MATLAB R2020b 或更高版本（需要 Image Processing Toolbox）
   - Python 3.8+ 及以下库：opencv-python, ultralytics, easyocr, torch
     推荐使用虚拟环境，安装命令：
        pip install opencv-python ultralytics easyocr torch

2. 文件结构
   项目根目录必须包含以下文件夹和文件：
   ├── data/                     （测试图像与标注）
   │   ├── raw/                  （存放测试图像，如 test019.jpg）
   │   └── annotations/          （存放手动标注文件，如 test019.mat）
   ├── parkinglot_project/       （所有 MATLAB 与 Python 代码）
   │   ├── main.m                （主程序入口，深度学习+传统双轨）
   │   ├── main_manual_roi.m     （纯手动标注版本，备选）
   │   ├── preprocess.m          （预处理：灰度化+高斯滤波）
   │   ├── edge_detection.m      （边缘检测：Sobel / Canny）
   │   ├── parking_judge.m       （边缘密度法占用判断）
   │   ├── freq_enhance.m        （频域增强：高斯低通+同态滤波）
   │   ├── visualize.m           （可视化与结果保存）
   │   ├── load_parking_spots.m  （加载手动标注文件）
   │   ├── clamp_bbox.m          （边界框裁剪辅助函数）
   │   ├── plate_extract.m       （传统车牌定位，备用）
   │   ├── plate_extract_v2.m    （改进版车牌定位）
   │   ├── plate_match_multiscale.m （多尺度模板匹配）
   │   ├── lable_new.m           （半自动标注脚本）
   │   └── python/
   │       └── detect_parking_plate.py   （深度学习推理脚本）
   ├── weights/                  （存放模型权重）
   │   └── best.pt               （训练好的 YOLOv8 模型，约 6MB）
   ├── result/                   （运行结果自动生成在此）
   └── README.txt                （本文件）

3. 运行步骤
   推荐优先使用深度学习版本：
   (1) 将测试图像放入 data/raw/ 文件夹，对应的手动标注文件（.mat）放入 data/annotations/。
       *注意：手动标注文件仅作为深度学习检测失败时的回退，可先准备空文件或无需标注。
   (2) 打开 MATLAB，切换到 parkinglot_project 文件夹。
   (3) 编辑 main.m 开头两行：
         image_filename = 'data/raw/你的图片.jpg';
         anno_filename  = 'data/annotations/你的图片.mat';
   (4) 运行 main.m。
   (5) 结果将保存在 result/图片名/ 文件夹中。

   **若 main.m 运行后没有车位检测结果（如深度学习未检出且回退也失败）**：
       ① 先运行标注脚本 lable_new.m，手动框出图像中的每个车位，生成对应的 .mat 标注文件。
          （运行 lable_new.m 后，按照提示依次绘制车位多边形，保存后会自动生成标注文件。）
       ② 然后运行手动标注版本 main_manual_roi.m（该版本仅使用传统边缘密度法 + 深度学习车牌检测）。
          （运行前同样修改 main_manual_roi.m 开头的 image_filename 和 anno_filename 变量。）
       ③ 结果将保存在 result/图片名_manual_roi/ 文件夹中。

4. 注意事项
   - 如果 Python 环境不是系统默认的 python，请修改 main.m 中的 python_exe 为虚拟环境的完整路径（例如 'C:\...\Scripts\python.exe'）。
   - 如果深度学习检测失败，系统会自动回退到手动标注 + 边缘密度法，但仍需手动标注文件存在。
   - 使用手动标注版本时，必须事先用 lable_new.m 生成精确的 .mat 标注文件。

5. 常见问题
   - 错误 “No module named 'cv2'”：安装 opencv-python。
   - 错误 “No module named 'ultralytics'”：安装 ultralytics。
   - 错误 “找不到 best.pt”：请确保 weights 文件夹位于项目根目录，且文件完整。
   - 警告 “导出的图像显示了坐标区工具栏”：不影响结果，可忽略。



祝使用顺利！