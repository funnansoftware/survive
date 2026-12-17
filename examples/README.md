# Survive field art

Open `Godot/project.godot` from the field kit in Godot 4.8 and run it with F5. In the Survive repository, open `examples/field_sample.tscn` and use F6. The sample is an editable map with a breathing, blinking traveller. It has no dependency on the game's scripts.

The traveller, stealth, Fighter, boar and wolf animation sheets are in `Godot/art/actors`. The kit also includes atlases under `Godot/art` and separate PNGs for static items, icons, props and terrain in `Individual`. To use the editor resources in another project, copy the subfolders of `art` into the destination's `res://art/` and keep their names. Set texture filtering to Nearest for crisp pixels.

## Traveller

Assign `art/actors/traveller.tres` to an AnimatedSprite2D. Keep it centered and set Offset to (0, −18) to put the origin between the boots. Play `idle_front`, `walk_right` or another named clip. A full stride covers 32 pixels.

The sheet uses 40 × 36 cells. From top to bottom the rows face front, right, back and left. Each row contains four idle poses, eight walking frames and eleven gathering frames. SpriteFrames repeats idle poses to time the breaths and blink.

Play `gather_front`, `gather_right`, `gather_back` or `gather_left` once to crouch, pick up an item and stand. The clip lasts 0.55 seconds at 20 fps. The hand closes on frame 6 (counting from zero), about 55% of the way through.

For stealth, load `art/actors/stealth.png` in a centered Sprite2D with **Hframes** 12, **Vframes** 4 and **Offset** (0, −18). It uses the same 40 × 36 cells and direction order. Columns 0–3 show the crouched idle poses. Hold them for 18, 17, 22 and 3 ticks at 20 ticks per second. Columns 4–11 form a sneaking stride over 32 pixels.

## Fighter and wildlife

To preview a sheet in a centered Sprite2D, set **Hframes**, **Vframes** and **Offset** as shown. The offsets keep the character's feet on the same ground line as the traveller's boots.

| Texture | Cell size | Hframes | Vframes | Offset |
| --- | --- | --- | --- | --- |
| `art/actors/fighter.png` | 72 × 64 | 33 | 4 | (0, −12) |
| `art/actors/boar.png` | 48 × 32 | 8 | 7 | (0, −16) |
| `art/actors/silver_wolf.png`, `art/actors/dusk_wolf.png` | 56 × 40 | 8 | 8 | (0, −20) |

The Fighter faces front, right, back and left in the same row order as the traveller. Counting from zero, columns 0–3 show guard, 4–13 attack, 14–18 hurt, 19–26 heal and 27–32 down. The foot anchor is (36, 44) within each cell.

The boar faces right. Enable **Flip H** to face left. From top to bottom the rows show idle, walk, attack, hurt, down, sleep and sniff. Each row contains eight frames. One walk cycle covers 24 pixels. The foot anchor is (24, 32).

Both wolves use the same row order and stride as the boar, with an eighth row for howling. The anchor is (28, 40). Flip horizontally to face left.

## Field supplies

The cells in `art/forage/items.png` are 24 × 24 pixels. From left to right the columns show a stick, a stone, mushrooms, berries and cattails. The top row holds the pack icons, with a backpack and hammer in the last two cells. The second row shows each item in the field and the third shows what remains after gathering. Align both field rows at the bottom center. Use `art/forage/broken_rail.png` for the damaged fence.

The six columns of `art/forage/hunt.png` contain raw meat, hide, bone, roast, stew and a hide cloak. The top row contains 24 × 24 pack icons. The second row starts at y = 24 and uses 16 × 16 cells for floating pickups. The field kit also includes each icon separately under `Individual/forage` and `Individual/ui`.

## Interface

Use `art/ui/supplies.png` for the small icons. The seven 16 × 16 cells follow the same order as the pack icons. Each has its own outline and shading at this size. Draw both sets at native size on whole pixels.

The top row of `art/ui/settings.png` starts with a 24 × 24 gear followed by three 16 × 16 icons for master volume, rain and sound effects. Each icon is also available in `Individual/ui`.

The two 24 × 24 cells in `art/ui/sneak.png` show an open eye for normal movement and a crossed eye while sneaking. The separate icons are `Individual/ui/sneak_off.png` and `Individual/ui/sneak_on.png`.

The 24 × 24 portrait in `art/ui/fighter.png` starts at (0, 0). Starting at (24, 0), seven 16 × 16 cells show the attack, heart, feather, hourglass, boot, tracks and d20 icons. The individual files in `Individual/ui` share the `fighter_` prefix.

The initiative row uses the large Fighter portrait above and `art/ui/initiative.png`. This second sheet holds the large boar at (0, 0), then the 18 × 18 boar and Fighter at (24, 0) and (42, 0). The 12 × 8 turn arrow starts at (60, 0) and the matching health bar ornament at (60, 8). Flip the ornament horizontally for the right end of the bar. The wolf portraits in `art/ui/wolves.png` have a 24 × 24 face at x = 0 and an 18 × 18 face at x = 24. Silver begins at y = 0 and Dusk at y = 24.

Use `art/ui/dice.png` for overhead rolls. The d20, d10, d8 and d6 each occupy one row of twelve 26 × 26 cells. Play columns 0–10 for 0.4 seconds, then hold column 11 and draw the natural result in the center with `field.fnt`.

The five rows of `art/ui/frames.png` and `art/ui/vines.png` are Briar, Dusk, Ember, Birch and Field. Choose a matching row from each sheet. The five 32 × 32 frame tiles in each row are the panel, button, pocket, selected pocket and close button. Use each as a nine-patch with 6-pixel margins and **Tile** on both axes. Keep `field.fnt` and `field.png` together and draw the font at size 11. Use dark panel text for Birch and light text on all buttons and pockets.

Each row of vines is 264 pixels high. Center the transparent overlays on their panels at native size. Separate PNGs for each theme are in `Individual/ui`.

| Overlay | Origin within row | Sprite size | Panel size |
| --- | --- | --- | --- |
| Pack | 0, 0 | 244 × 264 | 216 × 236 |
| Task | 244, 0 | 126 × 55 | 110 × 39 |
| Action | 244, 56 | 105 × 50 | 89 × 34 |
| Optional button border | 244, 108 | 47 × 47 | 31 × 31 |
| Notice ends | 292, 108 and 324, 108 | 32 × 42 each | First and last 16 × 26 of the notice |

## Terrain

The four TileMapLayers share `art/tiles/terrain.tres`. For a solid base, fill Grass with any of the first eight tiles in the top row. Select Dirt, Mud or Water and paint the corresponding terrain with **Terrains → Connect**. Keep one material on each layer so the edges show the ground beneath.

The 32 × 32 tiles use terrain set 0. Grass, dirt, mud and water have IDs 0 through 3. Each material has 47 edge and corner arrangements plus 17 variants. The last two numbers in an individual tile's filename are its zero-based atlas column and row.

## Scenery

Select Objects → Scenery to paint from `art/props/scenery.tres`. The 20 props use a 32-pixel grid. Each tree, fence and lantern is one selectable tile with collision at its base. Bushes, tall grass, cattails and fallen leaves are passable. The tile's `prop` custom data gives its name. Each individual PNG is aligned to its bottom center.

The east road includes four more trees in `art/grove` and a sign, bridge and beacon in `art/props`. Align the 128 × 128 firs and willows, the sign and the beacon at the bottom center. Use two horizontal frames for the beacon (unlit, then glowing). The game draws the flames separately. Center the bridge on the crossing and use two vertical frames (repaired, then broken). Each state is also available in `Individual/scenery`.

The four trees occupy the top of the atlas. The fourth has an open crown with exposed branches. Below it, `leaves1` through `leaves4` progress from a few scattered leaves to a small pile. Paint them on a separate layer below the trees to place leaves and roots in the same cell.

The playable field uses its own terrain masks, reflections, footprints and reactive foliage. The sample offers the artwork and collision shapes for building new maps. Painting a tile alone does not add these gameplay effects.

Copyright © 2026 Funnan Software. See LICENSE for the PolyForm Noncommercial License 1.0.0.
