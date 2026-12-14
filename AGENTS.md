# AGENTS.md

Godot 4.8 2D platformer prototype ("Toky"). There are no tests, CI, build, or lint/format tooling — the only validation is running the project.

## Engine

- On this machine Godot 4.8 stable is at `E:\Game\Godot_v4.8-stable_win64_console.exe` and is **not on `PATH`**. Use the `_console` build so stdout/errors are visible.
- Run the game: `& 'E:\Game\Godot_v4.8-stable_win64_console.exe' --path .`
- Open the editor: `& 'E:\Game\Godot_v4.8-stable_win64.exe' -e --path .`
- Quick parse/import check (exit code 0 = clean): `& 'E:\Game\Godot_v4.8-stable_win64_console.exe' --headless --path . --quit`

## Layout

- `scenes/main.tscn` — main scene; ground body `sol` plus the player instance. `project.godot` points at it by UID, not path.
- `scenes/player.tscn` — `CharacterBody2D` with 16x32 collision and a `ColorRect` visual.
- `scripts/player.gd` — gravity, jump, horizontal movement.
- `assets/sprites/` exists but is empty; all visuals are currently `ColorRect` nodes, not sprites.

## Gotchas

- Do not hand-edit resource references. Scenes/scripts have UIDs (`uid://...`, `*.gd.uid`) and `project.godot`/`.tscn` files reference those; move or rename assets with the editor, and keep the `.uid` files.
- `.godot/` is generated and gitignored. Never edit it; delete it to clear stale import/UID errors.
- No custom input actions are defined: movement reuses built-in `ui_left`/`ui_right`, jump uses `ui_accept`. Add gameplay actions under `[input]` in `project.godot` if you need them.
- GDScript style here: tabs for indentation, static typing on params/returns (`func _physics_process(delta: float) -> void`), `UPPER_CASE` constants.
- Rendering is GL Compatibility with the `d3d12` driver on Windows and nearest-neighbour texture filtering; keep pixel art crisp and don't change the renderer casually.
- Viewport is 640 wide with a 360x360 window override, `stretch/mode="viewport"`, `aspect="expand"`. Existing level geometry assumes ~640px width (ground at y=350).
