# NEON PARKOUR LAB v2.0.0

Godot 4.7 / Xogot. This is a first small external-asset city prototype, not the old procedural district.
- 70 x 72 m playable floor; 12 placed building instances from 3 Quaternius free Downtown City MegaKit models, AC props, real imported textures and normal/roughness maps.
- Kenney road tiles form the main cross street. Two elevated links use the road mesh over structural collision decks.
- Source textures/UVs are retained. The ground uses an extracted Quaternius asphalt texture. The sky uses a procedural sky gradient, not an imported HDRI.
- Local fixture pool remains limited to four spotlights and one shadow-enabled light. Asset scenes and materials are reused.
- Core building colliders are simplified boxes measured from source mesh bounds; cosmetic trim has no separate collision. Physical route traversal needs testing.
- The original procedural city scripts were removed from main and remain in the v1.0.6 Git history. All movement functions, movement constants, camera and avatar are retained. project.godot unchanged; HUD shows v2.0.0.
- The model files and their licenses are in assets/. See ASSET_CREDITS.md. No paid assets or network needed at runtime.
- Models have embedded EXT_texture_webp textures; Godot 4.7 supports the extension. Xogot import/rendering and iPhone frame rate not tested here.

## Controls
Left stick move, full stick sprint; right swipe look; JUMP (including double jump and wall kick); SLIDE (including landing queue); RESET. Keyboard WASD/Shift/Space/C/R and mouse look. Existing wall-run, wall-climb, mantle and step traversal retained.
