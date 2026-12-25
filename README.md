# Survive

Survive is a top-down, pixel-art survival crafting game from Funnan Software. Players will clear and rebuild a city for returning residents. The intended targets are Windows, macOS, Linux, Steam Deck, Android, and the web, with a self-hosted multiplayer server.

Choose **Play solo** for offline play or **Join** to connect to a server. On desktop, **Host** opens your local game on TCP port 17850. Joining currently gives you a view of the field with the server's day, time and lighting. Networked characters are coming in [#11](https://github.com/funnansoftware/survive/issues/11).

Use the D-pad or left stick to move through the menu, **A** to choose and **B** to go back. The keyboard equivalents are the arrow keys, Enter and Esc. You can also click or tap. See [multiplayer controls and server setup](docs/networking.md) for connection details.

## Rainy field

The first playable scene is an exploration prototype. Walk east from the crossroads to see the traveller reflected in the large puddle. Rain and boots make separate rings. Head southwest from the crossroads, then west across the damp wheel ruts. The clay holds alternating boot prints for up to 24 seconds. Boots track mud for four more steps or until rinsed in clear water. Walk north from the mud to brush through cattails and tall grass. Blades part around you in the middle of a clump. Grazing an edge shifts only the nearby stems. The camera eases to a stop at the map edges.

- Drag anywhere on the screen with a finger or mouse. Release to stop.
- Use WASD, arrow keys, a controller’s left stick or D-pad.
- Tap the gear at the top right for settings or the backpack at the bottom right for inventory.

**Master**, **Ambience** and **Sound effects** each start at 50%. Master scales both channels. Ambience controls the rain, woodland birds and frogs. It keeps the previous Rain setting. Sound effects include footsteps, splashes, gathering and repairs. Set Master to 0% to silence the game or press M to toggle mute.

On touchscreens, choose **Left** under **Handedness** to move the gear and backpack to the left and the joystick and task to the right. Choose **Right** to restore the default layout. Volume levels and handedness are saved on the device.

Look for the open, olive-colored trees beside the fences. Fallen leaves collect around their roots and trail onto the road. The trees fade just around the traveller when you pass behind them.

The field spans 2960 × 900 world pixels. The camera uses a 480 × 270 landscape view or 270 × 480 portrait view, expanding to fill the available aspect ratio. `art/field/water.png` is the shared mask for splashes, ripples and reflections. The matching `mud.png` and `meadow.png` control boot impressions and plant placement. Original artwork and audio are included. The optional Python generators under `tools/art` describe their dependencies. They are not needed to play.

## Rebuilding the homestead

Head north from the Rainfield crossroads. A house on the trail map marks the ruins. You can start at any time, even before mending the west fence. Approach the south entrance and tap **Build**, press E or use controller A to see the next repair and its cost. Confirm to spend supplies. Cancel, Android Back, Esc or controller B leaves everything as it was.

| Step | Supplies | Result |
| --- | --- | --- |
| Foundation | 2 stones | A level plank floor |
| Timber walls | 3 timber | Solid walls with an opening on the south side |
| Front door | 1 timber | A door that opens as you approach |
| Roof | 2 timber and 3 cattails | A dry interior with quieter rain |
| Storage chest | 2 timber | Eight more slots for supplies at home |
| Bed | 1 timber and 2 cattails | Short and Long Rests without a campfire |

Choose **Swap** before placing the chest to switch sides. The keyboard shortcuts are R or the left/right arrows. On a controller, use X or the D-pad. The bed takes the other side. Walk through the front door to see inside.

Stand beside the chest and use **Chest**, E or controller A. Select a stack in either grid and confirm **Store** or **Take**. R or either shoulder button switches grids. Storing gear unequips it. If the entire stack will not fit, it stays in its original slot. Use **Rest** by the bed for the same healing, food costs, safety checks and cooldowns as at camp. Cooking still needs a fire.

Each completed stage, the furniture layout and the chest contents are saved. On older saves, any fire that overlaps the new building site moves to nearby dry ground. Collect any loose supplies in the ruins before laying the foundation.

## The east road

Tap the clock, press **T** or click the right stick to check your position on the trail map. Follow the road east from Rainfield through the firs in **Mosswood** to the willows of **Lantern Fen**. You can explore before repairing the west fence. Bring an axe or gather a stick, a stone and a cattail along the route to craft one.

Use **two timber** at either edge of the gap in the wooden crossing. Tap the field, press E or press A on a controller to mend it. You can also wade through the fen. Water halves your speed and soft mud slows you by 30%. The deck keeps your boots dry.

Once the crossing is safe, continue east and light the beacon with the same action. It becomes a permanent place to rest and cook. The crossing and the beacon are saved along with your old campsite and inventory.

## Gathering and the field pack

A gold arrow marks the nearest item in reach. Tap anywhere in the field to gather it, even with a second finger while steering. Dragging and releasing only moves the traveller.

Pick up the stick by your boots, then follow the road west for more. Gather cattails along the banks. Take **three sticks and two cattails** to the gap in the fence by the west sign. Stand just above or below the gap and use the same action to mend it. The repair uses those supplies and closes the gap. Tap the task for a hint.

The pack holds eight stacks of up to four items each. You can also collect stones, mushrooms and berries. Put down a stack to free a slot and pick it up again later. The icon and quantity rise and fade at the pickup location. The pack, dropped stacks and repairs persist when you reopen the game.

Use the **Color** row in the pack to try Briar, Dusk, Ember, Birch or Field. The frames, lettering and thorny vines change together. The game remembers your palette on this device. Keyboard and controller shortcuts also work with the pack closed.

| Action | Touch or mouse | Keyboard | Controller |
| --- | --- | --- | --- |
| Gather, chop, pick up or mend | Tap or click anywhere in the field | E or Space | A |
| Toggle trail map | Tap the clock or compass to open | T | Press the right stick |
| Toggle Sneak | Tap the eye above the backpack | Shift | Press the left stick |
| Engage a nearby animal | Tap the animal | Q | X |
| Open the pack | Tap the backpack | I or Tab | Y |
| Switch between Pack and Craft | Tap the tab | R | Y while open |
| Craft, eat or switch equipment | Tap the action in the pack | E, Enter or Space | A |
| Select a slot | Tap the slot | WASD or arrows | D-pad |
| Put down a stack | Tap Put down | Q | X |
| Change palette | Tap a color at the bottom of the pack | C | Left or right shoulder |
| Close the pack | Tap × or outside the pack, or use Android Back | Esc, I or Tab | B |
| Open settings | Tap the gear | Esc | Start |
| Adjust volume | Tap or drag a slider | Up/down to select, left/right to adjust | D-pad |
| Close settings | Tap × or outside the panel, or use Android Back | Esc | B or Start |

### Crafting and woodcutting

Pick up the stick at spawn, walk southeast to the stone on the lower bank of the large puddle, then cross the water to the cattails. Open the backpack, choose **Craft**, then **Craft & equip**. The stone axe uses one stick, one stone and one cattail. The pack can hold one axe. A full pack can still craft if using up an ingredient frees a slot.

Find the open tree by the fence northeast of the puddle. When the axe icon appears at a trunk, tap anywhere in the field to start chopping. Moving stops the sequence after the current swing. You can come back and finish later. The Fighter's Strength and Woodcutting proficiency give six points of progress per hit. Sparse trees take two hits and yield two timber. Full trees take three hits and yield three. Stumps are walkable, and the cleared space opens up sight and movement in combat. Cuts and stumps carry over between sessions.

Timber goes straight into the pack when the tree lands. If the full yield won't fit, pick it up by the stump later. At the west fence, one timber replaces the three sticks when available. You still need two cattails.

Select the axe in **Pack** to switch between it and the Fighter's sword before combat. Dropping it also restores the sword. The sword deals 1d8 + 3 and applies Sap. The stone axe deals 1d6 + 3 and applies Vex, granting Advantage on the next attack against that foe through the end of your next turn. The character sheet follows the equipped weapon. Woodcutting proficiency, the recipe and harvesting are specific to Survive.

## Building a campfire

Gather **two stones and two timber**. One sparse tree yields enough timber. After making the axe, look for a stone on the path northwest of the large puddle and another southeast of the sparse tree by the fence.

Open **Pack → Craft → Campfire → Choose site**. Tap or drag to position the preview on dry, open ground near the Fighter. Green corners mark a valid spot. Red corners and a hint explain why a spot is blocked. Only **Build** spends the materials. The ring blocks movement without providing cover. Fires stay lit in the rain. The crackling follows the Sound effects slider and fades as you walk away.

Approach a fire and tap it or **Camp**, then choose **Rest** or **Cook**. The normal interaction also works when the fire is the closest target. Finish combat and move out of range of living animals before resting or cooking.

- **Short Rest** passes one game hour and restores one use of Second Wind. Uncheck **Spend Hit Die** to save your die for later. When injured, you can spend it to heal 1d10 plus Constitution (+2). The result appears over the Fighter.
- **Long Rest** passes eight game hours and restores all HP, Hit Dice and Second Wind uses. After waking, 16 game hours must pass before another Long Rest. Each minute of exploration counts as an hour. Menus, combat and time outside the game do not advance this timer. The rest screen shows the remaining game time.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Choose recipe in Craft | Left / Right | D-pad left / right |
| Move the site preview | WASD or arrows | D-pad |
| Switch between Rest and Cook | R or Left / Right | Left or right shoulder |
| Select rest, Hit Die option or meal | Up / Down | D-pad up / down |
| Choose, build, interact or confirm | E or Space | A |
| Cancel | Esc | B |

## Hunting and food

After combat, walk up to a fallen animal. Tap the body or its floating icon, press E or use controller A. The boar yields two portions of raw meat, one hide and one bone. Each wolf yields one of each. The Fighter takes what fits in the pack. Any leftovers stay on the animal until you return.

Use **Pack → Craft → Hide cloak** with one hide, one bone and one cattail. The cloak adds 1 AC while worn. You can put it on or take it off in the pack without changing your weapon.

Choose **Camp → Cook** to make a meal. Cooking puts the meal in your pack. Select a portion and choose **Eat** anywhere outside combat. Berry and mushroom patches grow back at 06:00 each day unless a fire covers the patch.

| Food | Ingredients | Hours restored |
| --- | --- | --- |
| Berries | Pick in the field | 4 |
| Roast | 1 raw meat | 12 |
| Stew | 1 raw meat and 1 mushroom | 18 |

Each drumstick below the Fighter portrait represents six game hours. You start with 12 hours of food and can store up to 24 hours on the meter. At six hours the Fighter gets hungry. Both exploration and resting consume food.

These are Survive's house rules. An empty meter causes one level of exhaustion. Another 12 consecutive hours without food bring it to the maximum of two. Each level subtracts 2 from the Fighter's d20 tests and 5 feet from movement speed. Eating stops the buildup. Finish a Long Rest with food left on the meter to remove one level.

### Continuing a game

The game automatically resumes the field on this device. The save includes the day and time, the Fighter's position, health, food, exhaustion, equipment and pack, changes to plants and trees, dropped supplies, the fence, placed fires and each animal's position, health, current activity and remaining loot. Closing mid-fight returns to the most recent completed decision, with the same participants, target, initiative, remaining movement, actions and dice state. An interrupted animation may roll back to the preceding checkpoint.

Two alternating local checkpoints (`user://field.sav` and `user://field.sav.bak`) keep the previous state available if the latest write is interrupted. Progress is local to the app installation or browser profile. On the web, allow site storage. In **Settings**, choose **New game** (N or controller Y) and confirm **Erase and restart** to reset the field and Fighter. Volume, handedness and palette are preserved.

## The Fighter and the west fence

Tap the framed portrait on the left to inspect your level 1 Fighter. At full health the Fighter appears against a shaded gold backdrop. A translucent red tint rises from the bottom as you take damage and recedes as you heal. Current and maximum HP appear over the tint at the bottom of the portrait. The portrait stays on the left in either handedness mode. On narrow screens it moves above the combat grid so every tile stays accessible.

**Fighter** shows ability scores and modifiers above the attack, damage and initiative rolls. Hover over an ability or tap it to see its full name and saving throw bonus. Trained saves include proficiency. Move the pointer away or tap the ability again to dismiss the tooltip. Up and down on the keyboard or D-pad cycle through the abilities and back to the summary.

**Skills** shows all 18 skill bonuses, with trained skills highlighted.

**Features** shows remaining Second Wind uses, the Defense fighting style, the active weapon mastery, weapon and tool proficiencies, armor training and trained saves. Use **Wind** on the combat bar to heal.

**Guide** has quick controls and the SRD credit.

### Wildlife

The wild boar forages west of the crossroads and sleeps between patrols at night. Head east past the large puddle to find Silver Wolf and Dusk Wolf. They roam and nap separately by day. From 19:00 until 06:00 they hunt together, move faster and hear farther. The pack comes closer to the crossroads on its night route.

A sleeping animal shows a small **Z**. Footsteps, splashes and chopping can draw animals to the place they heard the sound. A **?** means an animal is investigating. Sneaking quiets dry steps and reduces splash noise. Use the time while the animal searches to move away.

### Daylight and sneaking

A fresh field starts at 14:00 on Day 1. Saves from before the clock was introduced also start at that time. The clock advances one game minute per second of exploration. Dawn lasts from 05:00 to 07:00 and dusk from 18:00 to 20:00. The rest menu previews your wake time. If you close the game during the rest animation, you wake up with the rest completed.

Tap the eye above the backpack to crouch and move at 55% speed. The clock shows the cover at your feet and the difficulty if detected there. The colored areas show where each awake animal can detect you. Trunks, posts and fence rails block sight.

| Sneak overlay | Check | Where it applies |
| --- | --- | --- |
| Red | DC 15 | Open daylight and the bright centers of campfires and lanterns |
| Amber | DC 10 | Moving tree shade, tall grass, cattails, twilight and the fringes of lights |
| Blue | DC 9 boar, DC 11 wolf | Hearing in darkness extends 32 pixels for the boar and 44 for wolves, rising to 72 for wolves at night |

Beyond the blue circles, darkness hides you from sight. Stepping into light can reveal you. Chopping a tree or harvesting reeds removes their cover. Multiple sources of cover give the same benefit as one.

Entering a colored area while sneaking rolls Dexterity (Stealth), 1d20 + 4 before exhaustion penalties. Observers alerted by the same step share that roll. Each remembers it until you leave its detection area. A total of 12 keeps you hidden in amber, but crossing into red alerts the boar. A fresh approach gives you a new roll. Walking or standing up in a colored area triggers combat. Tap a nearby animal to engage voluntarily.

Survive adapts the SRD's reduced sight-based Perception in dim light and moderate foliage to its automatic crossing check. The colored areas, difficulty thresholds and hearing radius are game rules.

Dice tumble above the character making the roll. Each face shows the natural roll before modifiers. Each participant rolls initiative. With Advantage or Disadvantage, the game dims the discarded d20. A hit also shows the damage dice, including extra dice for a charge or critical hit. Second Wind shows the d10 even if the Fighter needs fewer hit points than the roll grants.

### Taking a turn

On tall screens the camera frames the fight in the lower part of the display. The action buttons stay at the bottom. Initiative and health sit above the grid at a consistent distance from the buttons, moving up with the grid if the camera reaches the edge of the field.

Read the portraits above the grid from left to right for initiative order. Unaware animals stay out. At the end of your turn a nearby wolf can howl for its packmate. Animals that notice you or hear a strike can join with their own roll. A newcomer whose turn has passed waits for the next round. The larger portrait with the gold arrow shows whose turn it is. Reactions leave the arrow in place.

The camera centers on each combatant at the start of their turn and follows them as they move. Tap any initiative portrait to look at another combatant, even during movement or a dice roll. On your turn, tap an empty area outside the grid to see the whole battlefield. To open the character sheet, tap the Fighter portrait on the left.

The same translucent red tint rises from the bottom of each portrait as that combatant takes damage and recedes as they heal. The bar shows the selected enemy on your turn and the acting enemy on its turn. Red brackets mark the target portrait.

The action bar shows the round, remaining movement and a hint. During a roll, the result takes the place of that text.

- Tap a blue tile to move 5 feet per square. Amber mud costs 10 feet to enter. Trunks and the fence block routes. Corners cannot be cut diagonally.
- Tap another enemy or its portrait to select it for free. Tap the selected enemy or **Attack** to approach and strike if you have enough movement. A hit applies the equipped weapon's mastery. **Dodge** or **Flee** also spends your action. Each enemy can make its own opportunity attack when you move out of reach. Confirm that move a second time.
- **Wind** uses a bonus action and one of two Second Wind uses. Heal up to 1d10 + 1 HP, then take your regular action if you still have it.
- **End turn** lets enemies act in initiative order. The boar's straight 20-foot charge can knock you prone. You automatically spend half your speed getting up on your turn. At 6 HP or fewer, the boar gains Advantage on attacks. The roll display shows the chosen d20, modifier, total and result. “adv” and “dis” mark Advantage and Disadvantage.
- These wolves have 7 HP, AC 12 and a 40-foot speed. Pack Tactics gives a wolf Advantage when its packmate is also next to the Fighter. An animal with 1 or 2 HP tries to escape on its turn. The rest of the fight continues.
- **Flee** returns control where you stand. Leave each animal's detection area before it can spot you again. Animals keep their positions and wounds. If defeated, you recover at the crossroads with your pack. A fallen animal stays on the ground until fully harvested, even if you exit and return.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Character sheet | F | Back / Select |
| Switch tabs or highlight a choice | Left / Right | D-pad left / right |
| Enter movement grid, move cursor | Up, then arrows | D-pad up, then D-pad |
| Confirm or move | E or Enter | A |
| Return to action bar | Esc | B |
| Cycle targets | Tab | Left shoulder |
| Attack | Q | X |
| Second Wind | H | Y |
| End turn | Space | Right shoulder |

Number keys also select buttons from left to right. The encounter uses a subset of [SRD 5.2.1](third-party/SRD-5.2.1.txt). The sight cone and Stealth check, wolf statistics and behavior, automatic approach and standing, retreat and recovery are game-specific decisions. The deterministic dice, grid and turn logic in `rules/` can run without a scene. The field schedules animations and maps terrain to the board.

## Reusable field art

Open [the editable example](examples/field_sample.tscn) in Godot and press F6. The [field art guide](examples/README.md) covers the traveller's twelve animations, gatherable items, paintable scenery and terrain connections. The player and reflection share the same SpriteFrames resource. The original field keeps its full-resolution background and interaction masks.

To create `dist/Survive-Field-Kit.zip` with a standalone Godot sample, traveller, Fighter, boar and wolf sheets, and reusable scenery and terrain tiles, run these commands from the project root.

```sh
godot --headless --path . --import
godot --headless --path . --script tools/art/export_sprites.gd
```

The checked-in sheets are ready to use. To rebuild one, run its generator below and repeat the import before exporting. Regenerating overwrites edits to that sheet and its resource. Run `python3 tools/art/grove.py` with Pillow to redraw the trees and bushes, or `godot --headless --path . --script tools/art/leaves.gd` for the fallen leaves. Import these sprites before running the scenery generator. The terrain generator uses NumPy, Pillow and SciPy.

```sh
godot --headless --path . --script tools/art/traveller.gd
godot --headless --path . --script tools/art/woodcraft.gd
godot --headless --path . --script tools/art/homestead.gd
godot --headless --path . --script tools/art/fighter.gd
godot --headless --path . --script tools/art/initiative.gd
godot --headless --path . --script tools/art/boar.gd
godot --headless --path . --script tools/art/wolves.gd
godot --headless --path . --script tools/art/props.gd
godot --headless --path . --script tools/art/frames.gd
godot --headless --path . --script tools/art/vines.gd
godot --headless --path . --script tools/art/settings_icons.gd
python3 tools/art/dice.py  # NumPy and Pillow
python3 tools/art/forage.py
python3 tools/art/hunt.py           # Pillow
python3 tools/art/terrain.py
python3 tools/art/field.py           # Ground and masks for all three regions, including east_ground.py
python3 tools/art/east_trees.py      # Pillow
python3 tools/art/fen_props.py       # Pillow
python3 tools/art/east_audio.py      # NumPy and FFmpeg
python3 tools/art/encounter_audio.py
python3 tools/art/wolf_audio.py
python3 tools/art/woodcraft_audio.py
python3 tools/art/campfire_audio.py  # NumPy and FFmpeg
python3 tools/art/hunting_audio.py   # NumPy
```

## Build and test

Use Godot 4.8 (standard edition), matching export templates, and Python 3. Open `project.godot` in Godot and press F5, or run `godot --path .` from the repository root.

```sh
python3 tools/ci.py test
python3 tools/ci.py package web
```

With Godot on your PATH, these commands run with the editor window closed. You can also set `GODOT_EXE` to the editor executable. The test command imports the project, starts its main scene, and runs `tests/run.gd` when present. Packages appear in `dist/<target>/`.

| Package target | Artifact |
| --- | --- |
| `android` | Signed ARM64 preview APK for phones and ARM64 emulators. |
| `macos` | Universal macOS application in a ZIP. Public distribution outside Steam may also require Developer ID signing and notarization. |
| `windows` | Windows x86-64 executable and project data. |
| `linux` | Linux x86-64 executable with embedded project data. |
| `steam` | Separate folders for Windows, macOS, Linux/Steam Deck, and a Linux dedicated server, ready to map to SteamPipe depots. |
| `web` | WebAssembly game and assets with `index.html` at the ZIP root. Upload the ZIP to itch.io or serve its extracted contents over HTTPS. |

The workflows in `.github/workflows/` run on pushes to `main`, pull requests to `main`, and manual dispatch. Download the ZIPs from a completed Actions run. Store uploads and release signing are separate publishing steps.

The Steam archive includes preview-mode SteamPipe manifests in `steampipe/`. The client manifest maps three desktop depots, with Steam Deck using Linux. The second manifest targets a dedicated-server Tool app. Replace the placeholder app and depot IDs with your Steamworks IDs before previewing the mappings.

## Install an Android preview

Open [Android builds](https://github.com/funnansoftware/survive/actions/workflows/android.yml) while signed into GitHub. Select a successful run and download **survive-android** under **Artifacts**. Extract the ZIP, open `survive.apk` and follow the Android installer prompts.

The preview uses `com.funnansoftware.survive.preview` and the runner's debug signing key. Fresh runners generate different keys. If Android reports a signature conflict, uninstall the previous preview first. **Uninstalling deletes its local saves.** These builds are for testing only.

For a desktop editor, choose **Project → Setup Android Build** in Godot 4.8 to install the Android and Java SDKs. Install the Android debug template in the export template manager.

For a headless Linux build, set `JAVA_HOME` and `ANDROID_HOME`. CI uses JDK 21 and the Android SDK command-line tools in `cmdline-tools/latest`. Godot checks for the SDK platform and build tools even when Gradle is disabled.

```sh
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" platform-tools "platforms;android-36" "build-tools;36.1.0"
python3 tools/ci.py package android
```

Packaging verifies the signature and checks the native libraries for ARM64. For an x86-64 emulator, enable x86-64 on a separate Android preset and export it from the editor.

## Development containers

In VS Code, choose **Dev Containers: Reopen in Container** and select the Linux/web or SteamOS configuration. Both include the headless editor, export templates, and the Godot Tools extension. The SteamOS configuration uses Valve’s x86-64 Steam Linux Runtime SDK. Windows and macOS builds run on their native GitHub-hosted runners. Steam Deck controller behavior, text readability, and frame rate still need testing on hardware.

The installer downloads the editor for the host and fetches only the template files each job uses. For example, `python3 .github/actions/setup-godot/install.py --bin-dir ./build/bin --target linux web` installs the two release templates in the Linux/web image. Steam needs the Windows, universal macOS and Linux templates. The Linux template serves both the client and the dedicated server.

Godot publishes a single template archive. The installer requests byte ranges from the official mirror and verifies each compressed member against its pinned SHA-256 before unpacking. For a new engine release, verify the full standard `.tpz` against the official checksums once, then run `python3 tools/godot_template_pins.py /path/to/export_templates.tpz` and copy the printed ranges and digests into `install.py`.

### Images in GitHub Actions

Linux and web use the same `linux-amd64-<hash>` image in `ghcr.io/funnansoftware/survive-devcontainer`. SteamOS uses `steam-amd64-<hash>` in the same package. The Debian base for Linux and web comes from the Docker Official Images mirror on ECR Public. Android, macOS and Windows keep their native builds.

On a push or manual run on `main`, the reusable `devcontainer.yml` workflow checks GHCR for the matching tag. The tag includes a hash of the tracked Dockerfile, its `.dockerignore` and the entire `.github/actions/setup-godot/` directory copied into the image. A change to the game, tests or VS Code settings reuses the existing image. To refresh the base system, update the base reference in the Dockerfile.

The first job for each runtime builds and pushes a missing tag. The lookup and publish steps share a concurrency group so simultaneous Linux and web runs cannot both build it. Each packaging job waits for its image and pulls the exact digest returned by the publisher. It mounts the current checkout at `/work`. The web browser check still runs on the host.

Only the publisher needs `packages: write` on the automatic `GITHUB_TOKEN`. Packaging jobs use `packages: read`. Pull requests and manual runs on other branches use a matching image when available. If the tag is missing or inaccessible to a fork, the job builds a temporary image on its runner and never pushes it.

## Coding agents

`AGENTS.md` describes the project for coding agents. `CLAUDE.md` imports it for Claude Code. The survival and simulation skills are in `.agents/skills/`, where Codex finds them. `.claude/skills/` links to the same folders for Claude Code. On Windows, clone with `git clone -c core.symlinks=true` and turn on Developer Mode, or those links check out as plain text files. Both agents can use the Aseprite MCP server, which is configured in `.codex/config.toml` for Codex and `.mcp.json` for Claude Code. Claude Code asks before it starts a project MCP server.

These commands add the EL4CTEO Godot tools to a new Codex installation.

```sh
codex plugin marketplace add EL4CTEO/godot-skills
codex plugin add godot-agent-skills@godot-agent-skills
```

`.claude/settings.json` already enables these tools for Claude Code. Each clone still has to download them once. Run the two commands below in this order: the install fails with "not found in marketplace" until the marketplace has been added.

```sh
claude plugin marketplace add EL4CTEO/godot-skills
claude plugin install godot-agent-skills@godot-agent-skills --scope project
```

## License

Funnan Software’s original project files use the [PolyForm Noncommercial License 1.0.0](LICENSE). The bundled GDAS development skills and Godot runtime have their own license terms. Attribution and the locations of those licenses are in [NOTICE](NOTICE).
