function visualize(img, spots, out_dir)
    figure;
    imshow(img); hold on;
    for i = 1:length(spots)
        poly = spots(i).polygon;
        if spots(i).occupied
            color = 'r';
        else
            color = 'g';
        end
        plot(poly(:,1), poly(:,2), 'Color', color, 'LineWidth', 2);
        text(mean(poly(:,1)), mean(poly(:,2))-10, sprintf('Spot %d', i), 'Color', 'y');
    end
    title('Parking Occupancy Detection');
    hold off;
    saveas(gcf, fullfile(out_dir, 'occupancy_result.png'));
    close(gcf);
end