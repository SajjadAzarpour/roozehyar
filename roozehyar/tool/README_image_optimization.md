# Bundled image compression

Fastino bundles 394 WebP images in `assets/img/`. The canonical 383 PNG and 11 JPG originals are preserved byte-for-byte in `../../artwork_sources/app_images/`, outside Flutter's asset directories. Their `SHA256SUMS` file protects the source archive. Original filenames and stems are retained so Git can recognize the moves and future artwork can be encoded from its original source.

The approved profile uses WebP quality 80 for 347 images, quality 85 for the garden and avatar atlases, and lossless WebP for 45 images. Every output retains its original dimensions and exact alpha channel. The two atlases keep their crop geometry, including the garden atlas's row seam at 468 pixels. The lossless group retains all visible RGB values exactly. The lossy group preserves composition and appearance with some softening of fine texture.

The bundled image total is 26,989,096 bytes, reduced from 81,747,623 bytes. The offline model, music, other audio and app data are separate from this operation.

From the Flutter project directory:

```powershell
node tool/optimize_images.cjs --verify
node tool/optimize_images.cjs --write
```

Verification checks both checksum lists, the complete source/output inventory, decoded dimensions, alpha and lossless visible RGB. `--write` rebuilds only from the canonical PNG/JPG originals using `image_optimization_manifest.json`; it never re-encodes a bundled WebP. Identical outputs are left untouched. Output checksums are updated when an intentional rebuild changes encoded bytes.

The script uses the existing bundled Sharp installation by default. On another development machine, `FASTINO_SHARP_MODULE` may point to an existing Sharp module, or a locally resolvable `sharp` package may be used. The approved outputs used Sharp 0.35.5 and libwebp 1.6.0. A different encoder version can change encoded bytes while retaining the verified image properties.

When deliberately editing or adding canonical artwork, update its source checksum and the manifest inventory together, then rebuild and review the affected images. Lossy quality choices should be reviewed again for substantially different artwork. Do not resize either atlas without separately updating and verifying its consumers.
