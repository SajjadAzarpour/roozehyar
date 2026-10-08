# Offline audio

The shipped music and UI cues come from the user-authorized local asset folder.
Source paths, hashes, transforms, output levels, and durations are recorded in
`assets/audio-source-manifest.json`. Its preparation script reproduces those
transformations without changing source files. `assets/data/music_tracks.json`
lists the ten music choices shown in Settings.

The collection now includes thirteen interaction cues. The original selection,
water and success files and all ten music tracks are preserved byte-for-byte.
Ten new cues use the authorized `USER INTERFACES` and `Universal Sound FX`
collections: smooth double tones, subtle appear/disappear, clean deep toggles,
soft piano notes and a softened tap. Local pitch/tempo shaping, low-pass filters,
12ms entrance fades and 60–85ms release fades keep the new sounds brief and mild.
Their peak targets are deliberately quieter than the original three cues.

| Asset | Duration | Peak target |
| --- | ---: | ---: |
| `ui_navigation.wav` | 0.18s | −21 dBFS |
| `ui_reveal.wav` | 0.26s | −22 dBFS |
| `ui_dismiss.wav` | 0.24s | −22 dBFS |
| `ui_toggle_on.wav` | 0.18s | −20 dBFS |
| `ui_toggle_off.wav` | 0.18s | −20 dBFS |
| `ui_favorite.wav` | 0.38s | −18 dBFS |
| `ui_undo.wav` | 0.25s | −21 dBFS |
| `ui_fasting_start.wav` | 0.50s | −19 dBFS |
| `ui_fasting_complete.wav` | 0.65s | −18 dBFS |
| `ui_capture.wav` | 0.20s | −21 dBFS |

Prepare only these ten files without touching the music or original cues:

```powershell
& 'C:\Python314\python.exe' tool/prepare_audio_library.py --interaction-sounds-only
```

When the ten files already exist, intentionally reproduce them with
`--interaction-sounds-only --replace-existing`. The interaction-only mode checks
all thirteen retained file hashes before and after generation and preserves their
manifest records. The full-library mode, `--replace-existing` without
`--interaction-sounds-only`, intentionally rebuilds all twenty-three audio files.
The default ffmpeg/ffprobe installation is `C:\Program Files\ffmpeg\bin`; source
and executable paths can be supplied through the script's CLI options.

Each new output is mono PCM16 WAV at 44,100Hz. Verification includes a complete
decoder pass, exact PCM frame count, actual sample peak/RMS measurements, zero
clipped samples and near-zero first/last samples. Source and output SHA-256 hashes,
full reproducible filter chains and the reproduction command are recorded in the
manifest. There is no download or desktop playback in this preparation workflow.
Source labels and objective checks determine selection; no listening review is
claimed.

`generate_ui_sounds.py` is an unused mathematical prototype generator. It writes
only to `tool/audio_prototypes/`, preserving shipped local-source sounds. Its
earlier synthesized manifest is superseded by the authoritative asset manifest.

Music is enabled by default at a quiet 12% volume. Settings can pause it, select
another track, or adjust the separate volume; explicit mutes persist after
restart. Untouched preferences from the earlier default-off build adopt this
default. Legacy mutes with a selected track or changed volume remain muted.
New saves include `musicPreferenceVersion: 1` so a later explicit mute without a
track is also preserved. Android uses one MediaPlayer with a 400ms entrance fade,
audio focus, silent/DND checks, and foreground-only pause/resume. UI cues use a
single-stream SoundPool, low gain, and repeat suppression. Neither player changes
device volume. No audio dependencies, network streams, background service, or
unconditional launch cue are added. The welcome-tip feature explicitly requests
the soft personal-choice chime once when its page becomes visible; the same
mute, foreground and repeat-suppression controls still apply.

Platform references: [MediaPlayer](https://developer.android.com/reference/android/media/MediaPlayer),
[audio focus](https://developer.android.com/media/optimize/audio-focus),
[SoundPool](https://developer.android.com/reference/android/media/SoundPool).

Automated tests verify lifecycle, preferences, cue suppression, and selection.
Physical listening, speaker/headphone balance, and interruption behavior on a
real Android device remain device checks.
