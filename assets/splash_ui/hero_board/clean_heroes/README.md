# Clean six-hero loading header

Applied on 1 December 2026 using the user's supplied six-hero reference.

The transparent header depicts the same six heroes and gold HistoryRoll /
Snake & Ladder scroll. Decorative leaves and yellow rays from the older
header are absent. The scenery remains visible through the transparent
background and spaces between the characters. The existing live tagline
and subject caption remain separate, with no duplicated caption pills.

## Files

New:
- hero_header.png: built-in imagegen output, copied unchanged.
- hero_header.png.import: Godot import metadata.
- source.json: full generation prompt, source roles, hash and verification.
- README.md: this integration record.

Modified:
- res://splash_screen.tscn: assigns the new header and its complete atlas bounds.
- res://splash_screen.gd: uniformly fits the new aspect ratio inside the existing
  840x560 header area so faces are not stretched and captions do not overlap.
- res://tests/splash_screen_test.gd: updates the expected header resource path.

The original res://assets/splash_ui/hero_board/hero_header.png is preserved.
The existing board/background PNGs, ladder/number drawing, caption positions,
progress-bar layout, loading/fade logic, nine-second minimum, Main Menu routing,
Music preference and shared instrumental soundtrack are retained.

No scene node was created, deleted, renamed or reparented: 14 before and after.
The user's pre-existing Level Selection scene edit is preserved byte-for-byte.
Protected save/settings, gameplay, Main Menu, audio and board hashes are unchanged.

## Verification actually executed

Godot 4.7.1 desktop, Compatibility renderer, Dummy audio:
- 1,139 checks passed, 0 failed.
- Nine portrait sizes: 1024x1536, 720x1280, 1086x1448, 1065x1477,
  1080x1920, 1080x2340, 1080x2400, 390x844 and 442x663.
- Real-time startup measured 9.498 seconds including fades/frame overhead.
- Checked aspect ratios, caption spacing, board numbers, live progress,
  guarded mouse/touch/key input, one-time transition and actual Main Menu entry.
- Visually reviewed actual 442x663 and partly-filled 720x1280 Godot captures.
  All six heroes and the complete scroll are visible with no black rectangle.
- git diff --check passed.
- Two ObjectDB instances are reported at test shutdown; suite exits 0.
  Import-only Editor reports this workstation's external-editor configuration
  issue. No runtime script/parse errors were reported.
- Physical Android and audible music playback were not tested.

## Manual check

1. Stop the old game with F8, then start with F5.
2. Check the new six-hero group, complete spear/fist/scroll, transparent backdrop,
   and single copies of the two caption lines.
3. Watch the loading bar and confirm Main Menu opens after the existing intro.

No Inspector setup, node creation or signal wiring is needed.
