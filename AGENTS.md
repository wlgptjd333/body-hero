# Body Hero — Agent Rules

Godot 4.6 + GDScript 2.0 webcam boxing game. Recognition runs in a separate Python process.

Start with `docs/project-structure.md` (where things are) and `CONTEXT.md` (game terms).

## Conventions

* In-game UI text is Korean. Say what the player sees, not internal names.
* Colours and font sizes live in `autoload/ui_theme.gd`; screens only pick a `theme_type_variation`.
* Numbers for balance live in `state/balance.gd` and `fight/stages/*.tres`.
* `fight/match_state.gd` holds fight rules and knows no nodes. Keep it that way so it stays testable.

## Change together

* **UDP packet:** `tools/game_link.py`, `webcam/packet_reader.gd`, `docs/udp-protocol.md`, and both test suites. Raise the version number in both when old and new cannot understand each other.
* **`POSE_POINTS` in `tools/webcam_bridge.py`** and `BONES` / `hand()` in `webcam/`.
* **Punch power levels:** `WEAK_BELOW` / `STRONG_ABOVE` in `state/balance.gd` assume `PowerMeter` in `tools/arm_motion.py` sends 1.0 for the player's usual speed.
* **Attack kinds:** `MOVES` in `fight/enemy.gd` and `moves` in `fight/stages/*.tres`.
* **Sensitivity names:** `tools/action_decider.py` and `autoload/settings.gd`.
* **Save keys** in `state/*.gd` (`user://body_hero_stats.cfg`): players' files must keep loading. `test_old_save_file_is_kept` guards this.

## Verify in Godot

* Godot 4.6 API, AutoLoad registration, `extends` at the top of every script
* `remove_child` before `add_child` when moving a node
* No direct `theme_override_*` assignment from scripts (`add_theme_*_override`)
* Never invent `uid://` values; leave the uid out and Godot adds it
* More: `docs/godot-gotchas.md`

## Tests

```bash
godot --headless -s addons/gut/gut_cmdln.gd
python -m unittest discover tests/python
```

* `tests/unit/` rules and saved state, `tests/integration/` the real fight scene fed by keyboard and UDP, `tests/python/` the recognition side.
* First run in a fresh clone: `godot --headless --import`.
* GUT files start with `test_` and use `extends GutTest`. Tests must not touch the player's save, settings, or webcam (see `before_all` in `test_fight.gd`).
* Before fixing a bug, write a test that fails.
