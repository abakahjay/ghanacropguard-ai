# Results

_Generated 2026-11-30 06:19 by `python -m cropguard_ml.results_doc` from the pipeline's own output files. Re-run it after training to refresh. No figure here is typed by hand._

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

The test split was used once per model, after training and model selection rules were fixed.

## 4. Deployed model

- Selected bundle: **mobilenetv3_large_100-1.2.0** (`mobilenetv3_large_100.ra_in1k`)
- Rule: Rule (fixed before any test result was seen): highest validation macro-F1; if two models are
within 0.5 percentage points, prefer the one with lower CPU latency. Test metrics are reported
for every model but never used for this choice.
- Validation macro-F1 0.9144, CPU p50 23.77 ms per image

## 5. Per-class test results — mobilenetv3_large_ft

Test images: 3,615 · accuracy 92.06% · macro precision 0.9132 · macro recall 0.9127 · weighted F1 0.9199 · crop identified correctly 99.81%

Sorted from weakest to strongest F1:

| Crop | Class | Precision | Recall | F1 | Test images |
|---|---|---|---|---|---|
| Tomato | Leaf curl | 0.750 | 0.545 | 0.632 | 77 |
| Tomato | Verticillium wilt | 0.704 | 0.759 | 0.730 | 116 |
| Tomato | Leaf blight | 0.809 | 0.746 | 0.776 | 193 |
| Maize | Leaf spot | 0.852 | 0.857 | 0.854 | 154 |
| Maize | Healthy | 0.844 | 0.871 | 0.857 | 31 |
| Tomato | Septoria leaf spot | 0.837 | 0.881 | 0.858 | 344 |
| Maize | Leaf blight | 0.887 | 0.932 | 0.909 | 118 |
| Cassava | Brown spot | 0.903 | 0.968 | 0.934 | 220 |
| Maize | Streak virus | 0.955 | 0.920 | 0.937 | 138 |
| Tomato | Healthy | 0.886 | 1.000 | 0.940 | 70 |
| Cassava | Bacterial blight | 0.965 | 0.920 | 0.942 | 389 |
| Cashew | Anthracnose | 0.972 | 0.927 | 0.949 | 260 |
| Maize | Fall armyworm | 0.953 | 0.953 | 0.953 | 43 |
| Cashew | Leaf miner | 0.952 | 0.966 | 0.959 | 207 |
| Cassava | Green mite | 0.967 | 0.954 | 0.960 | 152 |
| Cashew | Healthy | 0.953 | 0.985 | 0.969 | 205 |
| Maize | Leaf beetle | 0.985 | 0.964 | 0.975 | 140 |
| Cassava | Healthy | 0.962 | 0.994 | 0.978 | 179 |
| Cassava | Mosaic | 0.982 | 0.982 | 0.982 | 167 |
| Cashew | Gummosis | 1.000 | 0.966 | 0.983 | 59 |
| Maize | Grasshopper | 0.980 | 0.990 | 0.985 | 101 |
| Cashew | Red rust | 0.992 | 0.996 | 0.994 | 252 |

Most frequent confusions:

| True class | Predicted as | Images |
|---|---|---|
| Leaf blight | Septoria leaf spot | 25 |
| Bacterial blight | Brown spot | 23 |
| Septoria leaf spot | Leaf blight | 21 |
| Verticillium wilt | Septoria leaf spot | 18 |
| Leaf blight | Verticillium wilt | 17 |
| Leaf curl | Septoria leaf spot | 16 |
| Septoria leaf spot | Verticillium wilt | 13 |
| Leaf spot | Leaf blight | 13 |
| Streak virus | Leaf spot | 10 |
| Anthracnose | Leaf miner | 9 |
| Verticillium wilt | Leaf blight | 8 |
| Anthracnose | Healthy | 7 |

Mean confidence when correct 0.839, when wrong 0.601.

![Normalised confusion matrix](https://github.com/abakahjay/FullBackendd/raw/main/cropguard/ml/runs/mobilenetv3_large_ft/test_confusion_matrix_normalized.png)

Misclassified test images are listed in FullBackendd `cropguard/ml/runs/mobilenetv3_large_ft/test_misclassified.csv`.

## Limits of these numbers

- All images come from one dataset collected in Ghana; test images share its cameras, seasons and framing. Accuracy on new farms, phones and lighting will be lower and has not been measured.
- The near-duplicate grouping reduces, but cannot fully rule out, leakage between visually similar photos.
- No field trial with farmers or extension officers has been carried out.
- The app reports a preliminary, AI-assisted assessment, not a diagnosis.
