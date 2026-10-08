# Final visual review

All five market images passed manual review at full native resolution and in the five-panel contact sheet. Root reviewed images 1–4 and the original phone captures. A separate Persian copy reviewer checked all five finished graphics; image 5 was also inspected by the designer.

- Persian headings and subtitles use Vazirmatn with correct shaping. No text clipping, broken glyphs or unresolved layout issues were found.
- Headings remain outside the real app viewport. No interface wording, progress, XP, locked/unlocked states, food content or article counts were generated or changed.
- Only Android's top status bar (110 px) and bottom navigation bar (130 px) are excluded by the native HTML viewport. All original captures remain unchanged under `../raw/`.
- The food image shows the app's large food illustration and ingredient list. The preparation instructions continue below the app's viewport, as indicated in the real interface.
- The library image visibly confirms 400 articles, categories, offline reading and the daily reading mission.
- The garden image visibly confirms level 1 / 110, current XP, chapter 1 / 11 and the actual progression nodes, including locked future nodes. No tooltip or Android system bar intrudes.
- All five use the same emerald, ivory and gold treatment, botanical edging, typography and frame.
- Native text bounds and font loading checks passed. Each JPG is 1080 × 2400 and below 1,000,000 bytes at JPEG quality 92 with 4:4:4 chroma.
- Original screenshot hashes were checked before and after rendering. `manifest.json` records every original and output hash.
- `../Fastino-CafeBazaar-FA-5shots.zip` contains exactly the five JPG uploads. ZIP CRC integrity and each archived image's SHA-256 match passed; see `package-verification.json`.

No app source, phone state or original capture was modified by the artwork pipeline.
