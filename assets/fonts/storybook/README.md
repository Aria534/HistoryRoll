# HistoryRoll storybook screen-heading font

The custom colored bitmap font recreates the supplied HISTORY ROLL logo's friendly
slab-serif letter shapes, gold/cream highlight, dark-brown outline and burgundy
shadow. The original embedded typeface was not identified. This is a visual
recreation, not a recovered or exact-match TTF.

## Assets

- `heading.fnt`: the reusable Godot BMFont resource.
- `heading_atlas.png`: unchanged generated RGBA glyph artwork (1448 x 1086).
- `glyph_regions.json`: manually reviewable glyph rectangles; no overlapping UVs.
- `level_banner_blank.png`: the existing red/book/sun banner with its baked
  title lettering removed (2058 x 764). The original title PNG is preserved.
- `source.json`: full built-in image_gen prompts, source filenames, hashes and
  executed verification results.

Godot imports the PNG into the BMFont's font-data resource. Its standalone PNG
import is intentionally skipped by the BMFont importer. Use the .fnt resource
on a Label; do not load the PNG at runtime.

## Integration and scope

`res://storybook_heading.gd` is a tool script on existing heading Labels. It
fits changing text to the available plaque, preserves colored glyphs, and avoids
applying a second outline/shadow. Set **Maximum Font Size** in the Inspector to
adjust a heading's upper size limit. Responsive Settings, Hero Cards and Help
layouts supply their own scaled maximum. The curved Level Selection heading
inherits this fitter through `curved_title_label.gd`.

Fourteen existing heading nodes across nine scenes use this font: Level Selection
(and its Help), Settings (and its Help), Hero Cards, Character Unlock, Story Mode,
Hero Story video ending, Name Entry's intentionally hidden Welcome heading,
Certificate and Level Completed/Answer Review. The Welcome heading stays hidden.

The Main Menu's reference logo and current loading artwork are preserved.
Level-row artwork, hero-name labels, button captions, quiz/body text, navigation,
gameplay logic, music and saved progression are unchanged.

Changed presentation scripts: `storybook_heading.gd`,
`curved_title_label.gd`, `settings.gd`, `hero_cards.gd`,
`how_to_play_panel.gd`, and the two heading calls in
`level_completion_card.gd`. Scene edits only style existing heading nodes;
the Level Selection title additionally uses the blank banner asset.
Existing tests were updated for live title rendering and the already implemented
Start Game -> Player Name Entry -> Level Selection route.

Supported: A-Z, digits and the punctuation listed in source.json. Lowercase input
uses uppercase title glyphs. This font is intended for short headings, not
paragraphs or unrestricted player names.

## Executed verification - 2026-12-01

Godot 4.7.1, desktop Compatibility renderer, Dummy audio.

| Suite | Passed checks | Failed checks |
| --- | ---: | ---: |
| storybook_heading_test | 226 | 0 |
| level_selection_test | 97 | 0 |
| level_selection_layout_test | 973 | 0 |
| settings_design_test | 303 | 0 |
| how_to_play_design_test | 1375 | 0 |
| hero_cards_design_test | 453 | 0 |
| level_completion_test | 532 | 0 |
| answer_review_test | 223 | 0 |
| hero_story_video_player_test | 206 | 0 |
| story_mode_cinematic_test | 353 | 0 |
| player_identity_test | 145 | 0 |
| main_menu_redesign_test | 442 | 0 |
| how_to_play_editor_preview | 59 | 0 |

Final results: **5328 runtime checks** and **59 Editor-preview checks**, zero failed checks.

The font checks cover the complete glyph set, atlas bounds/separation, all fourteen
scene heading assignments, dynamic title changes and smaller available widths.
Existing suites cover screen layouts, button navigation, locks/unlocks,
persistence, results/review and story/video controls.

Actual screen captures were rendered at 1024x1536 and 720x1280, plus existing
suite portrait sizes down to 390x844 and 442x663. Visually reviewed Level Selection,
Settings, Hero Cards, Help, results and the story ending. Check the capture paths
in source.json under Godot's user-data folder.

All scene node names/counts, hierarchy and signal declarations match the
pre-change versions. Twenty protected source/art/save files retain their hashes,
including the current user edits outside the Level Selection title.

Some test processes report engine resource/ObjectDB cleanup warnings. The initial
standalone Editor-preview harness quit during Editor startup and crashed; the
rerun with a four-second startup delay completed all 59 assertions and exited
normally (code 0), while still reporting native cleanup warnings. No script parse
errors were found in the final test runs. Physical Android testing was not done.

## Manual check

1. Let Godot finish importing the project.
2. Run Main Menu -> Start Game -> Name Entry -> Level Selection.
3. Open Help, then check Settings -> How to Play and Hero Cards.
4. Verify title lettering and fit at the intended portrait resolution.
5. Complete/review a test level and check both results headings.
6. Keep the existing saved progress; no reset is needed.
