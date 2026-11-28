# Production audit: GhanaCropGuard AI (web, mobile, ML)

Audited 2026-11-28 with the `production-ready-app` skill. Web: React + Vite static site (`https://ghanacropguard-web.onrender.com`). Mobile: Expo. ML: Python pipeline producing the ONNX bundle.
The API (`/api/v1/cropguard`) is in FullBackendd: 31 tests (`npm run test:cropguard`) and the accuracy check (88.9%, macro F1 88.1%) are recorded in its `PRODUCTION_AUDIT.md`.

## Tests run 2026-11-28
| Suite | Result |
|---|---|
| Web e2e (Playwright, desktop + Pixel 7) against a local FullBackendd on a throwaway `*_test` DB with the tiny model: landing/guides, sign-in/forgot/reset, **register → upload → result → history → delete**, admin dashboard protected | ✅ 8/8 |
| Web pages under the production CSP from `render.yaml` (headless Chromium, live API): 10 pages incl. `/crops/*`, `/app` redirects to sign-in | ✅ 0 violations |
| Web `eslint .`, build, `npm audit --omit=dev` | ✅ clean, 0 vulnerabilities |
| Mobile jest | ✅ 15/15 |
| ML `pytest` | ✅ 22/22 |

## Fixed
| Sev | Finding | Fix |
|---|---|---|
| 🟠 | Mobile: 3 high advisories (`@expo/cli`, `node-forge`, `zod`; build/dev tooling, not in the app bundle). | `npm audit fix` (non-breaking); jest still 15/15. 22 moderates remain: npm's only "fix" is a major Expo downgrade. Clear them with the next Expo SDK upgrade (`npx expo install --fix`). |
| 🟡 | No `robots.txt`/`sitemap.xml`/canonical. | Added; robots blocks `/app`, `/admin`, `/auth/`, `/reset-password`; sitemap lists the crop guides. |

## Already good
Strict CSP (`script-src 'self'`, `connect-src` API only), HSTS, COOP/CORP, `X-Frame-Options`, Permissions-Policy (camera self only) · token in `expo-secure-store` on mobile · service worker no-cache · no XSS sinks · "preliminary assessment, not a diagnosis" wording enforced by the backend content test.

## Open
- ✅ `expo-doctor` 20/20 (2026-11-28): 15 packages aligned to SDK 58.1 patch versions; `react-dom` pinned to 19.3.0 via `overrides` to match React. Rebuild the APK before the next release (native modules got patch updates). The 22 moderate advisories need the next Expo SDK.
- 🟢 Weak tomato/maize-healthy classes: see FullBackendd `PRODUCTION_AUDIT.md` "CropGuard model accuracy".
