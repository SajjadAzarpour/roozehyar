"""Read-only structural/content checks for the newly built compact Release APK.

The candidate path is deliberately required: this script never guesses which
build output is new. Signing verification remains a separate apksigner check.
"""

from __future__ import annotations

import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path, PurePosixPath
import sys
import zipfile


FLUTTER_PREFIX = "assets/flutter_assets/"
IMAGE_PREFIX = FLUTTER_PREFIX + "assets/img/"
SUPPORTED_ABIS = ("armeabi-v7a", "arm64-v8a", "x86_64")
PRESERVED_PREFIXES = tuple(
    FLUTTER_PREFIX + prefix
    for prefix in ("assets/audio/", "assets/data/", "assets/fonts/", "assets/ml/")
)
GENERATED_FONT_PREFIXES = (
    FLUTTER_PREFIX + "fonts/",
    FLUTTER_PREFIX + "packages/cupertino_icons/assets/",
)


def sha256_bytes(content: bytes) -> str:
    return hashlib.sha256(content).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apk", type=Path, required=True, help="New signed Release APK")
    parser.add_argument(
        "--baseline", type=Path,
        default=Path(r"F:\Keto_Fasting\Fastino-1.0.0-release.apk"),
    )
    parser.add_argument(
        "--project", type=Path, default=Path(r"F:\Keto_Fasting\roozehyar"),
    )
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    report = {
        "verified_at_utc": datetime.now(timezone.utc).isoformat(),
        "candidate": str(args.apk.resolve()),
        "baseline": str(args.baseline.resolve()),
        "checks": [],
        "image_assets": [],
        "preserved_assets": [],
        "native_libraries": [],
    }

    def check(name: str, passed: bool, **details: object) -> None:
        report["checks"].append({"name": name, "passed": bool(passed), **details})

    try:
        if not args.apk.is_file() or not args.baseline.is_file():
            raise FileNotFoundError("Both the explicit candidate and baseline APK must exist")
        candidate_size = args.apk.stat().st_size
        baseline_size = args.baseline.stat().st_size
        candidate_sha = sha256_file(args.apk)
        baseline_sha = sha256_file(args.baseline)
        report["sizes"] = {
            "candidate_bytes": candidate_size,
            "baseline_bytes": baseline_size,
            "saved_bytes": baseline_size - candidate_size,
            "reduction_percent": round((baseline_size - candidate_size) / baseline_size * 100, 3),
        }
        report["apk_sha256"] = {"candidate": candidate_sha, "baseline": baseline_sha}
        check("strictly_below_100_decimal_MB", candidate_size < 100_000_000)
        check("candidate_differs_from_original", candidate_sha != baseline_sha)

        image_root = args.project / "assets" / "img"
        source_images = sorted(path for path in image_root.rglob("*") if path.is_file())
        expected_images = {
            IMAGE_PREFIX + path.relative_to(image_root).as_posix(): path
            for path in source_images
        }
        check(
            "exactly_394_current_webp_images", len(source_images) == 394
            and all(path.suffix.lower() == ".webp" for path in source_images),
            count=len(source_images), source_bytes=sum(path.stat().st_size for path in source_images),
        )
        newest_source_mtime = max((path.stat().st_mtime for path in source_images), default=0)
        check(
            "candidate_built_after_current_images",
            args.apk.stat().st_mtime >= newest_source_mtime,
            candidate_mtime=args.apk.stat().st_mtime, newest_image_mtime=newest_source_mtime,
        )

        with zipfile.ZipFile(args.baseline) as baseline, zipfile.ZipFile(args.apk) as candidate:
            baseline_names = set(baseline.namelist())
            candidate_names = set(candidate.namelist())
            duplicate_names = [name for name, count in Counter(candidate.namelist()).items() if count > 1]
            check("no_duplicate_zip_entries", not duplicate_names, duplicates=duplicate_names)
            bad_crc = candidate.testzip()
            check("all_zip_crc_checks_pass", bad_crc is None, first_invalid_entry=bad_crc)

            actual_images = {name for name in candidate_names if name.startswith(IMAGE_PREFIX) and not name.endswith("/")}
            missing_images = sorted(set(expected_images) - actual_images)
            extra_images = sorted(actual_images - set(expected_images))
            check("apk_image_keys_match_current_sources", not missing_images and not extra_images,
                  missing=missing_images, extra=extra_images, count=len(actual_images))
            original_images_bundled = sorted(
                name for name in candidate_names
                if name.startswith(FLUTTER_PREFIX)
                and PurePosixPath(name).suffix.lower() in {".png", ".jpg", ".jpeg"}
            )
            check("no_original_png_or_jpeg_flutter_assets_bundled", not original_images_bundled,
                  originals=original_images_bundled)
            baseline_image_keys = {
                str(PurePosixPath(name).with_suffix(".webp"))
                for name in baseline_names if name.startswith(IMAGE_PREFIX) and not name.endswith("/")
            }
            check("all_394_original_image_identities_retained", baseline_image_keys == set(expected_images),
                  baseline_count=len(baseline_image_keys), source_count=len(expected_images),
                  missing_identities=sorted(baseline_image_keys - set(expected_images)),
                  new_identities=sorted(set(expected_images) - baseline_image_keys))

            image_hash_failures = []
            for name in sorted(actual_images & set(expected_images)):
                content = candidate.read(name)
                local_hash = sha256_file(expected_images[name])
                apk_hash = sha256_bytes(content)
                valid_webp = content.startswith(b"RIFF") and content[8:12] == b"WEBP"
                item = {"asset": name, "source_sha256": local_hash, "apk_sha256": apk_hash,
                        "bytes": len(content), "webp_signature_valid": valid_webp,
                        "exact_source_match": apk_hash == local_hash}
                report["image_assets"].append(item)
                if not valid_webp or apk_hash != local_hash:
                    image_hash_failures.append(name)
            check("all_image_bytes_match_current_webp_sources", not image_hash_failures,
                  failures=image_hash_failures)

            def preserved(name: str) -> bool:
                return (name.startswith(PRESERVED_PREFIXES)
                        or (name.startswith(GENERATED_FONT_PREFIXES)
                            and PurePosixPath(name).suffix.lower() in {".ttf", ".otf"})) and not name.endswith("/")

            old_preserved = {name for name in baseline_names if preserved(name)}
            new_preserved = {name for name in candidate_names if preserved(name)}
            check("offline_data_audio_fonts_and_model_keys_unchanged", old_preserved == new_preserved,
                  baseline_count=len(old_preserved), candidate_count=len(new_preserved),
                  removed=sorted(old_preserved - new_preserved), added=sorted(new_preserved - old_preserved))
            preserved_hash_failures = []
            for name in sorted(old_preserved & new_preserved):
                old_content = baseline.read(name)
                new_content = candidate.read(name)
                old_hash = sha256_bytes(old_content)
                new_hash = sha256_bytes(new_content)
                matches = old_hash == new_hash
                report["preserved_assets"].append({"asset": name, "baseline_sha256": old_hash,
                                                    "candidate_sha256": new_hash, "unchanged": matches,
                                                    "bytes": len(new_content)})
                if not matches:
                    preserved_hash_failures.append(name)
            check("offline_data_audio_fonts_and_model_bytes_unchanged", not preserved_hash_failures,
                  changed=preserved_hash_failures)

            article_files = [FLUTTER_PREFIX + "assets/data/library_articles_" + topic + ".json"
                             for topic in ("nutrition", "wellbeing")]
            library = {}
            for label, archive in (("baseline", baseline), ("candidate", candidate)):
                articles = [article for name in article_files for article in json.loads(archive.read(name))]
                library[label] = {"count": len(articles), "unique_ids": len({a["id"] for a in articles}),
                                  "file_sha256": {name: sha256_bytes(archive.read(name)) for name in article_files}}
            check("all_400_library_articles_retained_with_hash_proof",
                  library["candidate"]["count"] == library["candidate"]["unique_ids"] == 400
                  and library["baseline"] == library["candidate"], **library)
            report["library"] = library

            music_manifest = FLUTTER_PREFIX + "assets/data/music_tracks.json"
            old_tracks = json.loads(baseline.read(music_manifest))
            new_tracks = json.loads(candidate.read(music_manifest))
            music_paths = {FLUTTER_PREFIX + track["asset"] for track in new_tracks}
            bundled_music = {name for name in candidate_names
                             if name.startswith(FLUTTER_PREFIX + "assets/audio/music/") and not name.endswith("/")}
            check("all_10_offline_music_tracks_retained", len(new_tracks) == 10
                  and len(music_paths) == 10 and old_tracks == new_tracks
                  and music_paths == bundled_music and music_paths <= new_preserved,
                  baseline_count=len(old_tracks), candidate_count=len(new_tracks),
                  catalog_assets=sorted(music_paths), bundled_assets=sorted(bundled_music),
                  manifest_sha256=sha256_bytes(candidate.read(music_manifest)))

            old_native = {name for name in baseline_names if name.startswith("lib/") and name.endswith(".so")
                          and not name.startswith("lib/x86/")}
            new_native = {name for name in candidate_names if name.startswith("lib/") and name.endswith(".so")}
            check("native_library_set_preserves_all_supported_abis", old_native == new_native,
                  removed=sorted(old_native - new_native), added=sorted(new_native - old_native))
            check("unused_intel32_native_directory_removed",
                  not any(name.startswith("lib/x86/") for name in candidate_names))
            required_native = {f"lib/{abi}/{library}.so" for abi in SUPPORTED_ABIS
                               for library in ("libapp", "libflutter", "libtensorflowlite_jni")}
            check("all_supported_abis_have_app_engine_and_tflite", required_native <= new_native,
                  required_abis=list(SUPPORTED_ABIS), missing=sorted(required_native - new_native))
            native_hash_failures = []
            native_compression_failures = []
            for name in sorted(new_native):
                info = candidate.getinfo(name)
                new_hash = sha256_bytes(candidate.read(name))
                old_hash = sha256_bytes(baseline.read(name)) if name in baseline_names else None
                engine_or_tflite = PurePosixPath(name).name in {"libflutter.so", "libtensorflowlite_jni.so"}
                is_deflated = info.compress_type == zipfile.ZIP_DEFLATED
                report["native_libraries"].append({"entry": name, "bytes": info.file_size,
                    "compressed_bytes": info.compress_size, "compression_method": info.compress_type,
                    "deflated": is_deflated, "baseline_sha256": old_hash, "candidate_sha256": new_hash,
                    "requires_unchanged_bytes": engine_or_tflite, "unchanged": old_hash == new_hash})
                if not is_deflated:
                    native_compression_failures.append(name)
                if engine_or_tflite and old_hash != new_hash:
                    native_hash_failures.append(name)
            check("all_native_libraries_use_zip_deflate", not native_compression_failures,
                  failures=native_compression_failures)
            check("flutter_engine_and_tflite_native_bytes_unchanged", not native_hash_failures,
                  failures=native_hash_failures)
            report["native_sizes"] = {"raw_bytes": sum(i["bytes"] for i in report["native_libraries"]),
                                      "compressed_bytes": sum(i["compressed_bytes"] for i in report["native_libraries"])}

    except Exception as error:
        check("validator_completed_without_exception", False,
              error_type=type(error).__name__, message=str(error))

    report["passed"] = bool(report["checks"]) and all(item["passed"] for item in report["checks"])
    report["failed_checks"] = [item["name"] for item in report["checks"] if not item["passed"]]
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({"passed": report["passed"], "failed_checks": report["failed_checks"],
                      "sizes": report.get("sizes"), "report": str(args.report.resolve())}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
