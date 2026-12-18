# CHROME / FIGURE 8 MIXED

Geometry-only Godot / Xogot prototype. Three ascending laps (84 m elevation). Lap 1 curved; lap 2 mixes a polygonal lobe and curved lobe; lap 3 polygonal with beveled corners and straight sections. Both walls have stable left/right identities across collider seams. Sparse recovery decks, directional gates, local best, retry and fall reset. No generated images or extra art.

## Movement
- Wall run has no time limit. Track actual tangential horizontal distance. First 10 m hold height, then descend at 0.12 m per metre. First 18 m preserve entry speed, then progressively stronger exponential loss, reaching min(entry speed, 6 m/s) at 50 m. Same-side recontact retains fatigue; opposite side or landing resets it. SLIDE detaches with current tangential speed.
- Air control scales from 31 to 78 m/s² with movement/input angle 30–90 degrees and stick deflection. Air speed cap 24 m/s.
- Wall kicks carry forward momentum; optional double jump refreshes after a wall kick or landing. Brief wall-contact grace, eight-direction near-wall probes, launch-frame priority and quick-tap buffering.
- Course walls use side runs and kicks rather than automatic frontal climbs; other geometry still supports the original climb/mantle. Jump takes priority over opportunistic attachment, and a correction jump moving away from a wall is not stolen by a nearby ray hit.

Touch: left stick, right drag, JUMP, SLIDE, RETRY. Keyboard WASD/Shift/Space/C/R. Physical traversal, mobile multi-touch timing and performance still require Godot/Xogot runtime testing.
