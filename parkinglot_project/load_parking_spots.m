function spots = load_parking_spots(ann_path)
    S = load(ann_path);
    spots = S.spots;
end