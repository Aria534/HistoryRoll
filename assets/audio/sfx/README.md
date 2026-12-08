# HistoryRoll answer sound effects

The game uses these installed offline Ogg Vorbis clips from the user-provided
[correct/incorrect reference video](https://www.youtube.com/watch?v=jBsOdep6YqI)
by Sound4effects:

- `correct_answer.ogg`: the green-check/right cue (1.37 seconds).
- `incorrect_answer.ogg`: the red-X/wrong cue (1.15 seconds).

The creator's [original sound pack](https://sound4effects.com/downloads/correct-and-incorrect-sound-effect-right-or-wrong/)
offers the effects for quizzes, games, educational content and mobile apps.
Source offsets, processing details and checksums are recorded in
`answer_sounds_source.json`. These are excerpts from the reference audio,
with boundary fades and level adjustment; pitch and speed are unchanged.

Both files play once, without looping, through AudioManager's existing SFX bus
and respect the saved Sound Effects ON/OFF setting. Background music uses its
separate Music bus. No network connection is needed during gameplay.

Replace either file using the same filename to change its effect. Godot imports
both as Ogg Vorbis with Loop disabled. The existing generated tones remain the
fallback if an installed clip is unavailable.
