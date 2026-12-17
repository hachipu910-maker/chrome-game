# CHROME / TIME TRIAL — CIRCUIT 01

Open project.godot in Godot / Xogot and run the main scene.

One roughly 474 m continuous time-trial route: 20 ordered gates, four connected sectors, three right-angle turns, automatic timing, a separate local best, immediate retry and fall reset. No third-party assets.

- A: hurdles, long wall-run gap, climb to the high deck.
- B: low tunnel, narrow direct island or wider offset pads, descending jump.
- C: two tower ascents, descending alternating jumps.
- D: opposite-side wall-run gap, descent, vault/bypass choice, precision landing and final slide.

Gates follow the direction of each sector. The HUD points toward the next gate and displays the horizontal distance. Both branch routes merge at the same gate; no action counters are required.

## Controls
Touch: left stick (full deflection to sprint), right drag to look, JUMP, SLIDE, RETRY. SLIDE detaches from side-wall running without jumping. Keyboard: WASD, Shift, Space, C, R; mouse drag to look. Wall-running, wall climbing, wall kicks, double jumps, sliding, mantle and low steps are retained.

## Source
game.gd: movement and camera. time_attack.gd: route, gates and timing. hud.gd: input and movement HUD. avatar.gd: first-person arms. main.tscn and project.godot: project setup. The independent browser ADV remains available.

Route traversal, shortcut prevention and performance have not been verified on Xogot hardware.
