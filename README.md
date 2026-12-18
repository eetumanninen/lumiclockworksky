# Lumi & the Clockwork Sky

A grappling-hook bullet-hell action platformer made in **Godot 4.3+**.
Swing through the floating city of Halcyon, zip-strike its guardian machines, dance through bullet curtains,
and climb to the Heart Engine to find Papa.

## How to play
1. Open Godot 4.3 (or newer) → **Import** → select `project.godot` in this folder → **Import & Edit**.
2. Wait for the first import to finish (a few seconds), then press **F5** (Run Project).

## Controls (keyboard + mouse)
| Action | Input |
|---|---|
| Move | A / D |
| Jump (hold for higher) | Space |
| Drop through platforms | S + Space |
| Aim | Mouse |
| Grapple (hold to swing, release to fly) | Left click |
| Reel chain in / out | W / S while hooked |
| Grapple-jump | Space while hooked |
| Zip to anchor | Shift / Right click while hooked |
| Dash (invulnerable) | Shift / Right click |
| Zip-strike an enemy or boss | Grapple it |
| Overdrive Burst (clears bullets) | Q (when the meter is full) |
| Advance dialogue / skip scene | Space or click / Tab |
| Pause | Esc |

**Tips:** brushing past bullets ("grazing") charges Overdrive. Striped blocks can't be grappled.
Lanterns are checkpoints and refill your hearts. Eight memory fragments are hidden in the city.
Options include volume sliders, screen shake, game speed (85% / 70%) and an invincibility assist.

## What's inside
- `scripts/` — all game code (GDScript). `levels.gd` is generated from `_generators/levels.py`.
- `assets/` — portraits, tiles, backgrounds, bullet sprites, music, sound effects and voice "babble",
  all generated procedurally by the Python scripts in `_generators/` (no third-party art or audio).
- `assets/fonts/` — M PLUS Rounded 1c and Fredoka (SIL Open Font License).
- `tests/drive.gd` — a debug-only scripted test driver (only loaded with `-- --drive=...` on the command line).

To regenerate assets: `pip install cairocffi pillow numpy scipy` (plus ffmpeg), then run
`python portraits.py`, `python world_art.py`, `python audio.py`, `python levels.py` from `_generators/`
(they write into `/home/claude/lumi/...`; edit the paths at the top of each file first).
