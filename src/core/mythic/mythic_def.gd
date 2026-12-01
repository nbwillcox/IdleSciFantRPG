class_name MythicDef
extends Resource
## A mythic boss: one of the few that exist. It never guards a stage; it breaks into an
## ordinary battle (MythicRules.roll) and stands alone. Its numbers are not stage curves: they
## are sized against the party it meets (MythicRules.empower), so it is overwhelming at any
## point of any run. Killing it drops one of its relics the player does not own yet.

@export var id: StringName = &""
@export var enemy: EnemyDef ## Name, art, channel, skills. is_boss and is_super are set.
@export var title: String = "" ## Epithet under the name ("The Unchained Tempest").
@export var relics: Array[RelicDef] = [] ## Weapon, armor, accessory.
## Sizing against the party (MythicRules.empower):
@export var fight_turns: int = 24 ## Turns of basic attacks from every member its HP lasts (before skills, dodges, variance).
@export var hit_hp_pct: int = 30 ## One basic hit takes this % of an average party member's max HP.
@export var speed_pct: int = 160 ## Its turns for every 100 of an average party member's.
@export var armor_pct: int = 30 ## Reduction, as a % of the party's average raw attack.
@export var dodge_pct: int = 12
@export var shards: int = 25 ## Rift Shards paid for each kill.
@export_multiline var lore: String = ""
## The relics' power at each awakening tier (index = tier; 0 is the power as it drops). Every
## tier strengthens it; some change how it works (awaken_text says what, index 0 = tier 1).
@export var powers: Array[SkillDef] = []
@export var awaken_text: PackedStringArray = PackedStringArray()


func power_at(tier: int) -> SkillDef:
	if powers.is_empty():
		return relics[0].power if not relics.is_empty() else null
	return powers[clampi(tier, 0, powers.size() - 1)]


func find_relic(relic_id: StringName) -> RelicDef:
	for relic: RelicDef in relics:
		if relic.id == relic_id:
			return relic
	return null
