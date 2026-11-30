# Results

_Generated 2026-11-30 07:41 by `python -m cropguard_ml.results_doc` from the pipeline's own output files. Re-run it after training to refresh. No figure here is typed by hand._

## 1. Dataset

- Raw images downloaded from the CCMT "Raw Data" folders (Mendeley Data, DOI 10.17632/bwh3zbpkpv.1): **25,220**, each checked against the published size/CRC.
- The data article states 24,881 raw images; the public archive actually contains 25,220 (+339). We used every file in the archive and report the difference instead of silently matching the paper's figure.
- Corrupt or undecodable files removed: 94
- Exact-duplicate sets (identical SHA-256): 828; same-class copies dropped: 604; images whose identical copy carries a *different* label (excluded entirely): 451
- Near-duplicate pairs (dHash ≤ 4 bits): 2021 within a class (kept together in one split), 2103 across classes (reported)
- Images used: **24,071** in 22,867 leakage groups, 22 classes
- Group-aware stratified split 70/15/15 (seed 42): train 16,839 · validation 3,617 · test 3,615

Per-class image counts after cleaning:

| Crop | Class | Train | Val | Test | Total |
|---|---|---|---|---|---|
| Cashew | Anthracnose | 1209 | 260 | 260 | 1729 |
| Cashew | Gummosis | 274 | 59 | 59 | 392 |
| Cashew | Healthy | 957 | 206 | 205 | 1368 |
| Cashew | Leaf miner | 964 | 207 | 207 | 1378 |
| Cashew | Red rust | 1176 | 253 | 252 | 1681 |
| Cassava | Bacterial blight | 1814 | 389 | 389 | 2592 |
| Cassava | Brown spot | 1025 | 220 | 220 | 1465 |
| Cassava | Green mite | 710 | 152 | 152 | 1014 |
| Cassava | Healthy | 835 | 179 | 179 | 1193 |
| Cassava | Mosaic | 778 | 167 | 167 | 1112 |
| Maize | Fall armyworm | 198 | 43 | 43 | 284 |
| Maize | Grasshopper | 471 | 101 | 101 | 673 |
| Maize | Healthy | 141 | 31 | 31 | 203 |
| Maize | Leaf beetle | 653 | 140 | 140 | 933 |
| Maize | Leaf blight | 549 | 118 | 118 | 785 |
| Maize | Leaf spot | 719 | 154 | 154 | 1027 |
| Maize | Streak virus | 641 | 138 | 138 | 917 |
| Tomato | Healthy | 323 | 70 | 70 | 463 |
| Tomato | Leaf blight | 899 | 193 | 193 | 1285 |
| Tomato | Leaf curl | 357 | 77 | 77 | 511 |
| Tomato | Septoria leaf spot | 1606 | 344 | 344 | 2294 |
| Tomato | Verticillium wilt | 540 | 116 | 116 | 772 |

![Class distribution](../ml/data/prepared/class_distribution.png)

## 2. Hardware and training cost

Measured on the development laptop (CPU only, no GPU) before training:

| Architecture | Params (M) | Train img/s | Inference img/s | Est. min/epoch |
|---|---|---|---|---|
| mobilenetv3_large_100 | 4.23 | 20.3 | 81.7 | 14.0 |
| efficientnet_b0 | 4.04 | 11.7 | 53.8 | 24.2 |
| convnext_tiny | 27.84 | 3.5 | 12.6 | 81.0 |

Epoch counts and time budgets in `ml/configs/*.yaml` were set from these measurements.

## 3. Model comparison (held-out test split)

| Run | Architecture | Params (M) | Val macro-F1 | Test accuracy | Test top-3 | Test macro-F1 | ECE (15 bins) | CPU ms/img (p50) | Epochs / minutes |
|---|---|---|---|---|---|---|---|---|---|
| mobilenetv3_large | mobilenetv3_large_100.ra_in1k | 4.23 | 0.8749 | 89.13% | 99.11% | 0.8848 | 0.0786 | 41.87 | – |
| efficientnet_b0 | not trained/evaluated yet | – | – | – | – | – | – | – | – |
| convnext_tiny | not trained/evaluated yet | – | – | – | – | – | – | – | – |
| mobilenetv3_large_ft | mobilenetv3_large_100.ra_in1k | 4.23 | 0.9144 | 92.06% | 99.25% | 0.9117 | 0.1012 | 23.77 | – |
| mobilenetv3_large_ms | mobilenetv3_large_100.ra_in1k | 4.23 | 0.9303 | 93.33% | 99.28% | 0.9250 | 0.1002 | 13.85 | 6 / 65.5 |

The test split was used once per model, after training and model selection rules were fixed.

## 4. Deployed model

- Selected bundle: **mobilenetv3_large_100-1.3.0** (`mobilenetv3_large_100.ra_in1k`)
- Rule: Rule (fixed before any test result was seen): highest validation macro-F1; if two models are
within 0.5 percentage points, prefer the one with lower CPU latency. Test metrics are reported
for every model but never used for this choice.
- Validation macro-F1 0.9303, CPU p50 13.85 ms per image

## 5. Per-class test results — mobilenetv3_large_ms

Test images: 3,615 · accuracy 93.33% · macro precision 0.9250 · macro recall 0.9264 · weighted F1 0.9328 · crop identified correctly 99.72%

Sorted from weakest to strongest F1:

| Crop | Class | Precision | Recall | F1 | Test images |
|---|---|---|---|---|---|
| Tomato | Leaf curl | 0.791 | 0.688 | 0.736 | 77 |
| Tomato | Verticillium wilt | 0.769 | 0.802 | 0.785 | 116 |
| Tomato | Leaf blight | 0.884 | 0.751 | 0.812 | 193 |
| Maize | Healthy | 0.794 | 0.871 | 0.831 | 31 |
| Maize | Leaf spot | 0.897 | 0.844 | 0.870 | 154 |
| Tomato | Septoria leaf spot | 0.843 | 0.904 | 0.872 | 344 |
| Maize | Leaf blight | 0.911 | 0.958 | 0.934 | 118 |
| Maize | Streak virus | 0.937 | 0.964 | 0.950 | 138 |
| Maize | Fall armyworm | 0.953 | 0.953 | 0.953 | 43 |
| Cassava | Brown spot | 0.942 | 0.968 | 0.955 | 220 |
| Cashew | Anthracnose | 0.968 | 0.942 | 0.955 | 260 |
| Cassava | Bacterial blight | 0.964 | 0.954 | 0.959 | 389 |
| Tomato | Healthy | 0.921 | 1.000 | 0.959 | 70 |
| Cassava | Green mite | 0.961 | 0.961 | 0.961 | 152 |
| Cashew | Leaf miner | 0.957 | 0.966 | 0.962 | 207 |
| Maize | Leaf beetle | 0.985 | 0.957 | 0.971 | 140 |
| Cashew | Healthy | 0.966 | 0.980 | 0.973 | 205 |
| Cashew | Gummosis | 0.983 | 0.966 | 0.974 | 59 |
| Maize | Grasshopper | 0.971 | 0.990 | 0.980 | 101 |
| Cassava | Mosaic | 0.982 | 0.982 | 0.982 | 167 |
| Cassava | Healthy | 0.983 | 0.983 | 0.983 | 179 |
| Cashew | Red rust | 0.988 | 0.996 | 0.992 | 252 |

Most frequent confusions:

| True class | Predicted as | Images |
|---|---|---|
| Leaf blight | Septoria leaf spot | 32 |
| Verticillium wilt | Septoria leaf spot | 16 |
| Bacterial blight | Brown spot | 13 |
| Septoria leaf spot | Verticillium wilt | 12 |
| Leaf blight | Verticillium wilt | 11 |
| Leaf spot | Leaf blight | 10 |
| Leaf curl | Septoria leaf spot | 10 |
| Septoria leaf spot | Leaf curl | 10 |
| Septoria leaf spot | Leaf blight | 8 |
| Anthracnose | Leaf miner | 8 |
| Brown spot | Bacterial blight | 7 |
| Leaf spot | Healthy | 7 |

Mean confidence when correct 0.849, when wrong 0.610.

![Normalised confusion matrix](https://github.com/abakahjay/FullBackendd/raw/main/cropguard/ml/runs/mobilenetv3_large_ms/test_confusion_matrix_normalized.png)

Misclassified test images are listed in FullBackendd `cropguard/ml/runs/mobilenetv3_large_ms/test_misclassified.csv`.

## Limits of these numbers

- All images come from one dataset collected in Ghana; test images share its cameras, seasons and framing. Accuracy on new farms, phones and lighting will be lower and has not been measured.
- The near-duplicate grouping reduces, but cannot fully rule out, leakage between visually similar photos.
- No field trial with farmers or extension officers has been carried out.
- The app reports a preliminary, AI-assisted assessment, not a diagnosis.
