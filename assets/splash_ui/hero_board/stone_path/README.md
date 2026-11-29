# Stone-path loading-screen design

Applied to the existing HistoryRoll splash on 29 November 2026 using the user's
latest loading-screen reference. New bitmap artwork was produced with the
imagegen skill in built-in mode. Final generation/refinement prompts are in
[source.json](source.json).

- `background.png`: blue sky, trees, grounded nipa hut, lawn and foreground props.
- `board.png`: grounded cream/terracotta stone path, two green snakes, START
  sign, and the gate/flag connected to the last stone.
- Existing hero header, Lora number font and wooden ladder sprite are reused.

`splash_screen.tscn` still has the same 14 nodes. Its two raster references now
use this folder. The existing script adapts the reference composition to portrait
screens. Caption and progress-fill nine-slice margins scale per viewport.

`splash_board_art.gd` still draws 1–30 as live, centered text in START-to-gate
order. Each right bend has a visible dividing seam. The two separate ladders
sit between number labels rather than covering them. This is decorative
loading artwork and does not change any playable board or tile rules.

The existing live yellow ProgressBar, resource loading, input guards, fade
sequence and nine-second minimum remain. The measured transition was 9.600
seconds including fades/frame overhead. The shared instrumental BGM continues
into Main Menu. No Inspector edits or signal connections are needed.

Executed in Godot 4.7.1: **1,139 checks passed, 0 failed**, across nine portrait
sizes. Final 442×663 and 720×1280 captures were visually reviewed. The suite
also exercises actual Main Menu startup and the existing four controls.

Two ObjectDB shutdown warnings remain. The import-only Editor check reports
the existing external-editor launch configuration errors. No runtime script
or parse errors were reported. Physical Android testing was not performed.

Press F8 then F5 to run the updated loading scene. Confirm the stone path and
clear numbers, watch the yellow bar fill, and wait for Main Menu after nine
seconds. Existing tap/key skip guards still apply.
