# Survive field art

Open `Godot/project.godot` from the field kit in Godot 4.7.2 and run it with F5. In the Survive repository, open `examples/field_sample.tscn` and use F6. The sample is an editable map with a breathing, blinking traveller. It has no dependency on the game's scripts.

The traveller's animations share a single sheet, `Godot/art/actors/traveller.png`. The kit also includes two full atlases under `Godot/art` and separate PNGs for static props and terrain in `Individual`. To use the editor resources in another project, copy the three subfolders of `art` into the destination's `res://art/` and keep their names. Set texture filtering to Nearest for crisp pixels.

## Traveller

Assign `art/actors/traveller.tres` to an AnimatedSprite2D. Keep it centered and set Offset to (0, −18) to put the origin between the boots. Play `idle_front`, `walk_right` or another named clip. A full stride covers 32 pixels.

The sheet uses 40 × 36 cells. From top to bottom the rows face front, right, back and left. Each row contains four idle poses followed by eight walking frames. SpriteFrames repeats idle poses to time the breaths and blink.

## Terrain

The four TileMapLayers share `art/tiles/terrain.tres`. For a solid base, fill Grass with any of the first eight tiles in the top row. Select Dirt, Mud or Water and paint the corresponding terrain with **Terrains → Connect**. Keep one material on each layer so the edges show the ground beneath.

The 32 × 32 tiles use terrain set 0. Grass, dirt, mud and water have IDs 0 through 3. Each material has 47 edge and corner arrangements plus 17 variants. The last two numbers in an individual tile's filename are its zero-based atlas column and row.

## Scenery

Select Objects → Scenery to paint from `art/props/scenery.tres`. The 15 props use a 32-pixel grid. Each tree, fence and lantern is one selectable tile with collision at its base. Bushes, tall grass and cattails are passable. The tile's `prop` custom data gives its name. Each individual PNG is aligned to its bottom center.

The playable field uses its own terrain masks, reflections, footprints and reactive foliage. The sample offers the artwork and collision shapes for building new maps. Painting a tile alone does not add these gameplay effects.

Copyright © 2026 Funnan Software. See LICENSE for the PolyForm Noncommercial License 1.0.0.
