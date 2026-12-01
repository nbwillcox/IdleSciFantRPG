class_name SfxRouter
extends RefCounted
## Picks the sound effect for a sim event (ARCHITECTURE.md section 11). Attacks sound by who
## attacks: each battle's spawn events say which def every combatant id is, and data/audio.tres
## maps party channels, enemy channels, and bosses to sounds. A skill cue comes from its first
## effect kind that has one. Reads events only; never touches the sim.

var _sounds: AudioCatalog
var _defs: Catalog
var _attack_by_id: Dictionary[int, StringName] = {}
var _skill_cache: Dictionary[StringName, StringName] = {}
var _rare_tier: int = 0


func _init(sounds: AudioCatalog, defs: Catalog, rare_drop_tier: int) -> void:
	_sounds = sounds
	_defs = defs
	_rare_tier = rare_drop_tier


## The effect `ev` plays, or &"" for none. A dodge plays the whiff here; the attacker's
## sound comes from attack_sfx().
func route(ev: Dictionary) -> StringName:
	match ev[BattleEvent.KEY_KIND]:
		BattleEvent.BATTLE_START:
			_attack_by_id.clear()
			return &"boss" if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS) else &""
		BattleEvent.SPAWN:
			_attack_by_id[int(ev[BattleEvent.KEY_SRC])] = _spawn_attack(ev)
		BattleEvent.HIT:
			# Bleed is not a blow: it has no attack sound (its number and the name tag show it).
			return &"" if BattleEvent.has_flag(ev, BattleEvent.FLAG_BLEED) else attack_sfx(int(ev[BattleEvent.KEY_SRC]))
		BattleEvent.DODGE:
			return &"dodge"
		BattleEvent.SKILL:
			return skill_sfx(StringName(ev.get(BattleEvent.KEY_DEF, &"")))
		BattleEvent.HEAL:
			return &"heal"
		BattleEvent.SHIELD:
			return &"shield"
		BattleEvent.ABSORB:
			return &"absorb"
		BattleEvent.KO:
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS):
				return &"" # BossDefeatFx sounds the crashes and blasts.
			return &"ko_enemy" if BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY) else &"ko_party"
		BattleEvent.VICTORY:
			return &"" if BattleEvent.has_flag(ev, BattleEvent.FLAG_BOSS) else &"victory"
		BattleEvent.WIPE:
			return &"wipe"
		BattleEvent.GOLD, BattleEvent.SELL:
			return &"gold"
		BattleEvent.LEVEL_UP:
			return &"level_up"
		BattleEvent.RECRUIT:
			return &"recruit"
		BattleEvent.ASCEND:
			return &"ascend"
		BattleEvent.TRANSCEND:
			return &"transcend"
		BattleEvent.ITEM:
			var item := _defs.find_consumable(StringName(ev.get(BattleEvent.KEY_DEF, &"")))
			if item != null and item.kind == ConsumableDef.Kind.REVIVE_PCT:
				return &"item_revive"
			if item != null and item.kind == ConsumableDef.Kind.DAMAGE_ALL_PCT:
				return &"item_bomb"
			return &"item_heal"
		BattleEvent.DROP:
			if BattleEvent.has_flag(ev, BattleEvent.FLAG_ARTIFACT):
				return &"artifact"
			if int(ev[BattleEvent.KEY_VALUE]) >= _rare_tier:
				return &"drop_rare"
			return &"drop"
	return &""


## The attack sound for combatant `id` in the current battle.
func attack_sfx(id: int) -> StringName:
	return _attack_by_id.get(id, _sounds.fallback_attack_sfx)


## The cue for skill `skill_id`: the first of its effects whose kind has a sound.
func skill_sfx(skill_id: StringName) -> StringName:
	if _skill_cache.has(skill_id):
		return _skill_cache[skill_id]
	var pick := _sounds.skill_fallback_sfx
	var def := _defs.find_skill(skill_id)
	if def != null:
		for effect: SkillEffect in def.effects:
			var kind := int(effect.kind)
			if kind < _sounds.skill_sfx.size() and _sounds.skill_sfx[kind] != &"":
				pick = _sounds.skill_sfx[kind]
				break
	_skill_cache[skill_id] = pick
	return pick


## Sound for a party unit with `channel`, a regular enemy with `channel`, or a boss.
func attack_for(channel: DefEnums.Channel, enemy: bool, boss: bool) -> StringName:
	if boss:
		return _sounds.boss_attack_sfx
	var table := _sounds.enemy_attack_sfx if enemy else _sounds.party_attack_sfx
	return table[channel] if channel < table.size() else _sounds.fallback_attack_sfx


func _spawn_attack(ev: Dictionary) -> StringName:
	var def_id := StringName(ev.get(BattleEvent.KEY_DEF, &""))
	if BattleEvent.has_flag(ev, BattleEvent.FLAG_ENEMY):
		var enemy := _defs.find_enemy(def_id)
		if enemy == null:
			return _sounds.fallback_attack_sfx
		return attack_for(enemy.channel, true, enemy.is_boss)
	var unit := _defs.find_unit(def_id)
	if unit == null:
		return _sounds.fallback_attack_sfx
	return attack_for(unit.channel, false, false)
