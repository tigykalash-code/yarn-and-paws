# Yarn & Paws

A cozy first-person 3D crafting game about exploring a mountain of yarn, knitting toys, and making a golden sweater.

## Project status

**Milestone 4 — Enclosed level, illustrated menu, and first crochet mini-game**

The workshop, warehouse, and garden now have completed collision boundaries. The title screen uses a separate illustrated background with clickable menu areas. The workbench opens a first-person crochet mini-game: choose a yarn color, make five timed stitches, spend three matching yarn balls, and create a plush cat whose quality depends on timing. The hand and wooden crochet hook are visible in first person. Inventory, crafted toys, player position, opened doors, and the physical yarn pile are stored in the JSON save.

## Requirements

- Godot 4.8 Standard
- Windows 10/11 (x86_64) for the exported build

## Controls

- WASD — move
- Mouse — look around
- Shift — run
- Space — jump
- Ctrl — crouch
- Right mouse button — interact
- E — inventory placeholder
- Esc — pause / release mouse

Click the game window to capture the mouse again.

## Build

Open the project.godot file in Godot 4.8 and press F6/F5, or use the included GitHub Actions workflow.

The workflow can build a Windows x86_64 executable on pushes to main and on manual runs. To make the first build, open **Actions → Build Windows game → Run workflow**, select `main`, and press **Run workflow**. When the run finishes successfully, download the `YarnAndPaws-Windows` artifact from that run.

## Development approach

Each milestone is kept small and independently testable. Existing mechanics should be extended rather than rewritten. Keep the main branch playable.
