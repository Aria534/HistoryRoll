# Reference artwork Level Selection

This is the active design following the user's instruction to follow the full
reference closely. It replaces the previous live-font approximations for the
visible title, six rows and PLAY.

The reference has taller soft rounded lettering and smooth illustrated hero
portraits. Those elements are now included in three transparent PNG assets.
The visible lettering is prepared artwork, not an identified or installed
reference TTF. The underlying complete hero names remain in level_title and
the existing hidden Name Labels.

## Assets and source

- rows.png: six full-color row artworks, without baked padlocks.
- title.png: the curved CHOOSE YOUR LEVEL book/ribbon/sun crest.
- play.png: the red/gold PLAY button and its triangle.
- atlas_regions.json: six non-overlapping Godot AtlasTexture regions.
- source.json: complete built-in imagegen prompts, hashes, and verification.

The built-in imagegen tool used the user's uploaded reference. Final PNGs were
copied unchanged from its generated output folder. Sprite regions are assigned
through native Godot AtlasTexture resources; no raster cropping or image
manipulation scripts were used. Mipmaps and linear filtering smooth phone-size
minification. No UI leaf ornaments were added.

The existing heritage courtyard background and the existing native SVG Back,
Help and dynamic cream/gold lock badges are reused.

## Project integration

Files modified for this refinement:
- level_selection.tscn: PNG assignments, six atlas regions, reference-based
  spacing and placement, and hidden duplicate title/PLAY Labels.
- level_row.tscn: activates the already implemented use_embedded_artwork mode,
  draws each full row through the existing Frame node, hides duplicate
  portrait/name rendering, and centers the separate lock over its right slot.
- tests/level_selection_test.gd: artwork-mode expectations, with existing
  progression and navigation coverage preserved.
- tests/level_selection_layout_test.gd: artwork bounds/no-duplicate checks and
  one additional viewport matching the supplied 1124x1399 reference.

The existing level_row.gd, level_selection.gd, gameplay, Main Menu,
ProgressManager, catalog, Settings and AudioManager are unchanged for this
refinement. No scene nodes were added, deleted, renamed or reparented:
64 nodes before and after. The six existing row Buttons remain independently
positionable and resizable in the 2D Editor.

The title and PLAY Labels remain present but hidden. Existing fallback fonts
and the optional curved-label script are retained; they do not draw duplicate
lettering. To change the visible static wording, update the corresponding
artwork asset/atlas region.

## Locking and navigation

The PNG sheet contains no locks. ProgressManager still decides the disabled
state and lock visibility. Fresh-player tests show Level 1 available and five
locks. Legitimate returning-player unlocks are preserved. Unlocking removes
the lock and enables the same full-name row; no save reset or hardcoded lock
states were introduced.

PLAY, Back, Help, button animations and the shared background music remain
functional. Actual saved progress/settings and protected gameplay/audio code
hashes stayed unchanged.

## Verification actually performed

Godot 4.7.1 desktop, Compatibility renderer, Dummy audio:
- Navigation/progression/persistence: 97 passed, 0 failed.
- Render/layout and pointer interaction: 955 passed, 0 failed.
- Total: 1,052 passed, 0 failed.
- Nine viewports: 1024x1536, 720x1280, 1086x1448, 1124x1399,
  1080x1920, 1080x2340, 1080x2400, 390x844 and 442x663.
- Visually reviewed the actual Godot renders at the exact reference size,
  442x663 and 720x1280, then re-reviewed final reference/442x663 captures
  after smoothing the textures.
- Verified automatic Level 2 and Level 3 unlocks, persistence, returning
  states, five fresh-player locks, PLAY hit testing, Help and actual
  Main Menu -> name entry -> Level Selection -> Back navigation.
- Final rendered logs contain no error/warning entries. Headless navigation
  exits 0 with shutdown cleanup messages (4 ObjectDB instances and 2 resources
  still in use). Editor import exits 0 and reports the workstation's
  external-text-editor configuration error.
- Physical Android and audible music playback were not tested.
- git diff --check passed.

The layout check count differs from the earlier live-font design because the
font-shaping checks were replaced with checks for full-row atlas artwork,
bounds and duplicate prevention; navigation/state coverage remains.

## Manual check

1. Stop the running game with F8, then launch with F5.
2. Finish loading and open Start Game, then continue through name entry.
3. Inspect the title curve, taller lettering, smooth portraits, line breaks,
   centered locks and red PLAY button.
4. Open Help and close it. Choose an available level, press PLAY and return
   through Back. Existing saved unlocks remain in effect.

No Inspector setup or signal wiring is needed.

Captures:
- user://level_selection_exact_reference_1124x1399.png
- user://level_selection_442x663.png
- user://level_selection_720x1280.png
- user://level_selection_returning_1024x1536.png
- user://level_selection_actual_project.png
