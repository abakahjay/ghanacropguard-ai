# How GhanaCropGuard AI works

*Built by Abakah Joshua ([portfolio](https://portfolio-8jmo.onrender.com/)). Live at
[ghanacropguard-web.onrender.com](https://ghanacropguard-web.onrender.com). Model 1.3.1, 30 November 2026.*

GhanaCropGuard AI takes a photo of a **cashew, cassava, maize or tomato leaf** and tells the user which of
**22 conditions** (diseases, pests or healthy) it most likely shows, how sure it is, the next two
possibilities, and plain-language guidance. Every result is a **preliminary assessment, not a diagnosis**.

This document explains the whole system, with most of the space on the model: what kind of machine learning
it is, where the data came from, how it was cleaned, trained, tested, chosen and served, and what the code looks like.

---

## Contents

1. [The short answer: what kind of AI is this?](#1-the-short-answer-what-kind-of-ai-is-this)
2. [The system at a glance](#2-the-system-at-a-glance)
3. [The data: where it came from](#3-the-data-where-it-came-from)
4. [Cleaning and splitting the data](#4-cleaning-and-splitting-the-data)
5. [The classifier: a CNN with transfer learning](#5-the-classifier-a-cnn-with-transfer-learning)
6. [How the classifier was trained](#6-how-the-classifier-was-trained)
7. [Measuring it: precision, recall, F1](#7-measuring-it-precision-recall-f1)
8. [Choosing the model to deploy](#8-choosing-the-model-to-deploy)
9. [The leaf check: logistic regression on CNN features](#9-the-leaf-check-logistic-regression-on-cnn-features)
10. [Export and serving: ONNX in the Node.js API](#10-export-and-serving-onnx-in-the-nodejs-api)
11. [Real-world test pictures](#11-real-world-test-pictures)
12. [Version history](#12-version-history)
13. [Limits](#13-limits)
14. [Where the code lives and how to rerun it](#14-where-the-code-lives-and-how-to-rerun-it)
15. [Data credits](#15-data-credits)

---

## 1. The short answer: what kind of AI is this?

| Question | Answer |
|---|---|
| Learning type | **Supervised learning.** Every training photo has a label (e.g. "cassava mosaic") and the model learns to reproduce the labels. |
| Task | **Multi-class image classification**: one photo in, one of 22 classes out (with a probability for each). |
| Algorithm for the disease classifier | A **convolutional neural network (CNN)**: **MobileNetV3-Large**, 4.23 million parameters. |
| Base model? | **Yes, transfer learning.** The CNN starts from weights pre-trained on **ImageNet** (1.28 M everyday photos, 1,000 classes, `timm` checkpoint `mobilenetv3_large_100.ra_in1k`). Its last layer is replaced with a 22-class layer, then the whole network is **fine-tuned** on crop photos. |
| Logistic regression? | **Yes, for the leaf check only.** A second, small model decides "is this a crop leaf at all?". It is a **logistic regression** on the CNN's internal features plus 10 colour statistics. |
| Reinforcement learning? | **No.** There is no agent, environment or reward. |
| Unsupervised learning? | **No learning step is unsupervised.** Data cleaning uses a *perceptual hash* (dHash) and union-find to group near-duplicate photos; that is a fixed algorithm, not learning. |
| Large language model? | **No.** The guidance text is written by people (checked against `docs/CONTENT_POLICY.md`), not generated. |
| Where it runs | Training: on a laptop CPU with PyTorch. Prediction: on the server (FullBackendd, Node.js) with **ONNX Runtime**, about 14 ms per photo on CPU. The Android app and website send the photo to the server. |

---

## 2. The system at a glance

**Offline, on the laptop (Python):** download photos → clean and split → train the CNN → evaluate → fit the
leaf check → export to ONNX → choose by validation score → a bundle (`model.onnx` + `meta.json`, SHA-256 checked).

**Online, for every photo:**

1. The user takes or picks a photo in the **website** (React) or **Android app** (Expo / React Native) and signs in.
2. The photo is uploaded over HTTPS to **FullBackendd** (Express, Node.js, MongoDB), `POST /api/v1/cropguard/predict`.
3. The API prepares the image exactly as in training, runs the bundle with **ONNX Runtime**, and gets 22
   probabilities plus a leaf score.
4. It returns the top 3 answers, the confidence, any warnings and guidance text, and saves the result to the
   user's history.

| Part | Repo / folder | Stack |
|---|---|---|
| ML pipeline, model bundles, test pictures | `FullBackendd/cropguard/` (`ml/`, `artifacts/`, `test_pics/`) | Python 3.12, PyTorch, timm, scikit-learn, ONNX |
| API (serves the model) | `FullBackendd` (`/api/v1/cropguard/*`) | Express, MongoDB, `onnxruntime-node`, `sharp` |
| Website | `ghanacropguard-ai/web` | React 19, Vite, Tailwind 4 |
| Android app | `ghanacropguard-ai/mobile` | Expo SDK 58, React Native |

---

## 3. The data: where it came from

### 3.1 Main dataset: CCMT (Ghana)

**CCMT** (Cashew, Cassava, Maize, Tomato) by Mensah et al. (2023), *Data in Brief* 49, 109306,
doi:[10.17632/bwh3zbpkpv.1](https://doi.org/10.17632/bwh3zbpkpv.1), licence **CC BY 4.0**. Photos were taken
on farms in Ghana by the dataset's authors and labelled with agricultural experts. We use its **raw** folders,
downloaded from Mendeley Data by `cropguard_ml.download` / `download_zip`, each file checked against the published
size and CRC.

- Raw images: **25,220** (the paper states 24,881; the public archive contains 339 more, and we report that rather than hide it)
- 22 classes:

| Crop | Classes |
|---|---|
| Cashew | anthracnose, gummosis, leaf miner, red rust, healthy |
| Cassava | bacterial blight, brown spot, green mite, mosaic, healthy |
| Maize | fall armyworm, grasshopper, leaf beetle, leaf blight, leaf spot, streak virus, healthy |
| Tomato | leaf blight, leaf curl, septoria leaf spot, verticillium wilt, healthy |

### 3.2 Extra training photos (added in model 1.3.0)

CCMT photos are whole-plant field shots. A farmer who picks one leaf and photographs it on a table looks
different, and the first model got only 45% of such photos right. So `cropguard_ml.extra_data` added
**~3,400 photos to the training split only**:

| Source | What | Photos | Licence |
|---|---|---|---|
| **PlantVillage** (Hughes & Salathé 2015, [GitHub](https://github.com/spMohanty/PlantVillage-Dataset)) | single leaves on a plain board, USA; mapped onto CCMT's maize and tomato classes (e.g. `Tomato___Late_blight` and `Tomato___Early_blight` → `tomato_leaf_blight`) | 3,189 | research dataset, cite the paper |
| **Cassava Leaf Disease Dataset** (Divyanth, Soni, Machavaram; Mendeley `3832tx2cb2`) | cassava field photos from India | 210 | CC BY 4.0 |

Validation and test stay **CCMT-only**, so every model's numbers are measured on the same Ghanaian photos and
can be compared directly.

### 3.3 Photos for the leaf check (not for disease training)

| Source | Role |
|---|---|
| **Imagenette** (10 ImageNet classes: dogs, churches, parachutes…) | "not a leaf" examples |
| **Caltech-101** minus its plant categories (bonsai, lotus, sunflower…) | "not a leaf" examples |
| Generated documents, app screenshots, flat colours and sensor noise | "not a leaf": things people send by mistake |
| ~4,200 more PlantVillage tomato and maize leaves (`ml.ps1 -Stage leaf-extra`) | extra "leaf" examples, used **only** by the leaf check |

### 3.4 Test pictures (`FullBackendd/cropguard/test_pics/`)

108 photos kept aside for demonstrations: 44 from the CCMT **test** split (2 per class) and 64 from other
sources (PlantVillage, Indian cassava, an Indian cashew dataset). None of them was used for training or for
choosing a model; every downloader excludes them by content hash and file name.

---

## 4. Cleaning and splitting the data

`cropguard_ml/prepare.py` turns the raw folders into clean train / validation / test splits. The main danger
in plant datasets is **leakage**: the same leaf photographed twice, once in training and once in testing, makes
the test score look better than it is. The steps:

1. **Decode every file** (EXIF-aware). 94 corrupt or undecodable files are removed.
2. **Exact duplicates** (same SHA-256): 828 sets. Copies within one class are kept once (604 dropped); copies
   that carry *different* labels (451 images) are removed entirely, because we cannot know which label is right.
3. **Near duplicates**: a 64-bit **difference hash (dHash)** of each image; photos in the same class whose hashes
   differ by ≤ 4 bits are joined into one **group** with union-find (2,021 such pairs). Groups never span splits.
4. **Group-aware, stratified 70 / 15 / 15 split** (seed 42): every class keeps its proportions, and a group of
   near-identical photos lands in one split only.
5. A **resized cache** (shorter side 288 px) for fast CPU training, made with the same resize function used at
   prediction time.

Result: **24,071 images** in 22,867 groups.

| Split | Images | Used for |
|---|---|---|
| Train | 16,839 (+ ~3,400 extra in 1.3.0) | learning the weights |
| Validation | 3,617 | early stopping, threshold setting, **choosing the model** |
| Test | 3,615 | **reporting only**, read once per model after training |

---

## 5. The classifier: a CNN with transfer learning

### 5.1 Why a CNN, and why MobileNetV3

A **convolutional neural network** learns small filters that slide over the image: early layers respond to
edges and colour blobs, middle layers to textures such as lesions, spots and insect damage, and late layers to
whole patterns ("mosaic-mottled cassava leaf"). This is the standard, proven approach for leaf-disease photos.

**MobileNetV3-Large** was chosen because it is accurate for its size and fast on a CPU, which matters because
the API runs on a small free server:

| Property | Value |
|---|---|
| Parameters | 4.23 million (ResNet-50 has 25 M) |
| Input | 224 × 224 RGB |
| Building block | *inverted residual* blocks with **depthwise-separable convolutions** (cheap), **squeeze-and-excitation** (re-weights channels), **hard-swish** activation |
| Output | 960 → 1280 feature vector ("penultimate features") → linear layer → **22 logits** → softmax → probabilities |
| CPU time | ~14 ms per photo (ONNX Runtime) |

EfficientNet-B0 and ConvNeXt-Tiny configs exist (`configs/efficientnet_b0.yaml`, `convnext_tiny.yaml`) but were
not trained: CPU benchmarks (`cropguard_ml.benchmark`) showed they would take many times longer per epoch.

### 5.2 Transfer learning

Training a CNN from random weights needs millions of photos. Instead the network starts from **ImageNet
weights**, so it already knows edges, textures and shapes, and only has to learn what separates the 22 crop
conditions. The code (`cropguard_ml/train.py`):

```python
def create_model(arch: str, num_classes: int, pretrained: bool = True, drop_rate: float = 0.2):
    import timm

    return timm.create_model(arch, pretrained=pretrained, num_classes=num_classes, drop_rate=drop_rate)
```

`timm.create_model("mobilenetv3_large_100.ra_in1k", pretrained=True, num_classes=22)` downloads the ImageNet
weights, throws away the 1,000-class layer and adds a fresh 22-class one.

### 5.3 What the network sees (preprocessing)

Every photo, in training checks, export and the live API, goes through the same steps
(`cropguard_ml/preprocess.py`, ported line for line to JavaScript in FullBackendd
`utils/cropguardPreprocess.js` and verified bit-identical):

```python
def preprocess_eval(img: Image.Image, cfg: PreprocessConfig):
    """PIL RGB image -> float32 CHW numpy array. Pure NumPy/PIL (no torch)."""
    img = center_crop(resize_short_side(img, cfg.resize_size), cfg.image_size)   # 256 bicubic, crop 224
    arr = np.asarray(img, dtype=np.float32) / 255.0
    arr = (arr - np.asarray(cfg.mean, dtype=np.float32)) / np.asarray(cfg.std, dtype=np.float32)  # ImageNet mean/std
    return np.ascontiguousarray(arr.transpose(2, 0, 1))
```

---

## 6. How the classifier was trained

### 6.1 Ingredients

| Ingredient | Setting | Why |
|---|---|---|
| Loss | **cross-entropy**, class-weighted (1/√frequency, mean 1), **label smoothing 0.1** | rare classes (maize fall armyworm: 198 train photos) still count; smoothing curbs over-confidence |
| Optimiser | **AdamW**, weight decay 0.02 | standard for fine-tuning CNNs |
| Learning rates | backbone 6e-4, new head 3e-3 (later runs lower) | the new layer learns faster than the pre-trained body |
| Schedule | linear warm-up (≤ 200 steps), then **cosine decay** | stable start, smooth finish |
| Head warm-up | epoch 0 trains only the new 22-class layer (backbone frozen) | the random new layer does not wreck the pre-trained weights |
| Regularisation | dropout 0.2 before the head; gradient clipping at 2.0 | less over-fitting, no exploding steps |
| Batch | 48 images, 224 × 224 | fits CPU memory |
| Early stopping | stop after 3 epochs with no gain in **validation macro-F1**; keep the best epoch | avoid over-fitting; never looks at test |
| Hardware | laptop CPU, 10–12 threads | no GPU was used |

The loss and optimiser in the code:

```python
# class weighting for imbalance: inverse sqrt frequency, normalised to mean 1
counts = np.bincount(train_ds.targets, minlength=num_classes).astype(np.float64)
w = 1.0 / np.sqrt(np.maximum(counts, 1))
w = w / w.mean()
criterion = nn.CrossEntropyLoss(weight=torch.tensor(w, dtype=torch.float32, device=device),
                                label_smoothing=cfg.get("label_smoothing", 0.1))
...
opt = torch.optim.AdamW(params, weight_decay=wd)           # backbone and head as two parameter groups
sched = torch.optim.lr_scheduler.LambdaLR(
    opt, lambda s: min(1.0, (s + 1) / max(1, warmup_steps))
    * 0.5 * (1 + math.cos(math.pi * min(1.0, s / total))))
```

One training step:

```python
logits = model(x)
loss = criterion(logits, y)
opt.zero_grad(set_to_none=True)
loss.backward()                                     # backpropagation
nn.utils.clip_grad_norm_(model.parameters(), 2.0)
opt.step()
sched.step()
```

### 6.2 Data augmentation (training only)

Each training photo is randomly changed every time it is used, so the network learns the disease rather than
one camera angle (`build_train_transform`):

```python
T.RandomResizedCrop(224, scale=(0.5, 1.0)),        # zoom and crop
T.RandomHorizontalFlip(), T.RandomVerticalFlip(),
T.RandomApply([T.RandomRotation(20)], p=0.3),
T.ColorJitter(0.25, 0.25, 0.2, 0.02),              # brightness, contrast, saturation, hue
T.ToTensor(), T.Normalize(mean, std),
T.RandomErasing(p=0.15, scale=(0.02, 0.12)),       # hide a small patch
```

Validation, test and live predictions never get augmentation.

### 6.3 Three training rounds

| Round | Config | Started from | Training data | Epochs (best) | Val macro-F1 |
|---|---|---|---|---|---|
| 1 → model 1.1.0 | `mobilenetv3.yaml` | ImageNet weights | CCMT train | 4, stopped by a 150-min budget (3) | 0.875 |
| 2 → model 1.2.0 | `mobilenetv3_ft.yaml` | round 1's best weights (`init_checkpoint`) | CCMT train | 5 (4) | 0.914 |
| 3 → model 1.3.0/1.3.1 | `mobilenetv3_multisource.yaml` | round 2's best weights | CCMT train + ~3,400 extra photos | 6 (4), 65 min | **0.930** |

Round 1 stopped while validation F1 was still rising, so round 2 simply continued training. Round 3 added photos
from other sources so the model copes with single-leaf and non-Ghanaian photos.

---

## 7. Measuring it: precision, recall, F1

For one class, say *cassava mosaic*:

- **Precision**: of the photos the model *called* mosaic, how many really were mosaic.
- **Recall**: of the photos that *really were* mosaic, how many the model found.
- **F1**: the harmonic mean of the two, `2·P·R / (P + R)`; high only if both are high.
- **Macro** average: the plain average over the 22 classes, so a rare class counts as much as a common one.
  This is stricter than accuracy, which is dominated by the big classes.
- **Top-3**: the right answer is among the three the app shows.
- **ECE** (expected calibration error): how far the stated confidence is from the real hit rate.

### Results on the 3,615 test photos (never used for training or choosing)

| Model | Accuracy | Macro precision | Macro recall | Macro F1 | Top-3 | Right crop |
|---|---|---|---|---|---|---|
| 1.1.0 | 89.1% | 0.880 | 0.896 | 0.885 | 99.1% | 99.7% |
| 1.2.0 | 92.1% | 0.913 | 0.913 | 0.912 | 99.3% | 99.8% |
| **1.3.0 / 1.3.1 (live)** | **93.3%** | **0.925** | **0.926** | **0.925** | **99.3%** | **99.7%** |

Per class (1.3.1), weakest first:

| Crop | Class | Precision | Recall | F1 | Test photos |
|---|---|---|---|---|---|
| Tomato | Leaf curl | 0.791 | 0.688 | 0.736 | 77 |
| Tomato | Verticillium wilt | 0.769 | 0.802 | 0.785 | 116 |
| Tomato | Leaf blight | 0.884 | 0.751 | 0.812 | 193 |
| Maize | Healthy | 0.794 | 0.871 | 0.831 | 31 |
| Maize | Leaf spot | 0.897 | 0.844 | 0.870 | 154 |
| Tomato | Septoria leaf spot | 0.843 | 0.904 | 0.872 | 344 |
| … | 16 more classes | 0.91–0.99 | 0.94–1.00 | 0.93–0.99 | |
| Cashew | Red rust | 0.988 | 0.996 | 0.992 | 252 |

Tomato diseases are the hardest: leaf blight, septoria leaf spot and verticillium wilt look alike, and the most
common mistake is *tomato leaf blight → septoria leaf spot* (32 photos). The full table, the confusion matrix
and the list of misclassified photos are in `docs/RESULTS.md`, generated by `cropguard_ml.results_doc`. No
figure there is typed by hand.

The model says how sure it is: mean confidence is 0.85 when right and 0.61 when wrong, and the app warns the
user when confidence is low or two answers are close.

---

## 8. Choosing the model to deploy

`cropguard_ml.select_model` applies a rule written **before** any test result was seen:

> the highest **validation** macro-F1 wins; if two models are within 0.5 percentage points, the one with lower
> CPU latency wins. Test metrics are reported for every model but never used for this choice.

This is what keeps the test score honest: if we picked whichever model scored best on the test set, the test
set would quietly become part of training.

---

## 9. The leaf check: logistic regression on CNN features

### 9.1 The problem

A classifier with 22 classes must answer one of the 22, so a photo of a shoe would come back as
"maize grasshopper, 41%". The leaf check stops that: photos that are not crop leaves get a polite refusal
(`422 not_a_leaf`) instead of a fake diagnosis.

### 9.2 The algorithm

`cropguard_ml/leaf_gate.py` fits a **binary logistic regression** ("leaf" / "not a leaf"). Its inputs are:

- the CNN's **1,280 penultimate features** for the photo (what the disease model "sees"), and
- **10 colour statistics** (added in 1.3.1): mean and spread of red/green/blue, mean and spread of saturation,
  "excess green", and the share of grey pixels.

```python
def colour_features(x: torch.Tensor, mean, std) -> torch.Tensor:
    """[N,3,H,W] normalised input -> [N, 10] colour statistics. Also traced into the ONNX graph."""
    rgb = (x * std + mean).clamp(0, 1)
    hi, lo = rgb.max(dim=1).values, rgb.min(dim=1).values
    sat = hi - lo
    r, g, b = rgb[:, 0], rgb[:, 1], rgb[:, 2]
    excess_green = torch.relu(g - torch.maximum(r, b))
    grey = (sat < 0.06).to(x.dtype)
    return torch.cat([rgb.mean(dim=(2, 3)), rgb.std(dim=(2, 3)),
                      torch.stack([sat.mean(dim=(1, 2)), sat.std(dim=(1, 2)),
                                   excess_green.mean(dim=(1, 2)), grey.mean(dim=(1, 2))], dim=1)], dim=1)
```

Positives are CCMT and PlantVillage leaves; negatives are Imagenette, Caltech-101 (no plants) and generated
documents/screenshots/noise. Every photo is also added once with a random **lighting change** (hard flash
shadow, darker/brighter, contrast, colour, rotation, crop), applied to leaves *and* non-leaves alike so that
"unusual lighting" never means "leaf". The regularisation strength `C` is chosen on validation:

```python
mu, sd = X["train"].mean(0), X["train"].std(0) + 1e-6
z = {k: (v - mu) / sd for k, v in X.items()}                      # standardise
for c in (0.001, 0.01, 0.1, 1.0):
    clf = LogisticRegression(C=c, max_iter=3000, class_weight="balanced")
    clf.fit(z["train"], Y["train"])
    p = clf.predict_proba(z["val"])[:, 1]
    thr = float(np.quantile(p[Y["val"] == 1], 1 - LEAF_RECALL))   # accept 99% of validation leaves
    ...
w = clf.coef_[0] / sd                                             # fold the scaling into one linear layer
b = float(clf.intercept_[0] - (clf.coef_[0] * mu / sd).sum())
```

### 9.3 Two thresholds: refuse, warn, accept

| Leaf score | What the API does |
|---|---|
| ≥ `threshold` (0.667; accepts 99% of validation leaves) | normal result |
| between `soft_threshold` (0.061) and `threshold` | result **with the warning** "This photo may not show a single crop leaf clearly…" (`possibly_not_leaf`) |
| < `soft_threshold` (refuses 98% of validation non-leaves) | refused: `422 not_a_leaf`, photo not stored |

The soft band was added because flash-lit single tomato leaves (hairy surface, hard shadow) look to the CNN
more like black-and-white etchings in Caltech-101 than like CCMT leaves, and were being refused.

| On test photos | Model 1.3.0 | Model 1.3.1 |
|---|---|---|
| Real leaves accepted | 98.9% | 99.9% (incl. warned) |
| Non-leaves refused | 99.9% | 98.0% refused, 2.0% shown with the warning |
| Outside test pictures that get a result | 86% | 97% |

---

## 10. Export and serving: ONNX in the Node.js API

1. `cropguard_ml.export` traces the PyTorch model **plus the leaf check** into one **ONNX** graph with two
   outputs, `logits` and `leaf_score`, and checks that ONNX Runtime gives the same answers as PyTorch on 32
   validation photos (logit difference < 0.001). It writes `meta.json`: classes, preprocessing, thresholds,
   metrics and the file's **SHA-256**.
2. The bundle is copied to FullBackendd `data/cropguard/model/` (`dev.ps1 -Stage api-model`).
3. On start-up the API loads it with **`onnxruntime-node`** after checking the SHA-256 and the class list. With
   no valid model, prediction returns **503 `model_unavailable`**, never a made-up answer.
4. For each upload (`utils/cropguardInference.js`): decode with `sharp`, apply the same preprocessing as
   Python, run the graph, softmax, take the top 3, add warnings:

```js
const best = tops[0];
const warnings = [];
if (best.confidence < lowConf) warnings.push("low_confidence");
if (k > 1 && best.confidence - tops[1].confidence < smallMargin) warnings.push("close_alternatives");
if (k > 1 && tops[1].crop !== best.crop && tops[1].confidence >= 0.15) warnings.push("crop_uncertain");
if (Math.min(img.width, img.height) < 160) warnings.push("low_resolution");
const score = out.leafScore;
if (score !== null && score < this.leafThreshold && score >= this.leafSoftThreshold) warnings.push("possibly_not_leaf");
...
isLeaf: score === null || score >= this.leafSoftThreshold,
```

5. The controller refuses non-leaves, stores the prediction and photo for the user's history, and returns the
   result with guidance from `data/cropguard/content.json`. That guidance describes visible signs and field
   practices only: **no pesticide names or doses**, and chemical decisions are referred to a MoFA extension
   officer (a test enforces this).

The website and Android app both call this API; the app resizes photos on the phone before upload. Because the
model lives on the server, **a new model reaches every user without an app update**.

---

## 11. Real-world test pictures

`cropguard_ml.score_folder` runs every photo in `test_pics/` through the same preprocessing, model and leaf check
as the live API (`test_pics/RESULTS.md`):

| Photos | Model | Right first time | Right in top 3 | Right crop | Healthy vs not | Get a result |
|---|---|---|---|---|---|---|
| 44 CCMT test photos | 1.1.0 | 84% | 95% | 100% | 93% | 100% |
| | 1.3.1 | 84% | 98% | 100% | 95% | 100% |
| 64 photos from other sources | 1.1.0 | 45% | 67% | 80% | 84% | 61% |
| | 1.3.1 | **94%** | **100%** | **100%** | **95%** | **97%** |

The 94% is optimistic: these photos come from the same public sources as some of
the extra training photos (different files), so photos taken on Ghanaian farms will likely score lower.

---

## 12. Version history

| Version | Date | Change | Test macro-F1 |
|---|---|---|---|
| 1.0.0 | 23 Oct 2026 | first MobileNetV3 run | 0.885 |
| 1.1.0 | 24 Oct 2026 | same weights + leaf check | 0.885 |
| 1.2.0 | 30 Nov 2026 | continued fine-tuning | 0.912 |
| 1.3.0 | 30 Nov 2026 | + ~3,400 photos from PlantVillage and Indian cassava | 0.925 |
| 1.3.1 | 30 Nov 2026 | leaf check rebuilt (lighting augmentation, more leaves, colour features) + soft warning band | 0.925 |

---

## 13. Limits

- The test photos come from the same Ghanaian dataset as the training photos (same cameras, seasons, framing).
  Accuracy on new farms, phones and lighting will be lower and has not been measured in a field trial.
- Tomato leaf blight, septoria leaf spot and verticillium wilt are often confused (F1 0.74–0.87).
- The model only knows 22 conditions of 4 crops. Anything else is still matched to one of them, which the app
  says on every result.
- About 2% of non-leaf photos get a result (with the warning) instead of a refusal.
- It is a preliminary, AI-assisted assessment, **not a diagnosis**.

---

## 14. Where the code lives and how to rerun it

| File (FullBackendd `cropguard/ml/cropguard_ml/`) | Does |
|---|---|
| `download.py`, `download_zip.py` | fetch CCMT from Mendeley Data, verify sizes/CRCs |
| `prepare.py` | clean, de-duplicate (SHA-256, dHash), group-aware split, resized cache |
| `labels.py` | the 22 canonical classes (mirrored in FullBackendd `data/cropguard/content.json`) |
| `preprocess.py` | resize, crop, normalise (mirrored in FullBackendd `utils/cropguardPreprocess.js`) |
| `data.py` | PyTorch datasets for CCMT and the extra photos |
| `train.py` | the training loop described in §6 |
| `evaluate.py` | test metrics, confusion matrix, misclassified list |
| `extra_data.py` | PlantVillage / Indian cassava downloads; `--leaf-check-only` for leaf-check photos |
| `leaf_gate.py` | the leaf check (§9) |
| `export.py` | ONNX export with parity checks and `meta.json` |
| `select_model.py` | the validation-only selection rule (§8) |
| `score_folder.py`, `results_doc.py`, `demo_samples.py`, `web_data.py` | reports and the website's figures |

Commands (Windows PowerShell, from `ghanacropguard-ai`; `scripts\ml.ps1` forwards to `FullBackendd\cropguard\ml.ps1`):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage setup          # Python 3.12 venv, CPU PyTorch
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage pipeline       # download → … → export → select
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage train -Model mobilenetv3_multisource
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage evaluate -Model mobilenetv3_multisource
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage leaf-gate -Model mobilenetv3_multisource
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage export -Model mobilenetv3_multisource -Version 1.3.1
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage score-pics     # real-world check
powershell -ExecutionPolicy Bypass -File scripts\dev.ps1 -Stage api-model     # install the bundle in FullBackendd
```

Tests: `cd FullBackendd/cropguard/ml && pytest -q` (29 tests) and, in FullBackendd,
`npm run test:cropguard` (31 tests, needs a local `*_test` MongoDB).

---

## 15. Data credits

- **CCMT**: Mensah, P. K. et al. (2023). *CCMT: Dataset for crop pest and disease detection.* Data in Brief 49,
  109306. doi:10.17632/bwh3zbpkpv.1. CC BY 4.0.
- **PlantVillage**: Hughes, D. P. & Salathé, M. (2015). *An open access repository of images on plant health to
  enable the development of mobile disease diagnostics.* arXiv:1511.08060.
- **Cassava Leaf Disease Dataset**: Divyanth, L. G., Soni, P., Machavaram, R. Mendeley Data 3832tx2cb2. CC BY 4.0.
- **Cashew Leaf Dataset** (test pictures only): Mate et al. Mendeley Data xx94td2tyt. CC BY 4.0.
- **Imagenette**: fast.ai. **Caltech-101**: Fei-Fei, Fergus & Perona (2004).
- **MobileNetV3**: Howard, A. et al. (2019). *Searching for MobileNetV3.* ICCV. Weights via `timm` (Wightman).
