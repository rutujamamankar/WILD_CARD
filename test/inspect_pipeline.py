import sqlite3
import glob, os, math
import numpy as np
from PIL import Image
from ai_edge_litert.interpreter import Interpreter

# Load models
yolo = Interpreter('assets/models/yolov8n_tiger_saved_model/yolov8n_tiger_float32.tflite')
yolo.resize_tensor_input(0, [1, 640, 640, 3])
yolo.allocate_tensors()
yolo_in = yolo.get_input_details()[0]['index']
yolo_out = yolo.get_output_details()[0]['index']

flank = Interpreter('assets/models/flank_classifier_saved_model/flank_classifier_float32.tflite')
flank.allocate_tensors()
flank_in = flank.get_input_details()[0]['index']
flank_out = flank.get_output_details()[0]['index']

reid = Interpreter('assets/models/tiger_reid_saved_model/tiger_reid_float32.tflite')
reid.allocate_tensors()
reid_in = reid.get_input_details()[0]['index']
reid_out = reid.get_output_details()[0]['index']

# Load DB embeddings
conn = sqlite3.connect('assets/db/wildcard.db')
c = conn.cursor()
c.execute("""
    SELECT bp.profile_id, bp.tiger_id, t.common_name, bp.flank_side, bp.embedding_blob
    FROM biometric_profiles bp
    JOIN tigers t ON t.tiger_id = bp.tiger_id
""")
db_profiles = []
for pid, tid, name, side, blob in c.fetchall():
    emb = np.frombuffer(blob, dtype=np.float32)
    norm = np.linalg.norm(emb)
    db_profiles.append({
        'profile_id': pid,
        'tiger_id': tid,
        'common_name': name,
        'flank_side': side,
        'embedding': emb,
        'norm': norm
    })
print(f"Loaded {len(db_profiles)} profiles from DB.")

def letterbox(img, target_size=640):
    w, h = img.size
    scale = target_size / max(w, h)
    nw, nh = int(round(w * scale)), int(round(h * scale))
    resized = img.resize((nw, nh), Image.BILINEAR)
    new_img = Image.new('RGB', (target_size, target_size), (114, 114, 114))
    pad_x = (target_size - nw) // 2
    pad_y = (target_size - nh) // 2
    new_img.paste(resized, (pad_x, pad_y))
    return new_img, scale, pad_x, pad_y

def run_pipeline(img_path):
    orig_img = Image.open(img_path).convert('RGB')
    w, h = orig_img.size
    
    # 1. YOLO
    l_img, scale, px, py = letterbox(orig_img)
    arr = np.expand_dims(np.array(l_img, dtype=np.float32) / 255.0, axis=0)
    yolo.set_tensor(yolo_in, arr)
    yolo.invoke()
    y_out = yolo.get_tensor(yolo_out)
    
    confs = y_out[0, 4, :]
    best_idx = np.argmax(confs)
    conf = confs[best_idx]
    
    if conf < 0.30:
        return f"{os.path.basename(img_path)}: No tiger detected (conf={conf:.3f})"
        
    cx, cy, bw, bh = y_out[0, :4, best_idx]
    left = max(0, min(w, (cx - bw/2 - px) / scale))
    top = max(0, min(h, (cy - bh/2 - py) / scale))
    right = max(left + 1, min(w, (cx + bw/2 - px) / scale))
    bottom = max(top + 1, min(h, (cy + bh/2 - py) / scale))
    
    # Crop
    crop = orig_img.crop((int(left), int(top), int(right), int(bottom)))
    
    # 2. Flank
    flank_img = crop.resize((256, 128), Image.BILINEAR)
    f_arr = np.array(flank_img, dtype=np.float32) / 255.0
    # ImageNet norm
    mean = np.array([0.485, 0.456, 0.406], dtype=np.float32)
    std = np.array([0.229, 0.224, 0.225], dtype=np.float32)
    f_arr_norm = (f_arr - mean) / std
    flank.set_tensor(flank_in, np.expand_dims(f_arr_norm, axis=0))
    flank.invoke()
    logits = flank.get_tensor(flank_out)[0]
    exps = np.exp(logits - np.max(logits))
    probs = exps / np.sum(exps)
    flank_idx = np.argmax(probs)
    flank_labels = ['LEFT', 'RIGHT', 'OTHER']
    detected_flank = flank_labels[flank_idx]
    
    # 3. Re-ID
    # Try ImageNet norm and div255
    r_img = crop.resize((256, 128), Image.BILINEAR)
    r_arr = np.array(r_img, dtype=np.float32) / 255.0
    r_arr_norm = (r_arr - mean) / std
    
    reid.set_tensor(reid_in, np.expand_dims(r_arr_norm, axis=0))
    reid.invoke()
    emb_imn = reid.get_tensor(reid_out)[0]
    
    reid.set_tensor(reid_in, np.expand_dims(r_arr, axis=0))
    reid.invoke()
    emb_div = reid.get_tensor(reid_out)[0]
    
    # Cosine similarity against DB
    best_match = None
    best_sim = -1.0
    
    for emb in [emb_imn, emb_div]:
        norm = np.linalg.norm(emb)
        if norm == 0: continue
        for p in db_profiles:
            sim = np.dot(emb, p['embedding']) / (norm * p['norm'])
            if sim > best_sim:
                best_sim = sim
                best_match = p

    res = (f"{os.path.basename(img_path)}:\n"
           f"  YOLO conf={conf:.3f}, crop=[{int(left)},{int(top)},{int(right)},{int(bottom)}]\n"
           f"  Flank={detected_flank} (Left:{probs[0]:.2f}, Right:{probs[1]:.2f}, Other:{probs[2]:.2f})\n"
           f"  Top Match={best_match['tiger_id']} ({best_match['common_name']}), DB flank={best_match['flank_side']}, CosSim={best_sim*100:.1f}%\n"
           f"  Decision={'MATCH CONFIRMED (>=70%)' if best_sim >= 0.70 else 'MANUAL REVIEW (<70%)'}")
    return res

test_imgs = glob.glob('assets/tiger_db_photo/*.jpeg') + glob.glob('assets/images/tiger.*')
for img_p in test_imgs:
    print(run_pipeline(img_p))
    print()
