extends SceneTree
## Effects showcase for visual and sound checks (ARCHITECTURE.md section 12): opens the battle
## scene with the sim stopped and plays scripted events one beat at a time (every hit spark,
## skill and status effect, a fall, a level-up, a summon, an enrage), then a boss fight and its
## fall, victory card, and fanfare. Saving is off and settings are defaults (screen shake on).
## Prints the frame each beat starts on.
##
## Usage: <godot> --path . --resolution 1920x1080 --fixed-fps 30 --write-movie <dir>/fx.avi
##   --quit-after 720 -s res://tools/fx_showcase.gd -- --party=4
## (an .avi path also records the sound; a .png path writes frames).

const BATTLE_SCENE: String = "res://src/scenes/battle.tscn"
const FPS: float = 30.0
const PARTY: Array[StringName] = [&"juno_starshot", &"brask_ironvane", &"lyra_prismcore", &"vex_hollowpoint"]
const ENEMIES: Array[StringName] = [&"rift_hound", &"scrap_drone", &"hex_turret"]
const BOSS: StringName = &"null_warden"
const HP: int = 500

var _time: float = 0.0
var _beats: Array[Array] = [] ## [seconds, Callable, label]
var _next: int = 0
var _events: Node
var _party_size: int = 4


func _initialize() -> void:
	_setup.call_deferred()


func _setup() -> void:
	root.get_node("SaveService").set("enabled", false)
	var settings := root.get_node("Settings")
	settings.set("persist", false)
	settings.call("reset_to_defaults")
	settings.call("set_value", &"heavy_hit_shake", true)
	root.get_node("UiTheme").call("apply")
	var view: Control = (load(BATTLE_SCENE) as PackedScene).instantiate()
	root.add_child(view)
	root.get_node("Game").call("stop")
	var env := root.get_node("EnvDirector")
	if env.get("current") == &"":
		env.call("start")
	_events = root.get_node("Events")
	_party_size = (root.get_node("Data").get("balance") as BalanceConfig).party_size
	var foe := _party_size
	_beat(0.2, _battle.bind(3, false), "battle start, enemies warp in")
	_beat(1.3, _hit.bind(0, foe), "ranged hit (gunshot)")
	_beat(2.1, _hit.bind(1, foe + 1), "melee hit (slash)")
	_beat(2.9, _hit.bind(2, foe + 2), "caster hit (spell)")
	_beat(3.7, _hit.bind(foe, 1), "enemy melee hit")
	_beat(4.0, _hit.bind(foe + 1, 0), "enemy ranged hit")
	_beat(4.3, _hit.bind(foe + 2, 2), "enemy caster hit")
	_beat(5.1, _skill.bind(1, &"cleave"), "skill cast (Cleave)")
	_beat(5.35, _hit.bind(1, foe), "cleave hits")
	_beat(5.4, _hit.bind(1, foe + 1), "")
	_beat(5.45, _hit.bind(1, foe + 2), "")
	_beat(6.4, _skill.bind(2, &"mending_pulse"), "heal skill")
	_beat(6.55, _emit.bind(BattleEvent.HEAL, 2, 0, 40, 0), "heal")
	_beat(7.5, _emit.bind(BattleEvent.SHIELD, 3, 3, 60, 0), "shield up")
	_beat(8.2, _emit.bind(BattleEvent.ABSORB, foe, 3, 30, 0), "shield soaks a hit")
	_beat(9.0, _hit.bind(0, foe), "final shot")
	_beat(9.05, _emit.bind(BattleEvent.KO, 0, foe, 0, BattleEvent.FLAG_ENEMY), "enemy falls")
	_beat(9.1, _emit.bind(BattleEvent.GOLD, 0, foe, 12, 0), "gold")
	_beat(10.0, _emit.bind(BattleEvent.LEVEL_UP, 0, 0, 7, 0), "level up")
	_beat(11.0, _summon, "summon through a portal")
	_beat(12.2, _skill.bind(foe + 2, &"overclock"), "enemy enrage (Overclock)")
	_beat(13.4, _battle.bind(10, true), "boss battle, boss warps in")
	_beat(15.6, _hit.bind(foe, 1), "boss slam")
	_beat(16.3, _hit.bind(0, foe), "shot on the boss")
	_beat(16.6, _hit.bind(1, foe), "slash on the boss")
	_beat(16.9, _hit.bind(2, foe), "spell on the boss")
	_beat(17.6, _boss_falls, "boss falls")


func _process(delta: float) -> bool:
	_time += delta
	while _next < _beats.size() and _time >= float(_beats[_next][0]):
		var label: String = _beats[_next][2]
		if not label.is_empty():
			print("frame %4d  %5.2fs  %s" % [int(round(_time * FPS)), _time, label])
		(_beats[_next][1] as Callable).call()
		_next += 1
	return false


func _beat(at: float, action: Callable, label: String) -> void:
	_beats.append([at, action, label])


func _emit(kind: StringName, src: int, dst: int, value: int, flags: int, def_id: StringName = &"", tick: int = 0) -> void:
	var ev := BattleEvent.make(kind, tick, src, dst, value, flags)
	if def_id != &"":
		ev[BattleEvent.KEY_DEF] = def_id
	_events.emit_signal(&"sim_event", ev)


func _battle(stage: int, boss: bool) -> void:
	_emit(BattleEvent.BATTLE_START, BattleEvent.NONE, BattleEvent.NONE, stage, BattleEvent.FLAG_BOSS if boss else 0)
	for i: int in PARTY.size():
		_emit(BattleEvent.SPAWN, i, i, HP, 0, PARTY[i])
	if boss:
		_emit(BattleEvent.SPAWN, _party_size, 0, HP * 10, BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS, BOSS)
		return
	for i: int in ENEMIES.size():
		_emit(BattleEvent.SPAWN, _party_size + i, i, HP, BattleEvent.FLAG_ENEMY, ENEMIES[i])


func _hit(src: int, dst: int) -> void:
	_emit(BattleEvent.HIT, src, dst, 25, 0)


func _skill(src: int, skill_id: StringName) -> void:
	_emit(BattleEvent.SKILL, src, BattleEvent.NONE, 0, 0, skill_id)


func _summon() -> void:
	_emit(BattleEvent.SPAWN, _party_size + 3, 3, HP, BattleEvent.FLAG_ENEMY, &"scrap_drone", 1)


func _boss_falls() -> void:
	var flags := BattleEvent.FLAG_ENEMY | BattleEvent.FLAG_BOSS
	_emit(BattleEvent.HIT, 3, _party_size, 999, 0)
	_emit(BattleEvent.KO, 3, _party_size, 0, flags)
	_emit(BattleEvent.VICTORY, BattleEvent.NONE, BattleEvent.NONE, 10, BattleEvent.FLAG_BOSS)
