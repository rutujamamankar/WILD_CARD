# WildHack Tiger Pipeline — Batch Diagnostic Report

**Generated:** 2026-10-16 22:28:04  
**Database:** `assets/db/wildcard.db` — 56 tigers · 112 biometric profiles  
**Catalog:** T-01 (Matkasur), T-02 (Maya), T-03 (Choti Madhu), T-04 (Bajrang), T-05 (Wagdoh), T-06 (Gabbar), T-07 (Shivaji), T-08 (Rudra), T-09 (Choti Tara), T-10 (Taru), T-11 (Mowgli), T-12 (Balram), T-13 (Veera), T-14 (Sheru), T-15 (Roma), T-16 (Sonam), T-17 (Geeta), T-18 (Lara), T-19 (Madhuri), T-20 (Khali), T-21 (Scarface), T-22 (Namdeo), T-23 (Xylo), T-24 (Sharmili), T-25 (Katezari Male), T-26 (Lightning), T-27 (Surya), T-28 (Ira), T-29 (Jharna), T-30 (Shambhu), T-31 (Meera), T-32 (Bhima), T-33 (Urvashi), T-34 (Arjun), T-35 (Tara), T-36 (Nakshatra), T-37 (Trishul), T-38 (Century), T-39 (Sitara), T-40 (Karna), T-41 (Ananya), T-42 (Durgapur Male), T-43 (Roarer), T-44 (Narmada), T-45 (Shaktiman), T-46 (Kaveri), T-47 (Kolsa Prince), T-48 (Godavari), T-49 (Brahma), T-50 (Yuvraj), T-51 (Ritesh Bhai), T-52 (Bhavesh Kirtankar), T-53 (meko nahi malum), T-54 (Jay Bante (Dominant Male)), T-55 (chhota bhaii), T-56 (ye wala naya hai)  
**YOLO gate:** ≥ 0.55 · **Min box area:** 1%  
**Re-ID accept:** ≥ 0.65 · **Review band:** [0.5, 0.65)  

## Summary

- ✅ VERIFIED: **12**
- 🔍 REVIEW: **1**
- ⚠️ UNVERIFIED: **1**
- 🚫 REJECTED: **0**
- ❌ ERROR: **0**

## Per-Image Diagnostic Table

| Image | YOLO Conf | Crop% | Box (px) | Flank | Flank% | Norm | Re-ID dim | L2 | Top-1 Match | Top-1 Sim | Top-2 | Top-2 Sim | Top-3 | Top-3 Sim | **Status** |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `test_tiger.jpg` | 0.7899 | 37.7% | 53,51→413,311 | Left | 100.0% | imagenet | 512 | 1.000 | T-25 (Katezari Male) | 0.7007 | T-25 (Katezari Male) | 0.6938 | T-53 (meko nahi malum) | 0.6619 | **✅ VERIFIED** |
| `tiger.jpeg` | 0.8285 | 12.7% | 1015,605→1527,1006 | Right | 97.6% | div255 | 512 | 1.000 | T-11 (Mowgli) | 0.7393 | T-21 (Scarface) | 0.6376 | T-06 (Gabbar) | 0.5551 | **✅ VERIFIED** |
| `tiger.png` | 0.8285 | 12.7% | 1015,605→1527,1006 | Right | 97.6% | div255 | 512 | 1.000 | T-11 (Mowgli) | 0.7393 | T-21 (Scarface) | 0.6376 | T-06 (Gabbar) | 0.5551 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (1).jpeg` | 0.7912 | 7.8% | 872,170→1298,433 | Left | 100.0% | imagenet | 512 | 1.000 | T-02 (Maya) | 0.9965 | T-02 (Maya) | 0.9962 | T-35 (Tara) | 0.4742 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (2).jpeg` | 0.8073 | 16.5% | 560,164→1246,510 | Other | 67.9% | div255 | 512 | 1.000 | T-46 (Kaveri) | 0.3091 | T-27 (Surya) | 0.2326 | T-05 (Wagdoh) | 0.2269 | **⚠️ UNVERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (3).jpeg` | 0.6500 | 2.0% | 155,298→354,441 | Left | 84.3% | imagenet | 512 | 1.000 | T-11 (Mowgli) | 0.8472 | T-50 (Yuvraj) | 0.6888 | T-17 (Geeta) | 0.6358 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (4).jpeg` | 0.7549 | 3.3% | 445,335→755,487 | Other | 100.0% | imagenet | 512 | 1.000 | T-11 (Mowgli) | 0.9938 | T-17 (Geeta) | 0.5840 | T-36 (Nakshatra) | 0.5578 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.24.41 PM.jpeg` | 0.8139 | 25.5% | 640,348→1489,781 | Right | 100.0% | imagenet | 512 | 1.000 | T-35 (Tara) | 0.9960 | T-51 (Ritesh Bhai) | 0.6588 | T-35 (Tara) | 0.6302 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.25.08 PM (1).jpeg` | 0.7986 | 8.0% | 83,426→541,676 | Other | 99.7% | div255 | 512 | 1.000 | T-50 (Yuvraj) | 0.8961 | T-30 (Shambhu) | 0.7851 | T-50 (Yuvraj) | 0.7688 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.25.08 PM.jpeg` | 0.8758 | 4.3% | 891,446→1173,665 | Right | 82.8% | imagenet | 512 | 1.000 | T-16 (Sonam) | 0.6495 | T-16 (Sonam) | 0.5901 | T-45 (Shaktiman) | 0.2930 | **🔍 REVIEW** |
| `WhatsApp Image 2026-10-16 at 9.25.09 PM (1).jpeg` | 0.7840 | 2.6% | 784,476→947,703 | Other | 100.0% | div255 | 512 | 1.000 | T-50 (Yuvraj) | 0.7899 | T-50 (Yuvraj) | 0.7182 | T-11 (Mowgli) | 0.7014 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.25.09 PM (2).jpeg` | 0.7028 | 6.6% | 961,399→1272,703 | Other | 95.1% | imagenet | 512 | 1.000 | T-11 (Mowgli) | 0.9794 | T-17 (Geeta) | 0.6103 | T-36 (Nakshatra) | 0.5464 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.25.09 PM.jpeg` | 0.6550 | 2.5% | 37,592→300,726 | Other | 100.0% | imagenet | 512 | 1.000 | T-38 (Century) | 0.7882 | T-37 (Trishul) | 0.7491 | T-50 (Yuvraj) | 0.7131 | **✅ VERIFIED** |
| `WhatsApp Image 2026-10-16 at 9.25.20 PM.jpeg` | 0.7870 | 2.5% | 809,380→988,584 | Other | 99.9% | div255 | 512 | 1.000 | T-50 (Yuvraj) | 0.7715 | T-50 (Yuvraj) | 0.7646 | T-12 (Balram) | 0.7178 | **✅ VERIFIED** |

## Normalization Comparison

| Image | div255 Top-1 Sim | imagenet Top-1 Sim | Winner | Δ |
|---|---|---|---|---|
| `test_tiger.jpg` | 0.5918 | 0.7007 | **imagenet** | 0.1089 |
| `tiger.jpeg` | 0.7393 | 0.7018 | **div255** | 0.0375 |
| `tiger.png` | 0.7393 | 0.7018 | **div255** | 0.0375 |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (1).jpeg` | 0.9903 | 0.9965 | **imagenet** | 0.0062 |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (2).jpeg` | 0.3091 | 0.2727 | **div255** | 0.0364 |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (3).jpeg` | 0.8014 | 0.8472 | **imagenet** | 0.0459 |
| `WhatsApp Image 2026-10-16 at 9.24.24 PM (4).jpeg` | 0.9849 | 0.9938 | **imagenet** | 0.0089 |
| `WhatsApp Image 2026-10-16 at 9.24.41 PM.jpeg` | 0.9832 | 0.9960 | **imagenet** | 0.0128 |
| `WhatsApp Image 2026-10-16 at 9.25.08 PM (1).jpeg` | 0.8961 | 0.8790 | **div255** | 0.0170 |
| `WhatsApp Image 2026-10-16 at 9.25.08 PM.jpeg` | 0.6026 | 0.6495 | **imagenet** | 0.0470 |
| `WhatsApp Image 2026-10-16 at 9.25.09 PM (1).jpeg` | 0.7899 | 0.7672 | **div255** | 0.0227 |
| `WhatsApp Image 2026-10-16 at 9.25.09 PM (2).jpeg` | 0.9141 | 0.9794 | **imagenet** | 0.0653 |
| `WhatsApp Image 2026-10-16 at 9.25.09 PM.jpeg` | 0.7247 | 0.7882 | **imagenet** | 0.0635 |
| `WhatsApp Image 2026-10-16 at 9.25.20 PM.jpeg` | 0.7715 | 0.6746 | **div255** | 0.0969 |

## Root-Cause Analysis

### Issue 1 — YOLO Output Layout & Confidence

- Output tensor shape: `[1, 5, 8400]` → **channels-first [attrs, candidates]**
- Max raw confidence across all candidates: **0.7899**

### Issue 2 — Re-ID Similarity Distribution

- **div255** — mean=0.7742  max=0.9903  min=0.3091
- **imagenet** — mean=0.7820  max=0.9965  min=0.2727

> **Finding:** ImageNet normalization yields higher top-1 similarity — the Re-ID/Flank models likely expect `(pixel/255 - mean) / std` preprocessing.

### Issue 3 — Flank Class Mapping

- Sample flank probabilities (div255): Left=0.4329  Right=0.0000  Other=0.5671
- Sample flank probabilities (imagenet): Left=0.9997  Right=0.0000  Other=0.0003
- Class 0 = Left, Class 1 = Right, Class 2 = Other (verify against `flank_side` column in `biometric_profiles` table)

### Issue 4 — YOLO False Positive / False Negative Risk

- All images passed the YOLO gate — no false negatives detected.
