"""Rebuild Roozehyar's original quiet UI cues using Python's standard library.

No recordings, external samples, model weights, or downloaded media are used.
Run from any directory: python tool/generate_ui_sounds.py
"""

import hashlib
import json
import math
from pathlib import Path
import struct
import wave

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "tool" / "audio_prototypes"
RATE = 44100


def note(t, start, hz, decay, strength=1.0, glide=0):
    age = t - start
    if age < 0:
        return 0.0
    attack = 1 - math.exp(-age / 0.012)
    envelope = attack * math.exp(-age / decay)
    phase = 2 * math.pi * (hz * age + glide * 0.05 * (1 - math.exp(-age / 0.05)))
    tone = math.sin(phase) + 0.12 * math.sin(2 * phase)
    return strength * envelope * tone


def write(cue, duration, voice):
    count = round(duration * RATE)
    samples = []
    for index in range(count):
        t = index / RATE
        fade = min(1, t / 0.006, (duration - t) / 0.025)
        samples.append(voice(t) * max(0, fade))
    scale = 0.40 / max(abs(value) for value in samples)
    integers = [round(value * scale * 32767) for value in samples]
    path = OUT / f"ui_{cue}.wav"
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        output.writeframes(struct.pack(f"<{len(integers)}h", *integers))
    rms = math.sqrt(sum((value / 32767) ** 2 for value in integers) / len(integers))
    return {
        "file": path.relative_to(ROOT).as_posix(),
        "duration_seconds": duration,
        "sample_rate": RATE,
        "channels": 1,
        "pcm_bits": 16,
        "peak_dbfs": round(20 * math.log10(max(abs(v) for v in integers) / 32767), 2),
        "rms_dbfs": round(20 * math.log10(rms), 2),
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        "bytes": path.stat().st_size,
    }


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    cues = [
        write("selection", 0.16, lambda t: note(t, 0, 294, 0.042)),
        write("water", 0.33, lambda t: (
            note(t, 0, 440, 0.066, 0.65, glide=210)
            + note(t, 0.115, 587, 0.065, 0.45, glide=120)
        )),
        write("success", 0.52, lambda t: (
            note(t, 0, 261.63, 0.13, 0.7)
            + note(t, 0.095, 329.63, 0.14, 0.55)
            + note(t, 0.19, 392, 0.15, 0.5)
        )),
    ]
    manifest = {
        "source": "Original mathematical synthesis, Python standard library",
        "generator": "tool/generate_ui_sounds.py",
        "playback_gain": 0.18,
        "cues": cues,
    }
    (OUT / "prototype_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    for cue in cues:
        print(f"{cue['file']}: {cue['duration_seconds']}s, {cue['bytes']} bytes, "
              f"peak {cue['peak_dbfs']} dBFS, RMS {cue['rms_dbfs']} dBFS")


if __name__ == "__main__":
    main()
