"""Prepare the authorized local calm music and UI cue collection.

Uses the user's existing Unity asset packs, never edits the sources, and
records SHA-256 provenance plus measured loudness/codec/duration checks.
Music retains every source frame, including the complete short harp loop.
Selection uses calm/peaceful and piano collection names and objective audio
checks; it does not claim a human listening review.

Run: python tool/prepare_audio_library.py --interaction-sounds-only
Use --replace-existing to intentionally rebuild selected app-owned outputs.
The interaction-only mode preserves the ten music tracks and three legacy cues.
"""

import argparse
from array import array
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import wave


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = Path(r"D:\Unity Projects\Test Files\Test Files\Assets")
DEFAULT_FFMPEG = Path(r"C:\Program Files\ffmpeg\bin\ffmpeg.exe")
DEFAULT_FFPROBE = Path(r"C:\Program Files\ffmpeg\bin\ffprobe.exe")
BONUS = "Gamemaster Audio - Pro Sound Collection/Ω_Bonus_Music_16bit44kOnly"
PIANO = "Everything Bundle/Ultimate Music Bundle/Ultimate Piano Music"
MUSIC = [
    ("درخت زندگی", f"{BONUS}/music_calm_tree_of_life.wav"),
    ("نغمه دریاچه آرام", f"{BONUS}/music_calm_green_lake_serenade.wav"),
    ("چنگ آرام", f"{BONUS}/music_harp_peaceful_loop.wav"),
    ("نسیم شرقی", f"{PIANO}/Winds Of Japan (Loopable).wav"),
    ("آرامش درون", f"{PIANO}/Spirit Within (Loopable).wav"),
    ("امید آرام", f"{PIANO}/Hoping (Loopable).wav"),
    ("صبح نو", f"{PIANO}/First Of The Year (Loopable).wav"),
    ("لحظه آسودگی", f"{PIANO}/Finally (Loopable).wav"),
    ("شب‌های آرام", f"{PIANO}/Nights Of Paris (Loopable).wav"),
    ("آغاز دوباره", f"{PIANO}/New Begginings (Loopable).wav"),
]
SFX = [
    ("selection", "USER INTERFACES/Clicks & Taps/UI Click Tap Subtle (mono).wav"),
    ("water", "Gamemaster Audio - Pro Sound Collection/Water/water_drop_drip_single_06.wav"),
    ("success", "Universal Sound FX/PUZZLES/PUZZLE_Success_Piano_Two_Note_Fast_Soft_Dry_stereo.wav"),
]
INTERACTION_SFX = [
    # cue, relative source, duration, pitch factor, tempo factor, lowpass Hz,
    # target peak dBFS, reverse. All transformations remain local.
    ("navigation", "USER INTERFACES/Beeps/UI Beep Double Quick Smooth (stereo).wav",
     0.18, 0.90, 1.0, 2300, -21, False),
    ("reveal", "USER INTERFACES/Appear Disappear/UI Animate Zap Subtle Appear (stereo).wav",
     0.26, 0.90, 1.0, 2400, -22, False),
    ("dismiss", "USER INTERFACES/Appear Disappear/UI Animate Zap Subtle Disappear (stereo).wav",
     0.24, 0.96, 1.0, 2200, -22, False),
    ("toggle_on", "USER INTERFACES/Toggles/UI Toggle Clean Deep Enable (stereo).wav",
     0.18, 0.95, 1.185, 2500, -20, False),
    ("toggle_off", "USER INTERFACES/Toggles/UI Toggle Clean Deep Disable (stereo).wav",
     0.18, 0.95, 1.168, 2400, -20, False),
    ("favorite", "Universal Sound FX/PUZZLES/PUZZLE_Success_Piano_Three_Note_Fast_Soft_Dry_stereo.wav",
     0.38, 0.95, 1.0, 3400, -18, False),
    ("undo", "USER INTERFACES/Beeps/UI Beep Double Quick Smooth (stereo).wav",
     0.25, 0.80, 0.80, 2000, -21, True),
    ("fasting_start", "Universal Sound FX/PUZZLES/PUZZLE_Success_Piano_Two_Note_Fast_Soft_Dry_stereo.wav",
     0.50, 0.98, 1.0, 3200, -19, False),
    ("fasting_complete", "Universal Sound FX/PUZZLES/PUZZLE_Success_Piano_Three_Note_Fast_Bright_Soft_Dry_stereo.wav",
     0.65, 0.85, 0.70, 3100, -18, False),
    ("capture", "USER INTERFACES/Clicks & Taps/UI Click Tap Hybrid Smooth (mono).wav",
     0.20, 0.75, 1.0, 2000, -21, False),
]


def run(args):
    result = subprocess.run(
        [str(arg) for arg in args], capture_output=True, text=True,
        encoding="utf-8", errors="replace", check=True,
    )
    return result.stdout, result.stderr


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def probe(path, ffprobe):
    output, _ = run([
        ffprobe, "-v", "error", "-select_streams", "a:0",
        "-show_entries", "stream=codec_name,sample_rate,channels,bits_per_sample:format=duration,size",
        "-of", "json", path,
    ])
    data = json.loads(output)
    stream = data["streams"][0]
    return {
        "codec": stream["codec_name"],
        "sampleRate": int(stream["sample_rate"]),
        "channels": stream["channels"],
        "bitsPerSample": stream.get("bits_per_sample"),
        "durationSeconds": float(data["format"]["duration"]),
        "bytes": int(data["format"]["size"]),
    }


def loudness(path, ffmpeg):
    _, diagnostic = run([
        ffmpeg, "-hide_banner", "-nostdin", "-i", path, "-vn", "-af",
        "loudnorm=I=-24:TP=-3:LRA=11:print_format=json", "-f", "null", "-",
    ])
    blocks = re.findall(r'\{\s*"input_i"[\s\S]*?\}', diagnostic)
    if not blocks:
        raise RuntimeError(f"No loudness measurement for {path}")
    values = json.loads(blocks[-1])
    if values["input_i"] in ("-inf", "inf"):
        raise RuntimeError(f"Silent or invalid music source: {path}")
    return values


def validate(path, ffmpeg, ffprobe, expected_codec, channels, source_duration):
    metadata = probe(path, ffprobe)
    if (metadata["codec"] != expected_codec or metadata["sampleRate"] != 44100
            or metadata["channels"] != channels):
        raise RuntimeError(f"Unexpected output format: {metadata}")
    if abs(metadata["durationSeconds"] - source_duration) > 0.05:
        raise RuntimeError(f"Source duration was altered: {path}")
    run([ffmpeg, "-v", "error", "-nostdin", "-i", path, "-f", "null", "-"])
    return metadata


def output_record(source, original_hash, output, metadata, transforms):
    if sha256(source) != original_hash:
        raise RuntimeError(f"Source checksum changed: {source}")
    return {
        "source": str(source), "sourceSha256": original_hash,
        "sourceUnchanged": True,
        "asset": output.relative_to(ROOT).as_posix(),
        "sha256": sha256(output), "metadata": metadata,
        "transforms": transforms,
    }


def prepare_music(index, selection, config, work):
    title, relative = selection
    track_id = f"calm_{index:02d}"
    source = (config.source_root / relative).resolve(strict=True)
    original_hash = sha256(source)
    original = probe(source, config.ffprobe)
    measured = loudness(source, config.ffmpeg)
    normalization = (
        "loudnorm=I=-24:TP=-3:LRA=11:linear=true:"
        f"measured_I={measured['input_i']}:measured_TP={measured['input_tp']}:"
        f"measured_LRA={measured['input_lra']}:measured_thresh={measured['input_thresh']}:"
        f"offset={measured['target_offset']}"
    )
    duration = original["durationSeconds"]
    filters = f"{normalization},afade=t=in:st=0:d=0.02,afade=t=out:st={max(0, duration - 0.02):.8f}:d=0.02"
    temporary = work / f"{track_id}.ogg"
    output = ROOT / "assets" / "audio" / "music" / f"{track_id}.ogg"
    run([
        config.ffmpeg, "-y", "-hide_banner", "-nostdin", "-i", source,
        "-map", "0:a:0", "-vn", "-map_metadata", "-1", "-af", filters,
        "-ar", "44100", "-ac", "2", "-c:a", "libvorbis", "-q:a", "4", temporary,
    ])
    metadata = validate(temporary, config.ffmpeg, config.ffprobe, "vorbis", 2, duration)
    final_loudness = loudness(temporary, config.ffmpeg)
    integrated = float(final_loudness["input_i"])
    peak = float(final_loudness["input_tp"])
    if abs(integrated + 24) > 1.1 or peak > -2.5:
        raise RuntimeError(f"Music mastering outside target for {track_id}: {integrated} LUFS, {peak} dBTP")
    metadata.update({
        "integratedLufs": integrated, "truePeakDbtp": peak,
        "loudnessRangeLu": float(final_loudness["input_lra"]),
        "completeSourceDuration": True,
    })
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(temporary, output)
    record = output_record(source, original_hash, output, metadata, {
        "normalization": "Two-pass EBU R128 loudnorm, -24 LUFS / -3 dBTP / LRA 11",
        "sourceIntegratedLufs": float(measured["input_i"]),
        "sourceLoudnessRangeLu": float(measured["input_lra"]),
        "filters": filters, "encoding": "Ogg Vorbis quality 4, stereo, 44100 Hz",
        "edgeFadeSeconds": 0.02, "trimmed": False,
    })
    print(f"{track_id}: {duration:.2f}s, {integrated:.2f} LUFS, {peak:.2f} dBTP, {metadata['bytes']} bytes", flush=True)
    return {
        "id": track_id, "titleFa": title,
        "asset": output.relative_to(ROOT).as_posix(),
        "durationSeconds": round(metadata["durationSeconds"], 6), "source": str(source),
    }, record


def prepare_sfx(selection, config, work):
    cue, relative = selection
    source = (config.source_root / relative).resolve(strict=True)
    original_hash = sha256(source)
    original = probe(source, config.ffprobe)
    duration = original["durationSeconds"]
    fade_in = min(0.002, duration / 6)
    fade_out = min(0.012, duration / 6)
    shaping = (
        "aformat=channel_layouts=mono,aresample=44100,lowpass=f=7000,"
        f"afade=t=in:st=0:d={fade_in:.8f},afade=t=out:st={duration - fade_out:.8f}:d={fade_out:.8f}"
    )
    _, diagnostic = run([
        config.ffmpeg, "-hide_banner", "-nostdin", "-i", source,
        "-af", f"{shaping},volumedetect", "-f", "null", "-",
    ])
    match = re.search(r"max_volume: (-?[\d.]+) dB", diagnostic)
    if not match:
        raise RuntimeError(f"No valid peak level for {source}")
    gain = -12 - float(match.group(1))
    filters = f"{shaping},volume={gain:.4f}dB"
    temporary = work / f"ui_{cue}.wav"
    output = ROOT / "assets" / "audio" / f"ui_{cue}.wav"
    run([
        config.ffmpeg, "-y", "-hide_banner", "-nostdin", "-i", source,
        "-map", "0:a:0", "-vn", "-map_metadata", "-1", "-af", filters,
        "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", temporary,
    ])
    metadata = validate(temporary, config.ffmpeg, config.ffprobe, "pcm_s16le", 1, duration)
    _, diagnostic = run([
        config.ffmpeg, "-hide_banner", "-nostdin", "-i", temporary,
        "-af", "volumedetect", "-f", "null", "-",
    ])
    peak = float(re.search(r"max_volume: (-?[\d.]+) dB", diagnostic).group(1))
    if abs(peak + 12) > 0.25 or duration > 1:
        raise RuntimeError(f"SFX is not short/subdued: {cue}, {duration}s, {peak} dBFS")
    metadata["peakDbfs"] = peak
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(temporary, output)
    record = output_record(source, original_hash, output, metadata, {
        "filters": filters, "encoding": "PCM16 WAV, mono, 44100 Hz",
        "targetPeakDbfs": -12, "trimmed": False,
    })
    print(f"ui_{cue}: {duration:.3f}s, {peak:.1f} dBFS, {metadata['bytes']} bytes", flush=True)
    return record


def verify_pcm(path, duration, target_peak):
    """Measure real PCM samples, including clipping and silent edge checks."""
    with wave.open(str(path), "rb") as stream:
        if (stream.getnchannels(), stream.getsampwidth(), stream.getframerate()) != (1, 2, 44100):
            raise RuntimeError(f"Unexpected PCM format for {path}")
        if stream.getnframes() != round(duration * 44100):
            raise RuntimeError(f"Unexpected PCM duration for {path}")
        samples = array("h", stream.readframes(stream.getnframes()))
    peak = max(abs(value) for value in samples)
    clipped = sum(value <= -32768 or value >= 32767 for value in samples)
    if not peak or clipped or abs(samples[0]) > 2 or abs(samples[-1]) > 2:
        raise RuntimeError(f"Invalid, clipped, or abrupt PCM edges for {path}")
    peak_dbfs = 20 * math.log10(peak / 32768)
    rms = math.sqrt(sum(value * value for value in samples) / len(samples))
    rms_dbfs = 20 * math.log10(rms / 32768)
    if abs(peak_dbfs - target_peak) > 0.25 or rms_dbfs < -80:
        raise RuntimeError(f"Interaction cue level outside target: {path}")
    return {"peakDbfs": round(peak_dbfs, 3), "rmsDbfs": round(rms_dbfs, 3),
            "clippedSamples": clipped, "firstSample": samples[0], "lastSample": samples[-1]}


def prepare_interaction_sfx(selection, config, work):
    cue, relative, duration, pitch, tempo, cutoff, target_peak, reverse = selection
    source = (config.source_root / relative).resolve(strict=True)
    original_hash = sha256(source)
    original = probe(source, config.ffprobe)
    fade_in = 0.012
    fade_out = min(0.085, duration / 3)
    filters = ["aformat=channel_layouts=mono", "aresample=44100"]
    if reverse:
        filters.append("areverse")
    filters += [f"asetrate={round(44100 * pitch)}", "aresample=44100", f"atempo={tempo}",
                "highpass=f=70", f"lowpass=f={cutoff}"]
    if cue == "capture":
        # A quiet softened after-tap gives the tiny local source a gentle tail.
        filters.append("aecho=0.8:0.5:45|85:0.16|0.08")
    filters += [f"apad=whole_dur={duration}", f"atrim=duration={duration}", "asetpts=PTS-STARTPTS",
                f"afade=t=in:st=0:d={fade_in}", f"afade=t=out:st={duration - fade_out:.8f}:d={fade_out:.8f}"]
    shaping = ",".join(filters)
    _, diagnostic = run([
        config.ffmpeg, "-hide_banner", "-nostdin", "-i", source,
        "-af", f"{shaping},volumedetect", "-f", "null", "-",
    ])
    match = re.search(r"max_volume: (-?[\d.]+) dB", diagnostic)
    if not match:
        raise RuntimeError(f"Silent or invalid interaction source: {source}")
    gain = target_peak - float(match.group(1))
    final_filters = f"{shaping},volume={gain:.4f}dB"
    temporary = work / f"ui_{cue}.wav"
    output = ROOT / "assets/audio" / temporary.name
    run([
        config.ffmpeg, "-y", "-hide_banner", "-nostdin", "-i", source,
        "-map", "0:a:0", "-vn", "-map_metadata", "-1", "-af", final_filters,
        "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", temporary,
    ])
    metadata = validate(temporary, config.ffmpeg, config.ffprobe, "pcm_s16le", 1, duration)
    metadata.update(verify_pcm(temporary, duration, target_peak))
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(temporary, output)
    record = output_record(source, original_hash, output, metadata, {
        "filters": final_filters, "encoding": "PCM16 WAV, mono, 44100 Hz",
        "sourceDurationSeconds": original["durationSeconds"],
        "targetDurationSeconds": duration, "targetPeakDbfs": target_peak,
        "pitchFactor": pitch, "tempoFactor": tempo, "reversed": reverse,
        "lowpassHz": cutoff, "fadeInSeconds": fade_in, "fadeOutSeconds": fade_out,
        "trimmedOrPadded": True,
    })
    print(f"ui_{cue}: {duration:.3f}s, {metadata['peakDbfs']:.2f} dBFS, "
          f"0 clipped samples, {metadata['bytes']} bytes", flush=True)
    return record


def prepare_interactions_only(config):
    manifest_path = ROOT / "assets/audio-source-manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    legacy_assets = {f"assets/audio/ui_{cue}.wav" for cue, _ in SFX}
    legacy = [record for record in manifest["uiSounds"] if record["asset"] in legacy_assets]
    if len(manifest["music"]) != 10 or len(legacy) != 3:
        raise RuntimeError("Interaction-only preparation requires the complete existing library")
    retained = manifest["music"] + legacy
    for record in retained:
        if sha256(ROOT / record["asset"]) != record["sha256"]:
            raise RuntimeError(f"Existing audio checksum differs: {record['asset']}")
    with tempfile.TemporaryDirectory(prefix="fastino_interactions_") as temporary:
        records = [prepare_interaction_sfx(selection, config, Path(temporary)) for selection in INTERACTION_SFX]
    if len({record["sha256"] for record in records}) != 10:
        raise RuntimeError("Interaction cues must contain ten distinct outputs")
    # Preserve the existing music and cue records and their original preparation date.
    manifest["uiSounds"] = legacy + records
    manifest["interactionSoundsPreparedAtUtc"] = datetime.now(timezone.utc).isoformat()
    manifest["interactionSoundsReproduceCommand"] = "python tool/prepare_audio_library.py --interaction-sounds-only --replace-existing"
    manifest["interactionSelectionBasis"] = "Named subtle/smooth/clean-deep UI and soft piano sources; softened spectral content, gentle fades, exact short durations and -18 to -22 dBFS peak targets. No human listening review claimed."
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for record in retained:
        if sha256(ROOT / record["asset"]) != record["sha256"]:
            raise RuntimeError(f"Retained audio was changed: {record['asset']}")
    print("Verified 10 additional quiet cues; preserved 10 music tracks and 3 original cues", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--ffmpeg", type=Path, default=DEFAULT_FFMPEG)
    parser.add_argument("--ffprobe", type=Path, default=DEFAULT_FFPROBE)
    parser.add_argument("--replace-existing", action="store_true")
    parser.add_argument("--interaction-sounds-only", action="store_true",
                        help="Prepare ten interaction cues and preserve existing music/legacy sounds")
    config = parser.parse_args()
    for executable in (config.ffmpeg, config.ffprobe):
        if not executable.is_file():
            parser.error(f"Missing executable: {executable}")
    outputs = [ROOT / "assets/audio" / f"ui_{selection[0]}.wav" for selection in INTERACTION_SFX]
    if not config.interaction_sounds_only:
        outputs += [ROOT / "assets/audio/music" / f"calm_{i:02d}.ogg" for i in range(1, 11)]
        outputs += [ROOT / "assets/audio" / f"ui_{cue}.wav" for cue, _ in SFX]
    if not config.replace_existing and any(path.exists() for path in outputs):
        parser.error("Prepared outputs exist; use --replace-existing to rebuild this collection")
    if config.interaction_sounds_only:
        prepare_interactions_only(config)
        return
    with tempfile.TemporaryDirectory(prefix="roozehyar_audio_") as temporary:
        work = Path(temporary)
        with ThreadPoolExecutor(max_workers=3) as pool:
            jobs = [pool.submit(prepare_music, i, selection, config, work) for i, selection in enumerate(MUSIC, 1)]
            music = [job.result() for job in jobs]
        cues = [prepare_sfx(selection, config, work) for selection in SFX]
        cues += [prepare_interaction_sfx(selection, config, work) for selection in INTERACTION_SFX]
    tracks = [catalog for catalog, _ in music]
    if len(tracks) != 10 or len({track["id"] for track in tracks}) != 10:
        raise RuntimeError("The catalog must contain exactly ten unique tracks")
    catalog = ROOT / "assets/data/music_tracks.json"
    catalog.parent.mkdir(parents=True, exist_ok=True)
    catalog.write_text(json.dumps(tracks, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    manifest = {
        "schemaVersion": 1, "preparedAtUtc": datetime.now(timezone.utc).isoformat(),
        "preparedBy": "tool/prepare_audio_library.py", "sourceRoot": str(config.source_root.resolve()),
        "selectionBasis": "Named calm/peaceful and piano collections; objective full-decoding, loudness, peak and duration checks. No human listening review claimed.",
        "music": [record for _, record in music], "uiSounds": cues,
        "interactionSoundsReproduceCommand": "python tool/prepare_audio_library.py --interaction-sounds-only --replace-existing",
        "interactionSelectionBasis": "Named subtle/smooth/clean-deep UI and soft piano sources; softened spectral content, gentle fades, exact short durations and -18 to -22 dBFS peak targets. No human listening review claimed.",
    }
    (ROOT / "assets/audio-source-manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8",
    )
    print(f"Verified exactly 10 music tracks and 13 cues; {sum(record['metadata']['bytes'] for record in manifest['music'] + cues)} total audio bytes", flush=True)


if __name__ == "__main__":
    main()
