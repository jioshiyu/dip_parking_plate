function [gray_img,filtered_img]=preprosess(rgb_img)
%输入rgb图像，输出灰度图和滤波后的图像
    gray_img=rgb2gray(rgb_img);

    filtered_img=imgaussfilt(gray_img,1);%使用空域的低通高斯滤波（核大小2），保留低频，抑制高频噪声、
end
