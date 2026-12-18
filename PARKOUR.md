# CHROME / FIGURE 8

Godot / Xogot movement prototype. Open project.godot and run the main scene.

Three continuous ascending figure-eight laps (roughly 700 m along the centerline); 28 m rise per lap, 84 m total. The route crosses itself at different elevations. Both sides have continuous segmented collision walls, varying in width; sparse recovery platforms with increasing spacing separate long open-air sections. Wall visuals share a mesh; collision shapes are local convex prisms. Ordered gates guide the route and keep a separate personal best. No art assets, textures, or images added.

## Movement
- Ground controls and slide unchanged. SLIDE detaches from side wall runs.
- Stronger air steering (31–39 m/s²), horizontal momentum retained when the stick is released, 19 m/s air-steering cap.
- Wall kicks launch outward at 10.8 m/s and along the wall at 12.5–15 m/s, with 10.4 m/s vertical speed and a short launch lock.
- Side wall runs continue across gentle course-wall seams. Near-wall jump input and a short wall-contact grace window assist chaining. Wall kicks refresh the optional double jump.
- Touch: left stick, right drag, JUMP, SLIDE, RETRY. Keyboard WASD/Shift/Space/C/R.

This is a geometry and movement prototype, not a verified finished course. Xogot runtime, frame rate, traversability and shortcut resistance require device testing.
