# NEON PARKOUR LAB v0.5

Godot 4.7 / Xogot. Clone this repository into the local Xogot folder.
The editor scene is intentionally minimal; the training map is generated when Play starts.
Compatibility renderer; no imported assets, external plugins, real-time lights or shadows.

- Landscape game orientation.
- Left thumb: analog movement. Full stick: automatic sprint.
- Right thumb: swipe to look. JUMP: jump. RESET: return to spawn.
- Sprint and jump while close to either marked long wall, moving along it: wall run.
- JUMP during wall run: wall kick. Hold the stick toward the next wall or along the alley to automatically chain onto another wall before landing.
- Sprint and jump toward a wall head-on to climb vertically. Maximum wall run or climb: 1.4 seconds per attachment.
- The same wall face cannot be re-used until another wall face is acquired or the player lands.
- The training alley has taller side walls and a lower marked wall at its end for practicing vertical climbs.
- Camera roll is reversed for side wall runs and stays level during climbs.
- Keyboard: WASD, Shift to sprint, Space, R. Drag right side with mouse to look.
- Xogot/iPhone runtime testing pending.
