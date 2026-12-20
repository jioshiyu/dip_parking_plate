function [gauss_result, homo_result] = freq_enhance(plate_img)
    %输入：车牌灰度图
    %输出：高斯低通滤波结果，同态滤波结果（均经过对比度拉伸）
    gauss_result = gaussian_lowpass(plate_img, 50);
    homo_result = homomorphic_filter(plate_img);
end

function out = gaussian_lowpass(img, D0)
    %高斯低通滤波
    F = fft2(double(img));
    Fshift = fftshift(F);
    [M, N] = size(img);
    [X, Y] = meshgrid(1:N, 1:M);
    D = sqrt((X - N/2).^2 + (Y - M/2).^2);
    H = exp(-D.^2 ./ (2 * D0^2));
    G = Fshift .* H;
    out = real(ifft2(ifftshift(G)));
    %对比度拉伸（归一化到 [0,255]）
    out = imadjust(uint8(out));   %使用 imadjust 自动增强
end

function out = homomorphic_filter(img)
    %同态滤波增强（改善光照不均）
    img_double = double(img);
    log_img = log(img_double + 1);
    F = fft2(log_img);
    Fshift = fftshift(F);
    [M, N] = size(img);
    [X, Y] = meshgrid(1:N, 1:M);
    D = sqrt((X - N/2).^2 + (Y - M/2).^2);
    %参数设置
    gammaH = 1.5;   %高频增益
    gammaL = 0.5;   %低频增益
    c = 1;          %锐化系数
    D0 = 30;        %截止频率
    H = (gammaH - gammaL) * (1 - exp(-c * (D.^2 ./ D0^2))) + gammaL;
    G = Fshift .* H;
    filtered = real(ifft2(ifftshift(G)));
    out = exp(filtered) - 1;
    %对比度拉伸（线性归一化到 [0,1] 再转为 uint8）
    min_val = min(out(:));
    max_val = max(out(:));
    if max_val > min_val
        out = (out - min_val) / (max_val - min_val);
    else
        out = zeros(size(out));
    end
    out = uint8(out * 255);
end