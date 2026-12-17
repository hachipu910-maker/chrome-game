# NEON PARKOUR LAB v0.14

Godot 4.7 / Xogot. The editor scene is intentionally minimal; the training map is generated when Play starts.
Compatibility renderer; no imported assets, external plugins, real-time lights or shadows.

- Landscape game orientation. Left stick: analog movement. Full stick: automatic sprint.
- Right thumb: swipe to look. JUMP: jump. RESET: return to spawn.
- Sprint directly toward a wall while facing it: climb automatically from the ground or air. On entry the camera pitches up toward 35 degrees over 0.18 seconds, unless already looking higher. Any manual look input cancels the assist; it never repeats during a continuous climb. Keep the stick forward to climb regardless of subsequent camera heading. No climb timer or altitude limit.
- At a clear roof edge, a 0.48-second collision-checked mantle raises the player and moves them over the edge. On completion, resume movement at the current stick direction and walk/dash speed with no forced stop and no view-angle or visibility gate. Neutral input means no forced movement.
- Grounded movement steps smoothly onto detected ledges 0.12–0.80 m high without a jump impulse. The capsule's lift and horizontal path are collision-checked; camera height changes directly with the capsule and horizontal travel continues at input speed. Releasing or sharply changing input cancels the assistance. Manual jump takes priority before the step starts; the second jump is not consumed.
- Airborne contact with a vertical wall triggers a wall run for up to 1.4 seconds regardless of stick direction or sprint. A head-on sprint still triggers climbing. Tangential input selects the run direction; otherwise use incoming velocity, then view heading. JUMP on the wall: wall kick; chain onto a different wall face before landing. Side attachment reuses move_and_slide collision data rather than six proximity rays.
- JUMP again while freely airborne: one extra jump. The entire velocity is replaced with the current input direction and walk/dash speed plus 7.2 m/s upward. A neutral stick gives a vertical jump with zero horizontal velocity. It cancels wall-kick momentum. A deliberate second jump permits one immediate frontal climb (including the previous wall face) when facing and sprinting into the wall; side wall attachment still has a 0.12-second delay. Normal air control resumes after the launch frame. The extra jump recharges on landing, not on every wall attachment. A wall kick takes priority over the extra jump.
- Camera-space first-person hands and short forearms only. Both gloves stay near the lower corners of the view when looking straight ahead. Actual displacement drives a reduced gait (0.9 radians/metre on the ground, 1.25 during climbing), with smaller swing and slower pose transitions. Shared unlit meshes/materials, no extra collision shapes; hands render over nearby geometry. No altitude HUD added.
- Practice on the marked 5.4 m front wall and the 18 m tower to the left of the training alley.
- Keyboard: WASD, Shift to sprint, Space, R. Drag right side with mouse to look.
- The project.godot file is unchanged to reduce Xogot pull conflicts; the HUD shows the release version.
- Xogot/iPhone runtime testing pending.
