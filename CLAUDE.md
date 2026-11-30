# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

GhanaCropGuard AI: classify a photo of a cashew, cassava, maize or tomato leaf into one of the CCMT dataset classes (disease / pest / healthy). It returns a confidence, the top alternatives and plain-language guidance. This repo holds the two clients; the API **and the ML pipeline** live in FullBackendd:

| Folder | Stack |
|---|---|
| ML (FullBackendd `cropguard/`) | `cropguard/ml`: Python package `cropguard_ml` (PyTorch + timm training, scikit-learn eval, ONNX export); `cropguard/artifacts` model bundles; `cropguard/test_pics` real-world test photos. Moved there 2026-11-30. |
| `web/` | React 19 + Vite, wouter, Tailwind 4, plain JavaScript (static site) |
| `mobile/` | Expo SDK 58, React Native 0.88, expo-router, plain JavaScript |
| API | **FullBackendd** (`../FullBackendd`, Express + Mongoose 9, deployed at https://fullbackendd.onrender.com), every route under `/api/v1/cropguard`. Its `CLAUDE.md` section "GhanaCropGuard AI" covers the server side. |

Results are framed as a preliminary assessment, **not a diagnosis**. Keep that framing in any user-facing text.

There is no Next.js and no Python backend any more (both were removed on 2026-10-23; the old sources are zipped next to this repo as `ghanacropguard-web-nextjs.zip` and `ghanacropguard-backend-fastapi.zip`). Don't reintroduce either, or TypeScript.

## Commands

The primary dev environment is Windows. `scripts/ml.ps1 -Stage <stage>` and `scripts/dev.ps1 -Stage <stage>` wrap everything; they are also VS Code tasks (`.vscode/tasks.json`). Each script's header comment lists its stages. ML needs Python 3.11 or 3.12 (PyTorch does not support 3.14). `dev.ps1` finds FullBackendd via `$env:FULLBACKEND_DIR` or the sibling folder.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage setup|test|download|download-zip|prepare|benchmark|smoke|train|evaluate|export|compare|pipeline  [-Model mobilenetv3|efficientnet_b0|convnext_tiny] [-Version 1.0.0]
powershell -ExecutionPolicy Bypass -File scripts\dev.ps1 -Stage api-setup|api-model|api-admin|api|api-test|web-setup|web|web-prod|web-e2e|mobile-setup|mobile|mobile-test
```

Running the tools directly:

```bash
# Lint (CI)
cd ../FullBackendd/cropguard && ruff check ml

# ML (from FullBackendd/cropguard/ml, venv at cropguard/ml/.venv; scripts\ml.ps1 here forwards to FullBackendd\cropguard\ml.ps1)
pytest -q
pytest tests/test_prepare_split.py::test_name -q
python -m cropguard_ml.train --config configs/smoke.yaml      # 2-epoch pipeline check, not for reporting

# API (from FullBackendd)
node app.js                                                   # :7004, Swagger for every app at /api-docs
CROPGUARD_TEST_MONGO_URI=mongodb://127.0.0.1:27017/cropguard_test npm run test:cropguard   # local *_test DB only

# Web (from web/)
npm ci && VITE_API_URL=http://localhost:7004 npm run dev      # :3000
npx eslint . && npm run build
npx playwright test          # needs FullBackendd + `npm run build && npm run preview`; PW_CHROMIUM=<chrome.exe> to use an installed Chrome

# Mobile (from mobile/)
npm ci --legacy-peer-deps                                     # --legacy-peer-deps is required
npx eslint . && npx jest
npx jest src/__tests__/api.test.js
EXPO_PUBLIC_API_URL=http://<lan-ip>:7004 npx expo start
```

## Architecture

**ML → API contract.** The pipeline (`download`/`download_zip` → `prepare` → `train --config configs/*.yaml` → `evaluate` → `export` → `select_model`) ends with a bundle (`model.onnx` + `meta.json`) activated as FullBackendd `cropguard/artifacts/models/active`. `select_model` chooses by **validation** macro-F1 only (test metrics never select; within 0.5 pp the lower CPU latency wins). `dev.ps1 -Stage api-model` copies the bundle into FullBackendd `data/cropguard/model`, where `onnxruntime-node` loads it once at startup after checking the sha256 in `meta.json`. Two things are mirrored across the repos and must change together:
- FullBackendd `cropguard/ml/cropguard_ml/preprocess.py` ↔ FullBackendd `utils/cropguardPreprocess.js` (a port of PIL's bicubic resize, centre crop and normalisation, verified bit-identical). The parameters come from `meta.json`.
- FullBackendd `cropguard/ml/cropguard_ml/labels.py` ↔ FullBackendd `data/cropguard/content.json` (`classes`; the class index is the sorted order of the canonical keys, and the API reads the labels for predictions from `meta.json`).

`web_data` and `demo_samples` generate `web/src/data/dataset.json`, `web/src/data/samples.json` and `web/public/samples/`. Do not hand-type any accuracy figure or dataset count; all of them come from these scripts. With no trained model, `samples.json` is `{"model": null, "samples": []}` and the pages show placeholders.

**API behaviour the clients rely on**: errors are always `{"detail": {"code", "message", "fields?"}}` (validation is 422 with `fields`); without a model, prediction routes return 503 `model_unavailable`, never a fake result; `image_url` is a path on the API server (`/api/v1/cropguard/predictions/<id>/image?sig=…`, signed, 1 h), so clients prefix the API origin (`absoluteUrl()` in both).

**Web** (`web/src`): `main.jsx` → `App.jsx` (wouter `Switch`; `Protected` gates `/app/*` and, with `admin`, `/admin`). `lib/client.js` calls FullBackendd directly with `Authorization: Bearer` from `localStorage` (`cg_token`); a 401 on a signed-in request clears it and sends the user to `/login?next=`. `lib/auth.jsx` holds the user; `lib/content.js` caches the public `/crops` and `/model/info`. Pages are in `src/pages`, shared UI in `src/components`. Because the token is in `localStorage`, the host's CSP (`render.yaml`, mirrored in `vite.config.js` `preview.headers`) allows only this site's scripts and connections to FullBackendd. Keep `?next=` values through `safeNext()`.

**Mobile** calls the API directly and keeps the token in `expo-secure-store`. The base URL (FullBackendd origin) is resolved in this order: in-app Server setting, `EXPO_PUBLIC_API_URL`, `app.config.js` `extra.apiUrl` (default `http://10.0.2.2:7004`); paths get `API_PREFIX`. Images are resized on the device before upload. `mobile/AGENTS.md` has the Expo rules: `npx expo install` to add packages, don't hand-edit `ios/`/`android/`, check the versioned Expo docs rather than memory.

## Generated files

FullBackendd `cropguard/ml/data/`, `cropguard/ml/runs/*/best.pt`, `cropguard/artifacts/**/*.onnx`, `cropguard/logs/`, plus `logs/`, `web/dist/` and `web/e2e/.results/` are generated or large. Don't edit or commit them.

## Content rules for guidance text

Per-class guidance lives in FullBackendd `data/cropguard/content.json` and follows `docs/CONTENT_POLICY.md`:
- Describe visible signs and cultural or field-hygiene practices only.
- **No pesticide product names, doses or guaranteed cures.** Refer chemical decisions to a MoFA extension officer. FullBackendd `test/cropguard/unit.test.js` enforces this.
- Cite only real organisations (CABI, IITA, FAO, MoFA, PlantVillage).
- Translations go in parallel `guidance.<lang>` objects and are enabled through `supportedLanguages` only after a fluent speaker has reviewed them.

Further docs: `docs/HOW_IT_WORKS.md` (how the model and system work, with a PDF copy), `docs/API.md`, `docs/DEPLOYMENT.md`, `docs/MOBILE.md` (EAS builds), `docs/DATA.md`, `docs/TROUBLESHOOTING.md`.

## Skills to use

Load these skills (they are installed for this user) before working in this repo:
- `/vibe-code-legal-audit` – security, privacy and legal hardening of the backend and every app that calls it
- `/solveweb` – debugging and fixing web/API problems
- `/web-across-platform` – make sure every change still works for all clients: the web apps, the Expo mobile app and the static pages
- `/impeccable` – UI/UX quality, accessibility, responsive behaviour, polish and audits
- `/design-taste-frontend` – art direction for pages and app screens
- `/emil-design-eng` – interaction details, motion and component craft

The FullBackendd API is shared by many live apps (Nsoro, GH-GPT, CleanBridge, SeedBridge, GhanaCropGuard web and mobile, the portfolio and the static MTN/AFA pages). Before changing any route, middleware, error shape, CORS, auth or rate limit, grep those apps' folders in `Desktop/VS Projects` for what they use, and keep each of them working.

## Model (2026-11-30)

Live: **mobilenetv3_large_100-1.3.1** (CNN, MobileNetV3-Large, ImageNet transfer learning; trained in three rounds: CCMT → continued fine-tune → + ~3,400 PlantVillage/Indian-cassava training photos). Test (3,615 CCMT photos): accuracy 0.933, macro precision 0.925, recall 0.926, F1 0.925 (1.1.0 was 0.891/0.880/0.896/0.885). Full explanation for readers: `docs/HOW_IT_WORKS.md` and its PDF `docs/HOW_IT_WORKS.pdf` (regenerate the PDF when the .md changes). Generated figures: `docs/RESULTS.md`; real-world check: FullBackendd `cropguard/test_pics/RESULTS.md`. Open: 2 of 5 flash-lit healthy tomato photos in test_pics are still refused by the leaf check.

## Leaf check and Android release

- The model bundle has a second ONNX output, `leaf_score` (FullBackendd `cropguard/ml/cropguard_ml/leaf_gate.py`, folded in by `export`): logistic regression on the CNN's 1,280 penultimate features plus 10 colour statistics (`colour_features`, traced into the graph; since 1.3.1), fitted with lighting-augmented leaves and non-leaves and the leaf-check-only photos from `ml.ps1 -Stage leaf-extra`.
- Two thresholds in `meta.leaf_gate`: below `soft_threshold` FullBackendd refuses with `422 not_a_leaf` (web and mobile show a toast asking for a leaf photo); between `soft_threshold` and `threshold` it returns the result with the `possibly_not_leaf` warning (both clients render API warnings generically, no client code needed). Bundles without `soft_threshold` behave as before. Refit with `scripts\ml.ps1 -Stage leaf-gate` before exporting a new model, and keep the toast handling in both clients.
- The model runs on the server only; the APK has no model, so a new model needs no APK rebuild.
- Android APK: `scripts\dev.ps1 -Stage mobile-apk` (see `docs/MOBILE.md`: needs ninja 1.12+, builds from `C:\gcg-build`, signs with the key in `%USERPROFILE%\.android-keys`). Publish it as `GhanaCropGuard.apk` on a GitHub Release; the Get the app page links to `releases/latest/download/GhanaCropGuard.apk`.

## Production hardening — continue here

Audited 2026-11-28 (`PRODUCTION_AUDIT.md`): e2e 8/8, mobile jest 15/15, ML pytest 29/29 (now in FullBackendd `cropguard/`), CSP verified on 10 pages. Added robots/sitemap/canonical; mobile `npm audit fix` (highs gone). Open: Expo SDK upgrade for the moderates.
