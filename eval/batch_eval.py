"""
WildHack Tiger Pipeline – Batch Evaluation Script
===================================================
Runs every image in assets/images/ and its subdirectories through the
exact 3-stage on-device pipeline used by the Flutter app, then writes a
full Markdown diagnostic report to eval/batch_report.md.

Usage (from project root):
    python eval/batch_eval.py

Requirements:
    pip install ai-edge-litert pillow numpy
"""

from __future__ import annotations

import math
import os
import sqlite3
import struct
import sys
import time
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image

# ── TFLite runtime import (try multiple providers) ──────────────────────────
try:
    from ai_edge_litert.interpreter import Interpreter
    _TFLITE_PROVIDER = "ai_edge_litert"
except ImportError:
    try:
        from tflite_runtime.interpreter import Interpreter
        _TFLITE_PROVIDER = "tflite_runtime"
    except ImportError:
        try:
            import tensorflow as tf
            Interpreter = tf.lite.Interpreter
            _TFLITE_PROVIDER = "tensorflow"
        except ImportError:
            sys.exit(
                "ERROR: No TFLite runtime found.\n"
                "Install one of:\n"
                "  pip install ai-edge-litert\n"
                "  pip install tflite-runtime\n"
                "  pip install tensorflow-cpu\n"
            )

print(f"[INFO] Using TFLite provider: {_TFLITE_PROVIDER}")

# ── Project paths ────────────────────────────────────────────────────────────
PROJECT_ROOT = Path(__file__).resolve().parent.parent
ASSETS = PROJECT_ROOT / "assets"
IMAGES_ROOTS = [ASSETS / "images", ASSETS / "tiger_db_photo"]
DB_PATH = ASSETS / "db" / "wildcard.db"
YOLO_MODEL = ASSETS / "models" / "yolov8n_tiger_saved_model" / "yolov8n_tiger_float32.tflite"
FLANK_MODEL = ASSETS / "models" / "flank_classifier_saved_model" / "flank_classifier_float32.tflite"
REID_MODEL = ASSETS / "models" / "tiger_reid_saved_model" / "tiger_reid_float32.tflite"
REPORT_PATH = PROJECT_ROOT / "eval" / "batch_report.md"

# ── Pipeline constants (mirror Flutter tflite_service.dart) ─────────────────
YOLO_INPUT_SIZE = 640
YOLO_CONF_THRESHOLD = 0.55
MIN_BOX_AREA_FRACTION = 0.01
REID_MATCH_THRESHOLD = 0.65
REID_REVIEW_LOW = 0.50

IMAGENET_MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
IMAGENET_STD  = np.array([0.229, 0.224, 0.225], dtype=np.float32)

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
SKIP_NAMES = {"app_bg.png", "tiger_running.gif"}


def collect_images(roots: list[Path]) -> list[Path]:
    results = []
    for root in roots:
        if root.exists():
            for p in root.rglob("*"):
                if p.is_file() and p.suffix.lower() in IMAGE_EXTS and p.name not in SKIP_NAMES:
                    results.append(p)
    return sorted(set(results))


def load_nhwc(img_pil: Image.Image, h: int, w: int, normalize: str = "div255") -> np.ndarray:
    resized = img_pil.resize((w, h), Image.BILINEAR)
    arr = np.array(resized, dtype=np.float32) / 255.0
    if normalize == "imagenet":
        arr = (arr - IMAGENET_MEAN) / IMAGENET_STD
    return arr[np.newaxis, ...]


def load_nchw(img_pil: Image.Image, h: int, w: int, normalize: str = "div255") -> np.ndarray:
    return np.transpose(load_nhwc(img_pil, h, w, normalize), (0, 3, 1, 2))


def load_interpreter(model_path: Path) -> "Interpreter":
    interp = Interpreter(model_path=str(model_path))
    interp.allocate_tensors()
    return interp


def softmax(x: np.ndarray) -> np.ndarray:
    x = x.astype(np.float64)
    x -= x.max()
    e = np.exp(x)
    return e / e.sum()


def _sigmoid(x: float) -> float:
    return 1.0 / (1.0 + math.exp(-max(-88.0, min(88.0, x))))


# ── Stage 1: YOLO ────────────────────────────────────────────────────────────

class Detection(NamedTuple):
    left: float; top: float; right: float; bottom: float; confidence: float


def run_yolo(interp, img_path: Path) -> dict:
    in_det  = interp.get_input_details()[0]
    out_det = interp.get_output_details()[0]
    in_shape = list(in_det["shape"])

    # Resize dynamic tensor (ai_edge_litert uses resize_tensor_input)
    if in_shape[1] <= 1 or in_shape[2] <= 1:
        interp.resize_tensor_input(in_det["index"], [1, YOLO_INPUT_SIZE, YOLO_INPUT_SIZE, 3])
        interp.allocate_tensors()
        in_det  = interp.get_input_details()[0]
        out_det = interp.get_output_details()[0]
        in_shape = [1, YOLO_INPUT_SIZE, YOLO_INPUT_SIZE, 3]

    is_nhwc = (in_shape[-1] == 3)
    in_h, in_w = (in_shape[1], in_shape[2]) if is_nhwc else (in_shape[2], in_shape[3])

    img_pil = Image.open(img_path).convert("RGB")
    src_w, src_h = img_pil.size

    inp = load_nhwc(img_pil, in_h, in_w) if is_nhwc else load_nchw(img_pil, in_h, in_w)
    interp.set_tensor(in_det["index"], inp)
    t0 = time.perf_counter()
    interp.invoke()
    yolo_ms = (time.perf_counter() - t0) * 1000

    raw = interp.get_tensor(out_det["index"])
    out_shape = list(raw.shape)
    out = raw.squeeze()

    best: Detection | None = None
    max_conf = -1.0

    if out.ndim == 2:
        # Determine layout: YOLOv8 raw = [5, 8400] channels-first
        if out.shape[0] <= 6 and out.shape[1] > out.shape[0]:
            # channels-first [attrs, candidates]
            n_attrs, n_cands = out.shape
            def val(a, c): return float(out[a, c])
        else:
            # channels-last [candidates, attrs]
            n_cands, n_attrs = out.shape
            def val(a, c): return float(out[c, a])

        src_area = src_w * src_h
        for i in range(n_cands):
            cx, cy, w, h = val(0, i), val(1, i), val(2, i), val(3, i)
            raw_cls = val(4, i)
            # Determine if already sigmoided
            conf = raw_cls if 0.0 <= raw_cls <= 1.0 else _sigmoid(raw_cls)
            if conf > max_conf:
                max_conf = conf
            if conf < YOLO_CONF_THRESHOLD:
                continue
            # Scale from model space to source pixels
            is_norm = max(abs(cx), abs(cy), abs(w), abs(h)) <= 1.5
            sx = float(src_w) if is_norm else src_w / in_w
            sy = float(src_h) if is_norm else src_h / in_h
            left   = (cx - w / 2) * sx
            top    = (cy - h / 2) * sy
            right  = (cx + w / 2) * sx
            bottom = (cy + h / 2) * sy
            bw, bh = max(0, right - left), max(0, bottom - top)
            if src_area > 0 and bw * bh / src_area < MIN_BOX_AREA_FRACTION:
                continue
            if right <= left or bottom <= top:
                continue
            left   = max(0.0, min(left,   float(src_w - 1)))
            top    = max(0.0, min(top,    float(src_h - 1)))
            right  = max(left + 1, min(right,  float(src_w)))
            bottom = max(top + 1,  min(bottom, float(src_h)))
            det = Detection(left, top, right, bottom, conf)
            if best is None or conf > best.confidence:
                best = det

    elif out.ndim == 1:
        # NMS post-processed flat: [N*6] where each row = x1,y1,x2,y2,score,cls
        n = out.size // 6
        m = out.reshape(n, 6)
        for row in m:
            x1, y1, x2, y2, score, cls_id = row
            conf = score if 0.0 <= score <= 1.0 else _sigmoid(float(score))
            if conf > max_conf: max_conf = conf
            if conf < YOLO_CONF_THRESHOLD or int(round(cls_id)) != 0:
                continue
            scale_x, scale_y = src_w / in_w, src_h / in_h
            left, top = float(x1) * scale_x, float(y1) * scale_y
            right, bottom = float(x2) * scale_x, float(y2) * scale_y
            if right <= left or bottom <= top: continue
            det = Detection(left, top, right, bottom, conf)
            if best is None or conf > best.confidence:
                best = det

    crop_pct = None
    crop_img = None
    if best is not None:
        bw = best.right - best.left
        bh = best.bottom - best.top
        crop_pct = bw * bh / (src_w * src_h) * 100.0
        l = max(0, int(best.left))
        t = max(0, int(best.top))
        r = min(src_w, int(math.ceil(best.right)))
        b = min(src_h, int(math.ceil(best.bottom)))
        crop_img = img_pil.crop((l, t, r, b))

    return {
        "detected": best is not None,
        "detection": best,
        "max_raw_conf": max_conf,
        "crop_pct": crop_pct,
        "crop_img": crop_img,
        "src_size": (src_w, src_h),
        "in_shape": in_shape,
        "out_shape": out_shape,
        "yolo_ms": yolo_ms,
    }


# ── Stage 2: Flank Classifier ────────────────────────────────────────────────
FLANK_LABELS = ["Left", "Right", "Other"]


def run_flank(interp, crop: Image.Image, normalize: str = "div255") -> dict:
    in_det  = interp.get_input_details()[0]
    out_det = interp.get_output_details()[0]
    in_shape = list(in_det["shape"])
    is_nhwc = (in_shape[-1] == 3)
    h, w = (in_shape[1], in_shape[2]) if is_nhwc else (in_shape[2], in_shape[3])
    inp = load_nhwc(crop, h, w, normalize) if is_nhwc else load_nchw(crop, h, w, normalize)
    interp.set_tensor(in_det["index"], inp)
    t0 = time.perf_counter()
    interp.invoke()
    ms = (time.perf_counter() - t0) * 1000
    logits = interp.get_tensor(out_det["index"]).squeeze()
    probs = softmax(logits)
    cls = int(np.argmax(probs))
    return {
        "probs": probs.tolist(),
        "class_idx": cls,
        "flank": FLANK_LABELS[cls] if cls < 3 else f"Class{cls}",
        "flank_conf": float(probs[cls]),
        "in_shape": in_shape,
        "ms": ms,
    }


# ── Stage 3: Re-ID ───────────────────────────────────────────────────────────

def run_reid(interp, crop: Image.Image, normalize: str = "div255") -> dict:
    in_det  = interp.get_input_details()[0]
    out_det = interp.get_output_details()[0]
    in_shape = list(in_det["shape"])
    is_nhwc = (in_shape[-1] == 3)
    h, w = (in_shape[1], in_shape[2]) if is_nhwc else (in_shape[2], in_shape[3])
    inp = load_nhwc(crop, h, w, normalize) if is_nhwc else load_nchw(crop, h, w, normalize)
    interp.set_tensor(in_det["index"], inp)
    t0 = time.perf_counter()
    interp.invoke()
    ms = (time.perf_counter() - t0) * 1000
    emb = interp.get_tensor(out_det["index"]).squeeze().astype(np.float64)
    return {"embedding": emb, "dim": len(emb), "l2_norm": float(np.linalg.norm(emb)), "in_shape": in_shape, "ms": ms}


# ── Database matching ─────────────────────────────────────────────────────────

def load_profiles(db_path: Path) -> list[dict]:
    conn = sqlite3.connect(str(db_path))
    conn.row_factory = sqlite3.Row
    rows = conn.execute("""
        SELECT bp.profile_id, bp.tiger_id, t.common_name, bp.flank_side, bp.embedding_blob
        FROM biometric_profiles AS bp
        INNER JOIN tigers AS t ON t.tiger_id = bp.tiger_id
    """).fetchall()
    conn.close()
    profiles = []
    for r in rows:
        blob = bytes(r["embedding_blob"])
        n = len(blob) // 4
        emb = np.array(struct.unpack(f"<{n}f", blob), dtype=np.float64)
        norm = np.linalg.norm(emb)
        profiles.append({
            "tiger_id": r["tiger_id"],
            "common_name": r["common_name"],
            "flank_side": r["flank_side"],
            "profile_id": r["profile_id"],
            "emb_normed": emb / (norm + 1e-12),
        })
    return profiles


def match_embedding(profiles: list[dict], embedding: np.ndarray, top_k: int = 3) -> list[dict]:
    q = embedding / (np.linalg.norm(embedding) + 1e-12)
    scored = []
    for p in profiles:
        sim = float(np.dot(q, p["emb_normed"]))
        scored.append({**p, "cosine_similarity": sim})
    scored.sort(key=lambda x: x["cosine_similarity"], reverse=True)
    return scored[:top_k]


# ── Main ─────────────────────────────────────────────────────────────────────

def main():
    print(f"\n{'='*70}")
    print(" WildHack Tiger Pipeline – Batch Evaluation")
    print(f"{'='*70}\n")

    for p, label in [(DB_PATH,"wildcard.db"),
                     (YOLO_MODEL,"YOLO model"), (FLANK_MODEL,"Flank model"),
                     (REID_MODEL,"Re-ID model")]:
        if not p.exists():
            sys.exit(f"ERROR: {label} not found at {p}")

    images = collect_images(IMAGES_ROOTS)
    if not images:
        sys.exit(f"ERROR: No images found in {IMAGES_ROOTS}")
    print(f"[INFO] {len(images)} image(s) found:")
    for img in images:
        print(f"  {img.relative_to(PROJECT_ROOT)}")

    conn = sqlite3.connect(str(DB_PATH))
    n_profiles = conn.execute("SELECT COUNT(*) FROM biometric_profiles").fetchone()[0]
    n_tigers = conn.execute("SELECT COUNT(*) FROM tigers").fetchone()[0]
    tiger_rows = conn.execute("SELECT tiger_id, common_name FROM tigers ORDER BY tiger_id").fetchall()
    tiger_names = [f"{r[0]} ({r[1]})" for r in tiger_rows]
    conn.close()
    print(f"\n[DB] {n_tigers} tigers, {n_profiles} biometric profiles")
    print(f"[DB] Catalog: {', '.join(tiger_names)}\n")

    print("[LOADING] TFLite models...", flush=True)
    yolo_interp  = load_interpreter(YOLO_MODEL)
    flank_interp = load_interpreter(FLANK_MODEL)
    reid_interp  = load_interpreter(REID_MODEL)

    yolo_in  = yolo_interp.get_input_details()[0]
    yolo_out = yolo_interp.get_output_details()[0]
    flank_in = flank_interp.get_input_details()[0]
    reid_in  = reid_interp.get_input_details()[0]
    print(f"  YOLO  in={yolo_in['shape']}  out={yolo_out['shape']}")
    print(f"  Flank in={flank_in['shape']}")
    print(f"  Re-ID in={reid_in['shape']}")

    profiles = load_profiles(DB_PATH)
    print(f"[DB] Loaded {len(profiles)} biometric profile vectors\n")

    rows = []

    for img_path in images:
        rel = str(img_path.relative_to(PROJECT_ROOT))
        short = img_path.name
        print(f"\n[EVAL] {rel}", flush=True)
        row = {"filename": rel, "short": short, "error": None}
        try:
            # Stage 1
            yolo = run_yolo(yolo_interp, img_path)
            row["yolo"] = yolo

            if not yolo["detected"]:
                row["stage"] = "REJECTED"
                row["flank"] = None
                row["reid_div"] = None
                row["reid_imn"] = None
                row["top3_div"] = []
                row["top3_imn"] = []
                rows.append(row)
                print(f"  YOLO → REJECTED (max conf={yolo['max_raw_conf']:.4f})")
                continue

            det = yolo["detection"]
            crop = yolo["crop_img"]
            print(f"  YOLO → PASS conf={det.confidence:.4f}  crop={yolo['crop_pct']:.1f}%  box=[{det.left:.0f},{det.top:.0f},{det.right:.0f},{det.bottom:.0f}]")

            # Stage 2+3 — both normalizations
            for norm in ("div255", "imagenet"):
                fl = run_flank(flank_interp, crop, normalize=norm)
                re = run_reid(reid_interp, crop, normalize=norm)
                top3 = match_embedding(profiles, re["embedding"], top_k=3)
                row[f"flank_{norm}"] = fl
                row[f"reid_{norm}"] = re
                row[f"top3_{norm}"] = top3
                t1 = top3[0]["cosine_similarity"] if top3 else -1.0
                print(f"  [{norm:8s}] Flank={fl['flank']} ({fl['flank_conf']*100:.1f}%)  Re-ID L2={re['l2_norm']:.3f}  top-1={top3[0]['tiger_id']} ({top3[0]['common_name']}) sim={t1:.4f}" if top3 else f"  [{norm}] no DB profiles")

            # Pick best normalization (highest top-1 sim)
            t1_div = (row["top3_div255"][0]["cosine_similarity"] if row["top3_div255"] else -1.0)
            t1_imn = (row["top3_imagenet"][0]["cosine_similarity"] if row["top3_imagenet"] else -1.0)
            best_norm = "div255" if t1_div >= t1_imn else "imagenet"
            row["best_norm"] = best_norm
            row["flank"] = row[f"flank_{best_norm}"]
            row["reid"]  = row[f"reid_{best_norm}"]
            row["top3"]  = row[f"top3_{best_norm}"]
            top1_sim = row["top3"][0]["cosine_similarity"] if row["top3"] else -1.0

            if top1_sim >= REID_MATCH_THRESHOLD:
                row["stage"] = "VERIFIED"
            elif top1_sim >= REID_REVIEW_LOW:
                row["stage"] = "REVIEW"
            else:
                row["stage"] = "UNVERIFIED"

            print(f"  → Best norm={best_norm}  Final={row['stage']}  top-1 sim={top1_sim:.4f}")

        except Exception as exc:
            import traceback
            row["error"] = f"{exc}\n{traceback.format_exc()}"
            row["stage"] = "ERROR"
            print(f"  → ERROR: {exc}")

        rows.append(row)

    write_report(rows, n_tigers, n_profiles, tiger_names)
    print(f"\n[DONE] Report → {REPORT_PATH}\n")
    return rows


def write_report(rows, n_tigers, n_profiles, tiger_names):
    lines = []
    ts = time.strftime('%Y-%m-%d %H:%M:%S')

    lines.append("# WildHack Tiger Pipeline — Batch Diagnostic Report\n\n")
    lines.append(f"**Generated:** {ts}  \n")
    lines.append(f"**Database:** `assets/db/wildcard.db` — {n_tigers} tigers · {n_profiles} biometric profiles  \n")
    lines.append(f"**Catalog:** {', '.join(tiger_names)}  \n")
    lines.append(f"**YOLO gate:** ≥ {YOLO_CONF_THRESHOLD} · **Min box area:** {MIN_BOX_AREA_FRACTION*100:.0f}%  \n")
    lines.append(f"**Re-ID accept:** ≥ {REID_MATCH_THRESHOLD} · **Review band:** [{REID_REVIEW_LOW}, {REID_MATCH_THRESHOLD})  \n\n")

    stage_emoji = {"VERIFIED":"✅ VERIFIED","REVIEW":"🔍 REVIEW","UNVERIFIED":"⚠️ UNVERIFIED","REJECTED":"🚫 REJECTED","ERROR":"❌ ERROR"}
    counts = {s: sum(1 for r in rows if r.get("stage")==s) for s in stage_emoji}
    lines.append("## Summary\n\n")
    for s,e in stage_emoji.items():
        lines.append(f"- {e}: **{counts[s]}**\n")
    lines.append("\n")

    lines.append("## Per-Image Diagnostic Table\n\n")
    lines.append("| Image | YOLO Conf | Crop% | Box (px) | Flank | Flank% | Norm | Re-ID dim | L2 | Top-1 Match | Top-1 Sim | Top-2 | Top-2 Sim | Top-3 | Top-3 Sim | **Status** |\n")
    lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n")

    for row in rows:
        fname = row["short"]
        if row.get("error") and "yolo" not in row:
            lines.append(f"| `{fname}` | — |— |— |— |— |— |— |— |— |— |— |— |— |— | ❌ ERROR |\n")
            continue

        yolo = row.get("yolo", {})
        det  = yolo.get("detection")
        mconf = yolo.get("max_raw_conf", 0.0)

        if not yolo.get("detected"):
            lines.append(f"| `{fname}` | {mconf:.4f} |— |— |— |— |— |— |— |— |— |— |— |— |— | 🚫 REJECTED |\n")
            continue

        yconf  = f"{det.confidence:.4f}"
        crop   = f"{yolo['crop_pct']:.1f}%"
        box    = f"{det.left:.0f},{det.top:.0f}→{det.right:.0f},{det.bottom:.0f}"
        fl     = row.get("flank", {}) or {}
        flank  = fl.get("flank", "—")
        fconf  = f"{fl.get('flank_conf',0)*100:.1f}%"
        norm   = row.get("best_norm", "—")
        re     = row.get("reid", {}) or {}
        dim    = str(re.get("dim", "—"))
        l2     = f"{re.get('l2_norm',0):.3f}"
        top3   = row.get("top3", [])

        def fmt(i):
            if i < len(top3):
                m = top3[i]
                return f"{m['tiger_id']} ({m['common_name']})", f"{m['cosine_similarity']:.4f}"
            return "—", "—"

        c1,s1 = fmt(0); c2,s2 = fmt(1); c3,s3 = fmt(2)
        stage = stage_emoji.get(row.get("stage",""), row.get("stage",""))
        lines.append(f"| `{fname}` | {yconf} | {crop} | {box} | {flank} | {fconf} | {norm} | {dim} | {l2} | {c1} | {s1} | {c2} | {s2} | {c3} | {s3} | **{stage}** |\n")

    # Normalization comparison
    lines.append("\n## Normalization Comparison\n\n")
    lines.append("| Image | div255 Top-1 Sim | imagenet Top-1 Sim | Winner | Δ |\n")
    lines.append("|---|---|---|---|---|\n")
    for row in rows:
        if not row.get("yolo", {}).get("detected"):
            continue
        d = (row.get("top3_div255") or [{}])[0].get("cosine_similarity")
        i = (row.get("top3_imagenet") or [{}])[0].get("cosine_similarity")
        if d is None and i is None:
            continue
        fname = row["short"]
        ds = f"{d:.4f}" if d is not None else "—"
        is_ = f"{i:.4f}" if i is not None else "—"
        winner = "**div255**" if (d or -9) >= (i or -9) else "**imagenet**"
        delta = f"{abs((d or 0)-(i or 0)):.4f}" if d is not None and i is not None else "—"
        lines.append(f"| `{fname}` | {ds} | {is_} | {winner} | {delta} |\n")

    # Root-cause analysis
    lines.append("\n## Root-Cause Analysis\n\n")

    # 1. YOLO
    lines.append("### Issue 1 — YOLO Output Layout & Confidence\n\n")
    for row in rows:
        yolo = row.get("yolo", {})
        if yolo:
            sh = yolo.get("out_shape", [])
            layout = "channels-first [attrs, candidates]" if len(sh)>=2 and sh[-2]<=8 else "channels-last or flat"
            lines.append(f"- Output tensor shape: `{sh}` → **{layout}**\n")
            lines.append(f"- Max raw confidence across all candidates: **{yolo.get('max_raw_conf',0):.4f}**\n")
            break

    lines.append("\n### Issue 2 — Re-ID Similarity Distribution\n\n")
    sims_div = [(row.get("top3_div255") or [{}])[0].get("cosine_similarity") for row in rows if row.get("top3_div255")]
    sims_imn = [(row.get("top3_imagenet") or [{}])[0].get("cosine_similarity") for row in rows if row.get("top3_imagenet")]
    sims_div = [s for s in sims_div if s is not None]
    sims_imn = [s for s in sims_imn if s is not None]
    if sims_div:
        lines.append(f"- **div255** — mean={sum(sims_div)/len(sims_div):.4f}  max={max(sims_div):.4f}  min={min(sims_div):.4f}\n")
    if sims_imn:
        lines.append(f"- **imagenet** — mean={sum(sims_imn)/len(sims_imn):.4f}  max={max(sims_imn):.4f}  min={min(sims_imn):.4f}\n")
    if sims_div and sims_imn:
        if max(sims_imn) > max(sims_div):
            lines.append("\n> **Finding:** ImageNet normalization yields higher top-1 similarity — the Re-ID/Flank models likely expect `(pixel/255 - mean) / std` preprocessing.\n")
        else:
            lines.append("\n> **Finding:** div255 normalization (`pixel / 255.0`) matches the model's expected input distribution.\n")

    lines.append("\n### Issue 3 — Flank Class Mapping\n\n")
    for row in rows:
        for norm in ("div255", "imagenet"):
            fl = row.get(f"flank_{norm}")
            if fl:
                pr = fl.get("probs", [])
                lines.append(f"- Sample flank probabilities ({norm}): Left={pr[0] if len(pr)>0 else '?':.4f}  Right={pr[1] if len(pr)>1 else '?':.4f}  Other={pr[2] if len(pr)>2 else '?':.4f}\n")
        break
    lines.append("- Class 0 = Left, Class 1 = Right, Class 2 = Other (verify against `flank_side` column in `biometric_profiles` table)\n")

    lines.append("\n### Issue 4 — YOLO False Positive / False Negative Risk\n\n")
    rejected = [r for r in rows if r.get("stage") == "REJECTED"]
    if rejected:
        lines.append(f"- {len(rejected)} image(s) rejected by YOLO (max conf < {YOLO_CONF_THRESHOLD}):\n")
        for r in rejected:
            yolo = r.get("yolo", {})
            lines.append(f"  - `{r['short']}`: max conf = {yolo.get('max_raw_conf',0):.4f}\n")
    else:
        lines.append("- All images passed the YOLO gate — no false negatives detected.\n")

    REPORT_PATH.parent.mkdir(parents=True, exist_ok=True)
    REPORT_PATH.write_text("".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()
