# 停车位占用检测与车牌区域增强系统（公开脱敏版）

《数字图像处理》课程项目：面向停车场图像，综合运用传统图像处理与深度学习方法，实现车位占用检测与车牌区域增强。

> 本仓库是从本地实验目录导出的**公开脱敏副本**：姓名、学号、学校、院系、专业、任课老师、学期及本地路径均已替换为“已脱敏”或占位符。
> 原实验目录不是 git 仓库，因此本导出是全新的单提交仓库，没有未脱敏的历史提交。

## 技术路线

- **传统数字图像处理**（MATLAB）：灰度化与高斯滤波预处理、Sobel/Canny 边缘检测对比、阈值分割与区域筛选、形态学处理、高斯低通与同态滤波频域增强，完整展示关键中间结果。
- **深度学习推理**（Python/YOLOv8）：车位与车牌目标检测，MATLAB 通过 `system()` 调用 Python 脚本；检测结果失败时回退到手动标注 + 边缘密度法。
- **车牌增强**：多尺度模板匹配定位、频域增强，输出增强前后对比图。

## 包含内容

- `parkinglot_project/`：14 个 MATLAB 模块 + Python 推理脚本（`detect_parking_plate.py`）。
- `报告_停车位占用检测与车牌区域增强_脱敏版.pdf`：40 页课程设计报告（脱敏版）。
- `data/`、`result/`：3 张示例测试图及标注、1 组完整中间结果图链（gray → filtered → sobel → canny → morph → occupancy → plate enhanced）。
- `README.txt`：原运行说明（本地路径已占位化）。

**不包含**：`weights/`（YOLOv8 模型权重）、完整数据集、PPT、编辑临时文件。

## 运行方式

1. 安装 MATLAB R2020b+（Image Processing Toolbox）与 Python 依赖：
   ```bash
   pip install opencv-python ultralytics easyocr torch
   ```
2. 将 `parkinglot_project/main.m` 中的 `python_exe` 改为你的虚拟环境 python 完整路径。
3. 将测试图放入 `data/raw/`、标注放入 `data/annotations/`，修改 `main.m` 开头的 `image_filename` / `anno_filename`。
4. 在 MATLAB 中运行 `main.m`，结果保存到 `result/`。

## 说明

- `weights/` 未随仓库提供：YOLOv8 推理权重可由 `ultralytics` 首次运行时自动下载，或自行放入 `weights/`。
- 为控制仓库体积，示例图 `data/raw/test007.jpg` 已缩放到 2000px 长边并重新压缩（原图 4624×3468）；已有结果图仍由原图生成，不影响展示结论。

## 许可

All rights reserved（仅学术使用，引用请注明）（见 `LICENSE`）。
