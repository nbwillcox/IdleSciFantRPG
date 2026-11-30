extends SceneTree
## Screenshots of the Gear and Upgrades screens in the approved concepts' states
## (tests/fixtures/concept_fixtures.gd), for visual checks. Saving is off; the sim is stopped.
##
## Usage: <godot> --path . --resolution 1920x1080 -s res://tools/capture_menus.gd --
##   --panel=Gear|Recruit --out=<png> [--css=390x844] [--unit=N] [--filter=N] [--confirm=junk|artifacts|one]
##   [--empty] [--full] [--details] [--artifacts=N] [--protect=N] [--journal] [--scroll=PX] [--wait=N]
## --artifacts puts N artifacts in the bag, each with the next effect in the catalog (and noted in
## the journal); --protect marks the first N bag pieces protected; --confirm=one opens the
## one-piece sale dialog for the first bag piece; --journal opens the artifact journal.
## --css simulates a phone of that CSS size (the mobile layout); without it the window is used.

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FIXTURES: String = "res://tests/fixtures/concept_fixtures.gd"

var _args: Dictionary = {}
var _frames: int = 0
var _wait: int = 20
var _panel: Control


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var cut := arg.trim_prefix("--")
		_args[cut.get_slice("=", 0)] = cut.get_slice("=", 1) if cut.contains("=") else "1"
	_wait = int(_args.get("wait", "20"))
	_setup.call_deferred()


func _setup() -> void:
	root.get_node("SaveService").set("enabled", false)
	var settings := root.get_node("Settings")
	settings.set("persist", false)
	settings.call("reset_to_defaults")
	root.get_node("UiTheme").call("apply")
	if _args.has("css"):
		var css := Vector2(float(str(_args["css"]).get_slice("x", 0)), float(str(_args["css"]).get_slice("x", 1)))
		root.get_node("Layout").call("simulate", css, true)
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	root.add_child(view)
	var game := root.get_node("Game")
	game.call("stop")
	var data := root.get_node("Data")
	var catalog: Catalog = data.get("catalog")
	var b: BalanceConfig = data.get("balance")
	var fixtures: GDScript = load(FIXTURES)
	var which := str(_args.get("panel", "Gear"))
	var state: GameState = fixtures.call("gear_state" if which == "Gear" else "upgrades_state", catalog, b)
	if _args.has("empty"):
		state.inventory.items.clear()
	if _args.has("full"):
		var rng := RandomNumberGenerator.new()
		while state.inventory.items.size() < b.inventory_max:
			state.inventory.items.append(LootRoller.make_item(catalog.gear[0], catalog.rarity(1), 5, state.next_item_uid, rng, b))
			state.next_item_uid += 1
	if _args.has("artifacts"):
		# N artifacts (one gear base each in turn) at the front of the bag.
		var rng := RandomNumberGenerator.new()
		var glowing: RarityDef = catalog.rarity(catalog.rarities.size())
		for i: int in int(_args["artifacts"]):
			var item := LootRoller.make_item(catalog.gear[i % catalog.gear.size()], glowing, 30, state.next_item_uid, rng, b)
			if not catalog.artifact_effects.is_empty():
				item.effect = catalog.artifact_effects[(i + 1) % catalog.artifact_effects.size()].id
			Artifacts.note_found(state, item)
			state.next_item_uid += 1
			state.inventory.items.insert(0, item)
	for i: int in mini(int(_args.get("protect", "0")), state.inventory.items.size()):
		state.inventory.items[i].protected = true
	game.set("state", state)
	game.set("loop", StageLoop.new(b, catalog, state))
	root.get_node("Events").get("state_changed").emit()
	_panel = view.get_node("Overlays/" + which)
	_panel.call("open")
	if _args.has("unit"):
		_panel.call("select_unit", int(_args["unit"]))
	if _args.has("filter"):
		_panel.call("set_filter", int(_args["filter"]))
	if _args.has("details"):
		(_panel.get("_details_toggle") as Button).button_pressed = true
	if _args.get("confirm", "") == "one":
		(_panel.call("confirm_panel") as Object).call("open_for_piece", state.inventory.items[0].uid)
	elif _args.has("confirm"):
		var button: Button = _panel.call("sell_junk_button" if _args["confirm"] == "junk" else "sell_artifacts_button")
		button.pressed.emit()
	if _args.has("journal"):
		(_panel.call("journal_button") as Button).pressed.emit()
	process_frame.connect(_tick)


func _tick() -> void:
	_frames += 1
	if _frames == _wait - 5 and _args.has("scroll"):
		(_panel.get("_scroll") as ScrollContainer).scroll_vertical = int(_args["scroll"])
	if _frames < _wait:
		return
	var image := root.get_texture().get_image()
	var out := str(_args.get("out", "user://capture.png"))
	image.save_png(out)
	print("saved ", out, " ", image.get_size())
	quit()
