# NEON PARKOUR LAB v0.6

Godot 4.7 / Xogot. The editor scene is intentionally minimal; the training map is generated when Play starts.
Compatibility renderer; no imported assets, external plugins, real-time lights or shadows.

- Landscape game orientation. Left stick: analog movement. Full stick: automatic sprint.
- Right thumb: swipe to look. JUMP: jump. RESET: return to spawn.
- Sprint directly toward a wall while facing it: climb automatically from the ground or air. Keep the stick forward. No climb timer or altitude limit.
- At a clear roof edge, a 0.48-second collision-checked mantle raises the player and moves them over the edge. Release the stick to resume movement.
- Sprint and jump close to a side wall, moving along it: wall run for up to 1.4 seconds. JUMP on the wall: wall kick; chain onto a different wall face before landing.
- JUMP again while freely airborne: one extra jump. It recharges on landing, not on every wall attachment. A wall kick takes priority over the extra jump.
- Practice on the marked 5.4 m front wall and the 18 m tower to the left of the training alley.
- Keyboard: WASD, Shift to sprint, Space, R. Drag right side with mouse to look.
- The project.godot file is unchanged to reduce Xogot pull conflicts; the HUD shows the release version.
- Xogot/iPhone runtime testing pending.
