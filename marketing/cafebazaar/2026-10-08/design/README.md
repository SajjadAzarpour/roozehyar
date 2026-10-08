# تصاویر فارسی کافه‌بازار — فستینو

Five 1080 × 2400 portrait marketing images, with real Persian app screenshots embedded in an editable native HTML layout. A shared botanical Persian-garden background was generated with the built-in image_gen tool. It contains no artificial app interface, lettering or device mockup.

## Deliverables

- `../final/01-home.jpg`: daily overview.
- `../final/02-fasting.jpg`: fasting timer and plan.
- `../final/03-food.jpg`: large food photo and ingredients.
- `../final/04-library.jpg`: personal reading library with 400 articles.
- `../final/05-garden.jpg`: the real garden progression view, supporting 110 levels.
- PNG files are lossless master artwork. JPG files are the upload versions, each below 1,000,000 bytes.
- `../final/contact-sheet.jpg` is a review preview, not one of the five market uploads.

## Editing

Edit `screenshots.html` to change Persian headings, subtitles, colors, spacing or framing. The font is the app's Vazirmatn, included locally for reliable Persian shaping. Screen content is an `<img>` using the unchanged original capture in `../raw/`; it is not reconstructed or rewritten. The only clipping removes the top 110 px Android status bar and bottom 130 px Android navigation bar. Screenshot corners are rounded within the exterior decorative frame.

Run `node render.cjs` from this folder to export all five. For a partial preview: `node render.cjs 01-home 02-fasting`. The renderer uses an isolated headless Chrome process, Playwright and Sharp from the existing bundled dependency directory. It does not open or control the user's visible browser.

After all five are rendered, run `node package.cjs`. It checks dimensions, sizes and hashes against `manifest.json`, builds `../Fastino-CafeBazaar-FA-5shots.zip` with exactly the five JPGs, and checks ZIP CRC integrity plus each archived image's SHA-256. `package-verification.json` records the result. PNG masters, previews, raw captures and design sources are excluded from this market upload ZIP.

`manifest.json` records original capture hashes, output dimensions, JPG sizes, JPEG quality and output hashes. `imagegen-prompt.txt` preserves the exact creative prompt. The generated background's original remains under `C:/Users/PC/.codex/generated_images/01a11c61-ce06-7a93-913f-3f2b2e97ba3d/exec-9304d41c-f305-4e6b-8b22-3948e0f613fb.png`; the project copy is `garden-backdrop.png`.
