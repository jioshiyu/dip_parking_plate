import sys
import cv2
import json
import os
import easyocr
from ultralytics import YOLO

#动态获取模型路径 
script_dir = os.path.dirname(os.path.abspath(__file__))          #parkinglot_project/python/
#项目根目录（与 parkinglot_project 同级）
project_root = os.path.dirname(os.path.dirname(script_dir))      #向上两级到项目根目录
#模型权重路径
PARKING_MODEL_PATH = os.path.join(project_root, 'weights', 'best.pt')
DEVICE = 0

_parking_model = None
_ocr_reader = None

def get_parking_model():
    global _parking_model
    if _parking_model is None:
        _parking_model = YOLO(PARKING_MODEL_PATH)
    return _parking_model

def get_ocr_reader():
    global _ocr_reader
    if _ocr_reader is None:
        _ocr_reader = easyocr.Reader(['ch_sim','en'], gpu=True, verbose=False)
    return _ocr_reader

def detect_parking(image_path):
    img = cv2.imread(image_path)
    if img is None:
        return []
    model = get_parking_model()
    results = model(img, conf=0.1, verbose=False, device=DEVICE)[0]
    detections = []
    for box in results.boxes:
        x1, y1, x2, y2 = map(int, box.xyxy[0])
        cls = int(box.cls[0])
        conf = float(box.conf[0])
        detections.append([x1, y1, x2-x1, y2-y1, cls, conf])
    return detections

def detect_plate(image_path):
    img = cv2.imread(image_path)
    if img is None:
        return None
    h, w = img.shape[:2]
    img = cv2.resize(img, (w*2, h*2), interpolation=cv2.INTER_CUBIC)
    reader = get_ocr_reader()
    result = reader.readtext(img, paragraph=False, low_text=0.1, text_threshold=0.4)
    for (bbox, text, confidence) in result:
        xs = [p[0] for p in bbox]
        ys = [p[1] for p in bbox]
        x = int(min(xs) / 2)
        y = int(min(ys) / 2)
        w = int((max(xs)-min(xs)) / 2)
        h = int((max(ys)-min(ys)) / 2)
        if w > 15 and h > 8 and 1.5 < (w/h) < 8 and w*h > 150:
            return [x, y, w, h]
    return None

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(json.dumps({"error": "Usage: python detect_parking_plate.py <mode> <image_path>"}))
        sys.exit(1)
    mode = sys.argv[1]
    img_path = sys.argv[2]
    if mode == 'parking':
        result = detect_parking(img_path)
        print(json.dumps(result))
    elif mode == 'plate':
        result = detect_plate(img_path)
        print(json.dumps(result))
    else:
        print(json.dumps({"error": f"Unknown mode: {mode}"}))