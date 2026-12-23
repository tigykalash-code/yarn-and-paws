# Yarn & Paws

A cozy first-person 3D crafting game about exploring a mountain of yarn, knitting toys, and making a golden sweater.

## Project status

**Milestone 2 — Connected warehouse and physical yarn mountain**

The playable prototype now includes the workshop, an opening warehouse door, a large connected hangar, and a physics-based pile of collectible yarn balls. Right-click a yarn ball to collect it; the inventory counter tracks the total. The mountain is an early blockout and will receive better models, yarn colors, and more refined collapse behavior in later milestones. The outdoor street, crafting, customers, character editor, and persistent world saves are still planned.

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
