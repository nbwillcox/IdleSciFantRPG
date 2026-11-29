class_name PerkText
extends RefCounted
## What a Rift Perk card says (ARCHITECTURE.md section 8). Every perk adds `per_level` per rank to
## one effect; the cards say so per rank, give the limit the rules apply, and show the total now
## and after the next rank from the same functions the game uses (RiftPerks.bonus, the start
## stage and level clamps, Game.offline_cap_for), never from rank times step alone.

const SECONDS_PER_HOUR: int = 3600
## After a total the limit holds back (Rift Momentum past best stage minus 3, say).
const CAP_MARK: String = " (cap)"


## The effect of one rank.
static func effect_line(def: RiftPerkDef) -> String:
	var n := def.per_level
	match def.effect:
		DefEnums.PerkEffect.XP_PCT:
			return "+%d%% XP from every victory, per rank." % n
		DefEnums.PerkEffect.START_STAGE:
			return "Each new run begins %d stages deeper, per rank." % n
		DefEnums.PerkEffect.START_LEVEL:
			return "Units begin each new run %d levels higher, per rank." % n
		DefEnums.PerkEffect.GOLD_PCT:
			return "+%d%% gold from every kill, per rank." % n
		DefEnums.PerkEffect.OFFLINE_HOURS:
			return "+%d hour%s of offline progress, per rank." % [n, "" if n == 1 else "s"]
		DefEnums.PerkEffect.RARITY_PCT:
			return "+%d%% chance a drop rolls above common, per rank." % n
	return def.description


## The rule that limits the perk, or "" when none does.
static func limit_line(def: RiftPerkDef, state: GameState, b: BalanceConfig) -> String:
	match def.effect:
		DefEnums.PerkEffect.START_STAGE:
			return "Capped at best stage minus %d." % b.wipe_knockback
		DefEnums.PerkEffect.START_LEVEL:
			return "Up to level %d." % RiftPerks.start_level_cap(b)
		DefEnums.PerkEffect.OFFLINE_HOURS:
			return "Up to %d hours." % (Game.offline_cap_for(def.per_level * def.max_level) / SECONDS_PER_HOUR)
	return ""


## The total this perk's effect gives at `extra` ranks past the current one (0 now, 1 next).
static func total_text(def: RiftPerkDef, state: GameState, catalog: Catalog, b: BalanceConfig, extra: int) -> String:
	var bonus := RiftPerks.bonus(state, catalog, def.effect) + def.per_level * extra
	match def.effect:
		DefEnums.PerkEffect.XP_PCT:
			return "+%s%% XP" % UiFormat.short_text(bonus)
		DefEnums.PerkEffect.START_STAGE:
			var stage := RiftPerks.start_stage_with(state, b, bonus)
			return "Stage %s%s" % [UiFormat.short_text(stage), CAP_MARK if stage < b.start_stage + bonus else ""]
		DefEnums.PerkEffect.START_LEVEL:
			var level := RiftPerks.start_level_with(b, bonus)
			return "Level %d%s" % [level, CAP_MARK if level < b.start_level + bonus else ""]
		DefEnums.PerkEffect.GOLD_PCT:
			return "+%s%% gold" % UiFormat.short_text(bonus)
		DefEnums.PerkEffect.OFFLINE_HOURS:
			return "%d hours offline" % (Game.offline_cap_for(bonus) / SECONDS_PER_HOUR)
		DefEnums.PerkEffect.RARITY_PCT:
			return "+%s%% chance" % UiFormat.short_text(bonus)
	return str(bonus)


## The rank line: "LV 5 / 20" with a cap, "LV 9" without.
static func rank_text(def: RiftPerkDef, level: int) -> String:
	return ("LV %d / %d" % [level, def.max_level]) if def.max_level > 0 else ("LV %d" % level)
