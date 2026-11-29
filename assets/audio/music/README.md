# HistoryRoll shared background music

`res://assets/audio/music/main_menu.ogg` is the shared soundtrack for Loading,
Main Menu, name entry, Level Selection / Help, all six gameplay boards and
results, Character Unlock, unlock confirmation, certificates, Settings, Hero
Cards, cinematic Story Mode, and story ending screens.

AudioManager resolves the existing `level_select.ogg`, `gameplay.ogg`, and
`victory.ogg` role requests to `main_menu.ogg`. The resolved path is checked
before loading or fading. Related scenes keep the same playing stream and
position without restarting. Generic custom/test-track requests still work.

The existing 39-second clip loops continuously, so no longer duplicate file is
needed. Replace `main_menu.ogg` with another Ogg Vorbis file to replace the
shared soundtrack on the next run.

## Narration, videos, and preferences

Cinematic Story Mode uses the global soundtrack with separate narration/SFX.
Its scene-local MusicPlayer stays inactive. Cinematic Pause/Resume also pauses
and resumes the shared music.

Hero Story videos temporarily pause the soundtrack so embedded narration stays
clear. Ending, skipping, or leaving a video resumes the same loaded music from
its paused position. Replay pauses it again. Movie files and audio are unchanged.

`set_music_paused(paused)` never changes the saved Music ON/OFF setting. Music
OFF stays silent during videos, on resume, and across scene changes. Startup
loads `user://historyroll_settings.cfg` before playback. SFX remains separate.

## Installed clip (2026-11-29)

Source: user-provided `Disney's Brave - Instrumental Soundtrack.mp3`.
Excerpt: 00:19-00:58, exactly 39.000 seconds.
Format: stereo Ogg Vorbis, 48 kHz, 705,639 bytes.

The clip has 40 ms fade-in and 120 ms fade-out to soften repeat clicks. The
full source MP3 is not copied into the project. Existing music gain stays -8 dB.

## Instrumental replacement verification (2026-11-29)

The runtime clip is now the separated **Instrumental** stem from the same
00:19-00:58 source excerpt. Processing used UVR-MDX-NET-Inst_HQ_3 locally,
with overlapping windows and symmetric denoising. Model source, checksum,
settings, and output checksum are recorded in `main_menu_source.json`.
The separation tools/model are temporary build-time tools; the game only
loads the finished Ogg and continues to work offline.

Latest checks with the instrumental replacement:

- FFprobe and a full FFmpeg decode: 39.000 seconds, Vorbis, 48 kHz stereo.
- AudioManager: 41 passed, 0 failed, including actual Ogg loop-boundary playback.
- Scene music integration: 388 passed, 0 failed, including every board/results
  screen, Music ON/OFF, and video pause/resume.
- Actual Music-bus capture: 8,192 frames, peak 0.1362.
- Audio/navigation code, all scenes, real Settings, and original MP3 unchanged.

Total: **429 passed, 0 failed**. The existing scene-suite ObjectDB shutdown
warning remains. A human listening review is still needed to assess faint
vocal residue or separation artifacts; model extraction and playback checks
do not certify complete removal of every vocal trace.

The 988-check table below describes the earlier shared-music integration run,
before the instrumental extraction. Cinematic/movie suites were not rerun
for this audio-only replacement.

## Verification (Godot 4.7.1, 2026-11-29)

| Executed suite | Passed | Failed |
| --- | ---: | ---: |
| AudioManager | 41 | 0 |
| Scene music integration | 388 | 0 |
| Story Mode cinematic | 353 | 0 |
| Hero Story video player | 206 | 0 |
| Total | 988 | 0 |

Checks cover actual Ogg loop-boundary playback, shared-role changes without
restart, Music ON/OFF, pause-position freeze/resume, all six boards/results,
narration/SFX separation, and native playback of the four installed hero movies.
Full-length movie completion was not rerun. Loading's actual Music-bus capture
contained 8,192 frames, peak 0.1352. Movie audio reached its existing SFX bus.

No script/parse errors or failed checks were reported. The scene suite reports
an ObjectDB shutdown warning; cinematic/video suites also report resources still
in use at shutdown. Those cleanup diagnostics remain unresolved. All four
suites returned exit code 0. Physical Android and speaker listening were not tested.

Gameplay/progression scripts, every scene file, the installed clip, and the
real Settings file retained their recorded hashes. The real progress file was
updated between automated test runs (17:44:46 local time) and preserved as found;
it was not reset or overwritten to restore its earlier hash.
