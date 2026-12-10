# HistoryRoll shared background music

The installed soundtrack is **HistoryRoll - Lakbay at Tuklas**, a light-adventure instrumental
composed and synthesized specifically for this project on 2026-12-10. It replaces
the previous 39-second soundtrack excerpt. No external recordings, samples,
vocals, voice models, or music-generation service are used in the new track.

## Sound and format

- 96 BPM, C major, 4/4; four developing eight-bar phrases.
- 32 bars / 80.000 seconds; stereo Ogg Vorbis at 48 kHz.
- A rounded wooden-key melody, shorter plucked strings, light wood/shaker taps,
  gentle bass and sparse flute responses. Pads and reverb are reduced; there
  are no heavy drums. This revises the first 80 BPM mix after it felt sleepy.
- Note tails and stereo reflections wrap into the beginning of the track to
  avoid a silent gap when looping. The whole file does not fade out at its end.
- The existing Music player supplies startup/transition fades and enables Ogg
  looping. Its existing -8 dB setting is preserved; Sound Effects remain separate.

The composition, local synthesis, format and checksums are documented in
`main_menu_source.json`. The full arrangement is retained in the renderer so
the custom composition can be edited and rebuilt.

## Integration and settings

`res://assets/audio/music/main_menu.ogg` remains the shared soundtrack for Loading,
Main Menu, name entry, Level Selection / Help, all six gameplay boards and
results, Character Unlock, unlock confirmation, certificates, Settings, Hero
Cards, cinematic Story Mode, and story ending screens.

AudioManager resolves existing `level_select.ogg`, `gameplay.ogg`, and
`victory.ogg` role requests to `main_menu.ogg`. Related scenes keep the same stream
and playback position. No scene, navigation or gameplay changes are needed.

Startup loads the existing Music ON/OFF preference from
`user://historyroll_settings.cfg` before playing. Music OFF stays silent across
scenes. Hero Story videos pause this player for their embedded narration;
ending, skipping or leaving a video resumes the same loaded track and position.
Video pause/resume does not overwrite the saved Music setting. Cinematic Story
Mode retains separate narration/SFX and its existing shared-music behavior.

## Rebuilding or replacing the music

`tools/render_historyroll_music.py` contains the full note arrangement and sound
synthesis. Building requires Python 3.10+ standard library and FFmpeg with the
libvorbis encoder; these are build tools only, never Android dependencies.

```text
python tools/render_historyroll_music.py --ffmpeg PATH_TO_FFMPEG --work-dir TEMP_FOLDER
```

The renderer writes `main_menu.ogg` and its source manifest. Intermediate WAV audio
stays in the specified work directory. Godot imports the finished Ogg; the game
works offline without Python, FFmpeg, a server or downloaded music.

To use another track later, replace `main_menu.ogg`, then stop and run the game
again so AudioManager loads the new file. Keep the resource path and import UID.

## Verification

The existing `tests/audio_manager_test.gd` checks the new duration, actual loop
playback, shared roles, Music ON/OFF persistence, video pause/resume and separate
answer effects. `tests/scene_music_test.gd` checks the real loading/menu handoff,
all six boards/results, Settings, Hero Cards and story ending/video transitions.
Run these checks after replacing the asset; a technical audio capture does not
replace a human listening review on the target phone.

Executed on the revised mix in Godot 4.7.1 (2026-12-10): AudioManager 51 passed,
scene music 388 passed, and global button-click audio 58 passed; **497 passed,
0 failed**. Full decode confirmed 80.000 seconds, stereo 48 kHz, no clipped
samples, -16.1 LUFS integrated loudness and -3.9 dBFS true peak before Music bus
gain. The decoded loop seam step was 0.00256. Actual loading Music-bus capture
contained 12,288 frames with peak 0.1706.

Existing ObjectDB/resource shutdown warnings and the editor's external-editor
configuration warnings remain. Physical Android and speaker listening were not
tested. Real settings and player progress were preserved.
