Active design note: Cherry Bomb One is retained as a fallback. The visible Level Selection title, rows and PLAY now use reference-based PNG lettering from assets/level_selection_pixel/faithful_reference/.

HistoryRoll rounded Level Selection font

Family: Cherry Bomb One
Designer: Satsuyako
Godot file: res://assets/fonts/CherryBombOne-Regular.ttf
License: SIL Open Font License 1.1, bundled in CherryBombOne-OFL.txt.

Official source:
https://github.com/google/fonts/tree/main/ofl/cherrybombone
https://raw.githubusercontent.com/google/fonts/main/ofl/cherrybombone/CherryBombOne-Regular.ttf

Applied to existing Level Selection TitleLabel, six Name Labels, PLAY and
the existing Help question mark. Existing scene geometry is unchanged.
Titan One remains available elsewhere in the project.

Chosen after actual Godot comparison against Titan One, DynaPuff 700,
Chewy and Coiny. It has soft rounded bubble letterforms closer to the
user's reference; the exact typeface in the reference is not identified.

Verification on 2026-11-29: 980 layout/render checks and 97 navigation,
unlock and persistence checks passed. Eight portrait sizes were rendered.
Real save/settings, gameplay, music and navigation code hashes unchanged.
The headless navigation suite reports shutdown cleanup warnings; the
rendered suite has no script errors or error/warning entries.
No physical Android test was performed.
