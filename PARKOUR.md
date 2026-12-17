# CHROME / TIME TRIAL — HARD 01

Godot / Xogot. Open project.godot and run the main scene.

The current prototype has one hard time-trial course with eight ordered gates, automatic timing, a local personal best, immediate retry and automatic reset after falling. No third-party assets or city-generation scripts are required.

## Controls

- Touch: left stick (full deflection to sprint), right drag to look, JUMP, SLIDE, RETRY.
- Keyboard: WASD, Shift, Space, C, R; mouse drag to look.
- Movement includes wall running, wall climbing, wall kicks, double jumps, sliding, mantle and automatic low steps.

## Godot source

- game.gd: movement, physics, camera and reset.
- time_attack.gd: course geometry, gates, timing, best-time storage.
- hud.gd: input and movement HUD.
- avatar.gd: first-person arms and animation.
- main.tscn and project.godot: scene and project setup.

The earlier city prototype remains in Git history. The independent browser ADV (index.html) is retained. HARD 01 traversal and Xogot performance have not been verified on-device.
