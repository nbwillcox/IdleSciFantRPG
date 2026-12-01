class_name GearItem
extends RefCounted
## One dropped piece of gear. Every number is fixed when it drops.

var uid: int = 0
var def_id: StringName = &""
var slot: DefEnums.GearSlot = DefEnums.GearSlot.WEAPON
var main_stat: DefEnums.GearStat = DefEnums.GearStat.POWER
var main_ability: AbilityBlock.Ability = AbilityBlock.Ability.STR
var tier: int = 0
var item_level: int = 0
var main_value: int = 0
var affix_abilities: PackedInt32Array = PackedInt32Array()
var affix_values: PackedInt32Array = PackedInt32Array()
var special: bool = false
var relic: bool = false ## A mythic relic (MythicRules): permanent, never sold or discarded; def_id is its RelicDef.
## An artifact's effect (ArtifactEffectDef id), rolled when it dropped. Empty on ordinary pieces
## and on artifacts from before effects existed, which read as the legacy effect (Artifacts).
var effect: StringName = &""
## Set by the player on this one piece (never on its base type): a protected piece is never
## sold by a junk sale, auto-sell, or the artifact sale, never thrown out of a full bag, and a
## manual sale of it asks again first (Selling).
var protected: bool = false
## What the Forge has done to this piece (ForgeRules): how often its bonus stats or its effect
## were rolled again (the price rises with it), and how often its tier was raised.
var rerolls: int = 0
var tier_ups: int = 0


## Whether this piece is an artifact: the flag it rolled with (its rarity's special effect),
## saved as "special". The one question presentation asks; art, colour and names never decide it.
func is_artifact() -> bool:
	return special


## Total bonus this item gives to one ability score (main stat plus affixes).
func ability_bonus(ability: AbilityBlock.Ability) -> int:
	var total: int = 0
	if main_stat == DefEnums.GearStat.ABILITY and main_ability == ability:
		total += main_value
	for i: int in affix_abilities.size():
		if affix_abilities[i] == ability:
			total += affix_values[i]
	return total


func to_dict() -> Dictionary:
	var d := {
		"uid": uid, "def": String(def_id), "slot": slot, "main_stat": main_stat,
		"main_ability": main_ability, "tier": tier, "ilvl": item_level, "main": main_value,
		"affix_abilities": Array(affix_abilities), "affix_values": Array(affix_values), "special": special,
	}
	if relic:
		d["relic"] = true # Only relics carry the key, so every other saved piece keeps its shape.
	if effect != &"":
		d["effect"] = String(effect)
	if protected:
		d["protected"] = true
	if rerolls > 0:
		d["rerolls"] = rerolls
	if tier_ups > 0:
		d["tier_ups"] = tier_ups
	return d


static func from_dict(d: Dictionary) -> GearItem:
	var item := GearItem.new()
	item.uid = int(d["uid"])
	item.def_id = StringName(str(d["def"]))
	item.slot = int(d["slot"]) as DefEnums.GearSlot
	item.main_stat = int(d["main_stat"]) as DefEnums.GearStat
	item.main_ability = int(d["main_ability"]) as AbilityBlock.Ability
	item.tier = int(d["tier"])
	item.item_level = int(d["ilvl"])
	item.main_value = int(d["main"])
	item.affix_abilities = _ints(d["affix_abilities"])
	item.affix_values = _ints(d["affix_values"])
	item.special = bool(d["special"])
	item.relic = bool(d.get("relic", false))
	item.effect = StringName(str(d.get("effect", "")))
	item.protected = bool(d.get("protected", false))
	item.rerolls = maxi(0, int(d.get("rerolls", 0)))
	item.tier_ups = maxi(0, int(d.get("tier_ups", 0)))
	return item


static func _ints(values: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: Variant in values:
		out.append(int(v))
	return out
