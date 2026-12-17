# NEON PARKOUR LAB v0.9

Godot 4.7 / Xogot. The editor scene is intentionally minimal; the training map is generated when Play starts.
Compatibility renderer; no imported assets, external plugins, real-time lights or shadows.

- Landscape game orientation. Left stick: analog movement. Full stick: automatic sprint.
- Right thumb: swipe to look. JUMP: jump. RESET: return to spawn.
- Sprint directly toward a wall while facing it: climb automatically from the ground or air. Keep the stick forward. No climb timer or altitude limit.
- At a clear roof edge, a 0.48-second collision-checked mantle raises the player and moves them over the edge. The final camera view determines whether movement can continue. If the camera is pitched 5–65 degrees below horizontal, its horizontal view is within 35 degrees of movement, the player has confirmed floor contact, the movement direction points into the roof, and at least four of six walkable surface samples are visible (including two distant samples), continue moving with a smooth acceleration. Samples are 1.3 and 2.3 m ahead, with lateral offsets of 0 and +/-0.42 m. Both centerline points need solid support. Screen-edge samples, obstructed samples and steep or missing surfaces do not qualify. Otherwise release the stick to resume movement. No movement input means no forced movement. The six support checks and at most six line-of-sight checks happen only at mantle completion, after the inexpensive angle checks pass.
- Airborne contact with a vertical wall triggers a wall run for up to 1.4 seconds regardless of stick direction or sprint. A head-on sprint still triggers climbing. Tangential input selects the run direction; otherwise use incoming velocity, then view heading. JUMP on the wall: wall kick; chain onto a different wall face before landing. Side attachment reuses move_and_slide collision data rather than six proximity rays.
- JUMP again while freely airborne: one extra jump. The entire velocity is replaced with the current input direction and walk/dash speed plus 7.2 m/s upward. A neutral stick gives a vertical jump with zero horizontal velocity. It cancels wall-kick momentum; a 0.12-second reattachment delay lets the new direction take effect. Normal air control resumes after the launch frame. The extra jump recharges on landing, not on every wall attachment. A wall kick takes priority over the extra jump.
- Practice on the marked 5.4 m front wall and the 18 m tower to the left of the training alley.
- Keyboard: WASD, Shift to sprint, Space, R. Drag right side with mouse to look.
- The project.godot file is unchanged to reduce Xogot pull conflicts; the HUD shows the release version.
- Xogot/iPhone runtime testing pending.
