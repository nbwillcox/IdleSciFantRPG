class_name BattleEvent
extends RefCounted
## Sim events are dictionaries {kind, tick, src, dst, value, flags}.
## Spawn events also carry "def" (the def id) so views can show names.
##
## Battle events use the battle's own tick. Stage-loop events (xp, level_up, stage,
## intermission) use StageLoop.total_ticks.
##
## kind          src             dst              value           flags
## battle_start  NONE            NONE             stage           BOSS; REGROUP (has "regroup": fight 1..regroup_victories) while regrouping
## spawn         combatant id    slot on side     max hp          ENEMY, BOSS
## hit           attacker id     target id        damage          CRIT (a critical hit), CHAIN (a chain's jump), BLEED (Bleed damage; src is who applied it)
## bleed         applier id/NONE target id        stacks now      - (0 = the Bleed ran out)
## first_try     NONE            NONE             stage           BOSS (a boss fell with no wipe against it first; follows its victory)
## dodge         attacker id     target id        0               -
## skill         user id         NONE             0               - (has "def": skill id; hits and heals follow)
## heal          healer id       target id        HP restored     -
## shield        user id         user id          shield gained   -
## absorb        attacker id     target id        damage absorbed -   (the shield took it; a hit follows if any got through)
## ko            attacker id     target id        0               ENEMY if target is an enemy
## victory/wipe  NONE            NONE             stage           BOSS
## timeout       NONE            NONE             tick            -
## xp            roster index    party slot/NONE  xp amount       RESERVE
## level_up      roster index    party slot/NONE  new level       RESERVE
## stage         NONE            NONE             new stage       BOSS if the new stage is a boss; REGROUP while regrouping after a wipe
## intermission  NONE            NONE             ticks           -
## gold          killer id       enemy id         gold paid       BOSS
## drop          item uid        NONE             tier            ARTIFACT, FIRST (first artifact ever); has "def"
## discard       item uid        NONE             tier            (bag full; lowest piece thrown away)
## equip         roster index    gear slot        item uid        -
## recruit       roster index    NONE             gold paid       - (has "def"; sent by Game)
## ascend        shards paid     NONE             new count       - (sent by Game)
## unlock        NONE            NONE             unlock stage    - (has "def": environment id)
## sell          pieces sold     NONE             gold earned     ARTIFACT when artifacts were sold (sent by Game)
## blitz         NONE            NONE             boss stage      - (a rush began; it stops in front of that boss)
## blitz_end     Blitz.End       battle's stage   stages cleared  BOSS when the boss is next (has "summary": the rush's OfflineSummary dict)

const KEY_KIND: String = "kind"
const KEY_TICK: String = "tick"
const KEY_SRC: String = "src"
const KEY_DST: String = "dst"
const KEY_VALUE: String = "value"
const KEY_FLAGS: String = "flags"
const KEY_DEF: String = "def"
const KEY_REGROUP: String = "regroup"
const KEY_SUMMARY: String = "summary"
## On a drop: the piece itself (GearItem.to_dict) and what it was measured against when it
## landed, before auto-equip moved anything: {"unit": roster index, "worn": the piece that unit
## wore in that slot (GearItem.to_dict) or null}. Views word the comparison from these.
const KEY_ITEM: String = "item"
const KEY_VERSUS: String = "versus"
const KEY_UNIT: String = "unit"
const KEY_WORN: String = "worn"

const BATTLE_START: StringName = &"battle_start"
const SPAWN: StringName = &"spawn"
const HIT: StringName = &"hit"
const DODGE: StringName = &"dodge"
const SKILL: StringName = &"skill"
const HEAL: StringName = &"heal"
const SHIELD: StringName = &"shield"
const ABSORB: StringName = &"absorb"
const KO: StringName = &"ko"
const VICTORY: StringName = &"victory"
const WIPE: StringName = &"wipe"
const TIMEOUT: StringName = &"timeout"
const XP: StringName = &"xp"
const LEVEL_UP: StringName = &"level_up"
const STAGE: StringName = &"stage"
const INTERMISSION: StringName = &"intermission"
const GOLD: StringName = &"gold"
const DROP: StringName = &"drop"
const DISCARD: StringName = &"discard"
const EQUIP: StringName = &"equip"
const RECRUIT: StringName = &"recruit"
const ASCEND: StringName = &"ascend"
const TRANSCEND: StringName = &"transcend" ## The save transcended: value = Star Fragments paid, flags = the new count.
const UNLOCK: StringName = &"unlock"
const SELL: StringName = &"sell"
const BLITZ: StringName = &"blitz"
const BLITZ_END: StringName = &"blitz_end"
const FIRST_TRY: StringName = &"first_try" ## A boss was beaten on the first attempt (StageLoop).
const BLEED: StringName = &"bleed" ## Bleed stacks on `dst` changed to `value` (0: it ran out).
const READY: StringName = &"ready" ## Manual command: src is ready and waits for its command.
const DEFEND: StringName = &"defend" ## src defends until its next turn.
const ITEM: StringName = &"item" ## src uses a consumable (def = its id) on dst (NONE for one without a target).
const REVIVE: StringName = &"revive" ## dst is back in the fight with value HP.
const CARRIED: StringName = &"carried" ## dst starts the battle hurt, at value HP (the Gauntlet carries HP over).
const GAUNTLET_WAVE: StringName = &"gauntlet_wave" ## A Gauntlet wave begins: value = wave, dst = waves in all, def = the boss; BOSS and SUPER on a super wave.
const GAUNTLET_END: StringName = &"gauntlet_end" ## The run is over: src = GauntletRun.Result, dst = the wave reached, value = Void Cores earned.
const ENRAGE: StringName = &"enrage" ## src (a rift's boss) enrages.
const RIFT_WAVE: StringName = &"rift_wave" ## A rift wave begins: value = wave, dst = waves in all, src = tier; BOSS on the last.
const RIFT_END: StringName = &"rift_end" ## The rift run is over: src = RiftRun.Result, dst = tier, value = Void Cores earned.
const VOID_CORES: StringName = &"void_cores" ## value Void Cores were banked.
const FLEE: StringName = &"flee" ## src calls the retreat.
const FLED: StringName = &"fled" ## The battle ended by fleeing (value = stage).
const MYTHIC_SHARDS: StringName = &"mythic_shards" ## A mythic kill paid `value` Rift Shards.

const NONE: int = -1

## Combat-trigger flags sit in the high bits, clear of the stage, loot, and boss flags below.
const FLAG_CRIT: int = 1 << 12 ## A HIT that was a critical hit.
const FLAG_CHAIN: int = 1 << 13 ## A HIT (or ABSORB) made by a chain trigger.
const FLAG_BLEED: int = 1 << 14 ## A HIT (or ABSORB) that is Bleed damage.
const FLAG_CAPPED: int = 1 << 15 ## A HIT (or ABSORB) held to the target's hit cap (bosses).

const FLAG_ENEMY: int = 1 << 0
const FLAG_BOSS: int = 1 << 1
const FLAG_RESERVE: int = 1 << 2
const FLAG_ARTIFACT: int = 1 << 3
const FLAG_FIRST: int = 1 << 4
const FLAG_REGROUP: int = 1 << 5
const FLAG_AUTO: int = 1 << 6 ## A SELL by auto-sell, as a drop landed.
const FLAG_ASCEND: int = 1 << 7 ## A SELL made by ascending (the bag's artifacts and junk).
const FLAG_SUPER: int = 1 << 8 ## Rides with BOSS when the boss is a super boss (every super_boss_every stages).
const FLAG_REFLECT: int = 1 << 17 ## A HIT (or ABSORB) thrown back by a rift's rule: a reflected blow or a dying enemy's blast.
const FLAG_FREE: int = 1 << 18 ## A READY given back by the Free Hand star: the unit's command cost no turn.
const FLAG_AWAKENED: int = 1 << 20 ## On SPAWN: a party unit at the top mastery level (MasteryRules).
const FLAG_REPEAT: int = 1 << 19 ## On mythic_shards: this mythic had been killed before (a repeat kill leaves Echoes in active play).
const FLAG_MYTHIC: int = 1 << 16 ## Rides with BOSS and SUPER when a mythic boss (MythicRules) leads the enemies.


static func make(kind: StringName, tick: int, src: int, dst: int, value: int, flags: int) -> Dictionary:
	return {
		KEY_KIND: kind,
		KEY_TICK: tick,
		KEY_SRC: src,
		KEY_DST: dst,
		KEY_VALUE: value,
		KEY_FLAGS: flags,
	}


static func combatant_flags(c: Combatant) -> int:
	var flags: int = 0
	if c.side == DefEnums.Side.ENEMY:
		flags |= FLAG_ENEMY
	if c.is_boss:
		flags |= FLAG_BOSS
	if c.is_super:
		flags |= FLAG_SUPER
	if c.awakened:
		flags |= FLAG_AWAKENED
	if c.is_mythic:
		flags |= FLAG_MYTHIC
	return flags


static func has_flag(ev: Dictionary, flag: int) -> bool:
	var flags: int = ev[KEY_FLAGS]
	return flags & flag != 0
