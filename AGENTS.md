# Survive: notes for coding agents

Survive is a top-down, pixel-art 2D survival crafting game made in Godot by Funnan Software. Players clear and rebuild a city for returning residents. It targets Windows, macOS, Linux, Steam Deck and the web, with a self-hosted multiplayer server. `README.md` covers builds and packaging in more depth.

## Engine and project layout

- Use Godot 4.7.2, standard edition (GDScript, not .NET). CI, both dev containers and the export templates all use this version. Don't use APIs from other versions.
- There is no game project yet. Until a `project.godot` exists at the repository root, `tools/ci.py` copies `tests/ci_fixture/` into a temporary folder and builds that instead. Adding a root `project.godot` switches every command to the game.
- The game project must keep the settings the fixture demonstrates:
  - the Compatibility renderer (`gl_compatibility`), which the web export needs
  - `textures/vram_compression/import_etc2_astc=true`, which universal macOS exports need
- `export_presets.cfg` defines the Linux, Windows Desktop, macOS, Web and Linux Dedicated Server presets that `tools/ci.py` uses by name. Keep those names.
- `tools/` and `tests/ci_fixture/` contain a `.gdignore` so Godot skips them.

## Commands

Godot must be on `PATH`, or `GODOT_EXE` must point to the editor binary.

```sh
python3 tools/ci.py test                 # import, start the main scene, run Python tests and tests/run.gd
python3 tools/ci.py package <target>     # target: linux | windows | macos | web | steam
python3 -m unittest discover -s tests -p "test_*.py"   # Python tests only, no Godot needed
```

- Packages are written to `dist/<target>/`.
- Godot can print `ERROR:` lines and still exit with status 0. `tools/ci.py` treats any `ERROR:` line as a failure, so don't bypass it with a bare `godot` command when checking work.
- Each target has a workflow in `.github/workflows/`, and all of them call `package.yml`. `.github/actions/setup-godot/install.py` installs the engine for CI and for the dev containers.

## Agent skills

`.agents/skills/` holds two Godot genre skills, `godot-genre-survival` and `godot-genre-simulation`. `.claude/skills/` links to them so Claude Code finds them too.

- They come from Game Dev Agentic Skills under the LGPL-3.0 (see `NOTICE`). Edit them only in `.agents/skills/`, and keep the attribution in `NOTICE` accurate.
- Some of their advice is for 3D games, such as `MultiMeshInstance3D` and chunk streaming. This game is 2D, so use the 2D equivalents, such as `MultiMeshInstance2D` and `TileMapLayer`.

## Licensing

- Funnan Software's own files use the PolyForm Noncommercial License 1.0.0 (`LICENSE`).
- Don't add third-party code or assets without recording their license in `NOTICE` and `third-party/`. Every package includes `LICENSE`, `NOTICE` and `third-party/Godot-COPYRIGHT.txt`.
- Never commit `export_credentials.cfg` or signing material.
