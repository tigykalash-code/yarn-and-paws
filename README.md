# Yarn & Paws

A cozy first-person 3D crafting game about exploring a mountain of yarn, knitting toys, and making a golden sweater.

## Project status

**Milestone 1 — Workshop blockout and first-person movement**

This is an early playable prototype. The workshop currently uses simple pastel 3D shapes; polished cartoon models, textures, the warehouse, street, crafting, customers, and saving will be added in later milestones.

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
