class_name RiftModifierDef
extends Resource
## One rift modifier (data/rift_modifiers): the rule a Rift Incursion is fought under. Every
## number here is read by RiftRun (rewards, the squad) or handed to the battle (BattleMods).
## A weekly season draws from the same list.

@export var id: StringName = &""
@export var display_name: String = ""
@export var enemy_hp_pct: int = 100
@export var enemy_atk_pct: int = 100
@export var reflect_pct: int = 0 ## Enemies send this share of each hit back.
@export var no_healing: bool = false
@export var hit_bleed_pct: int = 0 ## Every hit applies a Bleed stack of this share of the hit.
@export var one_unit: bool = false ## Only the squad's first unit fights.
@export var time_limit_ticks: int = 0 ## Each wave must be won inside this many ticks.
@export var explode_pct: int = 0 ## Dying enemies hit the whole squad for this share of their attack.
@export var no_crits: bool = false
@export var bleed_pct: int = 100 ## Bleed damage multiplier.
@export var enrage_below_pct: int = 0 ## The rift boss enrages under this share of its HP.
@export var enrage_damage_pct: int = 0
@export var gold_pct: int = 100 ## Gold from kills.
@export var xp_pct: int = 100 ## Victory XP.
@export var cores_pct: int = 100 ## Void Cores.
@export var artifact_pct: int = 100 ## The clear's artifact chance.
@export var season_ok: bool = true ## May be drawn for a weekly season (a rule a three-hour stage run can live under).


## What it does, in sentences built from its own numbers.
func text() -> String:
	var parts := PackedStringArray()
	if enemy_hp_pct != 100:
		parts.append("Enemies have %d%% HP." % enemy_hp_pct)
	if enemy_atk_pct != 100:
		parts.append("Enemies deal %d%% damage." % enemy_atk_pct)
	if reflect_pct > 0:
		parts.append("Enemies reflect %d%% of each hit." % reflect_pct)
	if no_healing:
		parts.append("No healing.")
	if hit_bleed_pct > 0:
		parts.append("Every hit bleeds, on both sides.")
	if one_unit:
		parts.append("Only your first unit fights.")
	if time_limit_ticks > 0:
		parts.append("Each wave must fall in %d seconds." % (time_limit_ticks / 10))
	if explode_pct > 0:
		parts.append("Enemies explode on death for %d%% of their attack." % explode_pct)
	if no_crits:
		parts.append("No critical hits.")
	if bleed_pct != 100:
		parts.append("Bleed deals %d%% damage." % bleed_pct)
	if enrage_below_pct > 0:
		parts.append("The boss enrages at %d%% HP: +%d%% damage." % [enrage_below_pct, enrage_damage_pct])
	if gold_pct != 100:
		parts.append("Gold x%d." % (gold_pct / 100) if gold_pct % 100 == 0 else "Gold %d%%." % gold_pct)
	if xp_pct == 0:
		parts.append("No XP.")
	elif xp_pct != 100:
		parts.append("XP %d%%." % xp_pct)
	if cores_pct != 100:
		parts.append("Void Cores %d%%." % cores_pct)
	if artifact_pct != 100:
		parts.append("Artifact chance x%d." % (artifact_pct / 100) if artifact_pct % 100 == 0 else "Artifact chance %d%%." % artifact_pct)
	return " ".join(parts)


func is_valid() -> bool:
	return id != &"" and not display_name.is_empty() and enemy_hp_pct > 0 and enemy_atk_pct > 0 and reflect_pct >= 0 \
		and hit_bleed_pct >= 0 and time_limit_ticks >= 0 and explode_pct >= 0 and bleed_pct > 0 and gold_pct >= 0 \
		and xp_pct >= 0 and cores_pct > 0 and artifact_pct >= 0 and not text().is_empty() \
		and (enrage_below_pct == 0) == (enrage_damage_pct == 0)
