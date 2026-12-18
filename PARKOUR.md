# CHROME / MOVEMENT TEST

Open project.godot in Godot / Xogot and run the main scene.

The figure-eight course is temporarily removed from main. A flat ground plane and two plain walls (8 m between inner faces, 66 m long) remain solely for testing wall kicks, distance-dependent wall runs, double jumps, air steering and slide detachment. There are no gates, race route, timer, or new art assets. The previous course and timing implementation can be recovered from commit 4e77e3f69fa9ec6fcff5ff63ab248f0bd50850fd. Existing best-time save files are not touched.

Movement code, parameters, camera, arms and input controls are retained. Touch: left stick, right drag, JUMP, SLIDE, RETRY. Keyboard WASD/Shift/Space/C/R. The independent browser ADV is retained.

Xogot runtime testing remains outstanding.

Optimization pass: wall decay denominator cached, no exponent outside decay range; fewer repeated input/vector and camera calculations; eight wall-kick probes and jump priority preserved. HUD caches viewport-relative coordinates; idle avatar skips redundant pose writes; identical test-wall resources are shared. No parameter or course changes. Runtime FPS and collision behavior still need device testing.
