# Local audio for Fastino

The public project includes the playback code and catalog. The ten recordings and thirteen interaction sounds are distributed separately from the source. A fresh checkout has no music or UI sound files.

For a private build, put audio you have permission to use in the paths below. Paths are relative to this directory, `roozehyar/assets/audio/`. The original asset preparation pipeline uses a sample rate of 44.1 kHz.

| File | Format |
| --- | --- |
| `music/calm_01.ogg` | Ogg Vorbis, stereo |
| `music/calm_02.ogg` | Ogg Vorbis, stereo |
| `music/calm_03.ogg` | Ogg Vorbis, stereo |
| `music/calm_04.ogg` | Ogg Vorbis, stereo |
| `music/calm_05.ogg` | Ogg Vorbis, stereo |
| `music/calm_06.ogg` | Ogg Vorbis, stereo |
| `music/calm_07.ogg` | Ogg Vorbis, stereo |
| `music/calm_08.ogg` | Ogg Vorbis, stereo |
| `music/calm_09.ogg` | Ogg Vorbis, stereo |
| `music/calm_10.ogg` | Ogg Vorbis, stereo |
| `ui_capture.wav` | PCM16 WAV, mono |
| `ui_dismiss.wav` | PCM16 WAV, mono |
| `ui_fasting_complete.wav` | PCM16 WAV, mono |
| `ui_fasting_start.wav` | PCM16 WAV, mono |
| `ui_favorite.wav` | PCM16 WAV, mono |
| `ui_navigation.wav` | PCM16 WAV, mono |
| `ui_reveal.wav` | PCM16 WAV, mono |
| `ui_selection.wav` | PCM16 WAV, mono |
| `ui_success.wav` | PCM16 WAV, mono |
| `ui_toggle_off.wav` | PCM16 WAV, mono |
| `ui_toggle_on.wav` | PCM16 WAV, mono |
| `ui_undo.wav` | PCM16 WAV, mono |
| `ui_water.wav` | PCM16 WAV, mono |

The [music catalog](../data/music_tracks.json) supplies IDs, labels and durations. For replacement tracks, keep the IDs and file names stable and update the descriptive metadata to match the new files. The source paths in the catalog record the original authoring environment. They are not required on the device.

The [music controller](../../lib/core/app_music.dart) and [interaction sounds](../../lib/core/app_sounds.dart) use Flutter asset paths. Both directories are registered in [pubspec.yaml](../../pubspec.yaml). Rebuild the app after installing local files. Git ignores the audio files in these two directories.
