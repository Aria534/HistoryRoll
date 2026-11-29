Active design note: the visible Level Selection now uses the reference-based assets in ../faithful_reference/. The notes below record the earlier font/layout iterations.

# Rounded reference Level Selection

The latest user reference is applied directly to the existing Level Selection.
The courtyard and six framed hero portraits are retained. The rows now have
smooth cream-and-gold frames, readable rounded dark lettering, and centered
cream/gold padlocks in brown sockets. The book title and red PLAY button use
the same rounded lettering. No UI leaf ornaments were added.

## Files and assets

Modified:
- `res://level_selection.tscn`: resource assignments and requested layout,
  existing title/PLAY Labels and small matching Back/Help icons.
- `res://level_row.tscn`: shared font, text padding and lock geometry.
- `res://level_row.gd`: fit full names into at most two lines, with surname
  breaks where needed. Font sizing respects both available width and height.
- `res://tests/level_selection_test.gd` and
  `res://tests/level_selection_layout_test.gd`: updated artwork expectations
  and checks for wrapped, unclipped text.

New assets in this folder:
- `row.png`, `play_blank.png`: built-in imagegen output, copied unchanged.
- `back.svg`, `icon_base.svg`, `padlock.svg`: native SVG icon variants.
- Godot-generated `.import` files.
- `source.json`: complete prompts, generated dimensions/hashes and test record.

Font: `res://assets/fonts/CherryBombOne-Regular.ttf` (already in the project).
License: `res://assets/fonts/CherryBombOne-OFL.txt`, SIL Open Font License 1.1.
Cherry Bomb One recreates the rounded bubble visual style; the exact reference typeface has
not been identified, so this is not an exact-font claim. The existing blank
`heritage_courtyard/title.png` is reused with one live title Label.

## Preserved behavior

All six rows remain individually adjustable in the 2D Editor. No nodes were
created, deleted, renamed or reparented (64 scene nodes before and after).
PLAY, Back, Help, input animations and ProgressManager navigation are retained.
The existing level-selection script is unchanged.

A fresh player has Level 1 available and five locks. Legitimate returning-player
unlocks remain visible and selectable. Unlocking hides the padlock without
moving the name. Original progress is never reset. Gameplay, Main Menu, audio,
Settings, catalog and actual progress/settings files match their before hashes.

## Verification actually executed

Godot 4.7.1 desktop, Compatibility renderer, Dummy audio driver:
- Navigation/progression/persistence: **97 passed, 0 failed**.
- Layout and rendered interaction checks: **980 passed, 0 failed**.
- Total: **1,077 passed, 0 failed**.
- Rendered at 1024x1536, 720x1280, 1086x1448, 1080x1920, 1080x2340,
  1080x2400, 390x844 and 442x663.
- Visually reviewed the 1086x1448, 442x663 and 720x1280 captures and the
  actual-project navigation capture.
- Checked five fresh-player locks, returning-player locks, automatic Level 2
  and Level 3 unlocks, persistence, pointer hit testing on PLAY, Help open/close,
  and actual Start Game -> name entry -> Level Selection -> Back.
- First layout run found one title/Level 1 clearance failure; it was corrected
  before the final run. Name padding and surname wrapping were also refined
  after visual review.
- Rendered suite contains no error/warning entries. Headless navigation exits
  0 with shutdown cleanup messages (4 ObjectDB instances, 2 resources still
  in use). Editor import exits 0 and logs the external-text-editor
  configuration error already present on this workstation.
- Physical Android and audible playback were not tested.
- `git diff --check` passed.

Captures: `user://level_selection_442x663.png`,
`user://level_selection_reference_1086x1448.png`,
`user://level_selection_720x1280.png`,
`user://level_selection_returning_1024x1536.png`, and
`user://level_selection_actual_project.png`.

## Manual check

1. Stop the running game (F8), then launch with F5.
2. After the existing loading intro, choose Start Game and continue past name entry.
3. Check the rounded title and level names, gold locks, small Back/Help icons,
   and red PLAY button. Your own saved unlocks still apply.
4. Open Help, close it, select an available level and press PLAY.
5. Back returns to the existing Main Menu.

No Inspector setup or new signal connections are required.

## Font correction following visual feedback

The user rejected Titan One because its flat, wide block shapes differed from
the reference. An actual Godot font comparison was rendered for Cherry Bomb
One, DynaPuff 700, Chewy and Coiny. Cherry Bomb One was selected for its rounded
bubble shapes. Only font references changed in the scenes for this correction;
row/button geometry, locks and layout are unchanged.

The selected TTF and its OFL license are bundled under assets/fonts.
Official source: https://github.com/google/fonts/tree/main/ofl/cherrybombone.
The original reference typeface remains unidentified; no exact-font claim is
made. The final font correction was re-tested: 980 layout/render checks and
97 navigation/progression checks passed, all with zero failures. Actual
renders at 1086x1448 and 442x663 were visually reviewed after changing fonts.

## Curved title refinement

The existing CHOOSE YOUR LEVEL TitleLabel now uses Cherry Bomb One at size 64
(previously 58). An 18-unit gentle upward arch follows the existing banner.
No new text nodes, duplicate lettering, or raster replacement was created.

Files for this refinement:
- level_selection.tscn: existing title Label font size, script and material.
- curved_title_label.gd: editor-enabled resize-aware curve configuration.
- assets/level_selection_pixel/rounded_reference/curved_title.gdshader:
  local-coordinate text bend, preserving the font, outline and shadow.

The title material is local to each scene instance. The Curve Height property
can be adjusted on UIRoot/TitleBanner/TitleLabel in the Inspector; no setup is
required. Existing title geometry, row fonts, locks, buttons, navigation,
music and actual saves were preserved. Node count remains 64.

Godot 4.7.1 verification for this refinement: 980 layout/render checks passed,
0 failed, across eight portrait sizes, including actual Main Menu entry,
PLAY pointer hit testing, Help, Back and returning-player state. Actual
1086x1448 and 442x663 renders were visually reviewed: text follows the arch,
is larger, and stays inside the red panel/gold border. Rendered test logs
have no error/warning entries. Protected file hashes are unchanged.
No physical Android device test was performed.
