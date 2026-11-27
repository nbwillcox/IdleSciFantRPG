class_name DefEnums
extends RefCounted
## Enums shared by definitions and the sim.

## Damage channel a unit leans toward.
enum Channel { MELEE, RANGED, CASTER }

## Flavor look of a unit.
enum Flavor { GUN_MAGIC, MAGITEK, MAGICAL_ENGINEERING, STEAMPUNK }

## Equipment slot.
enum GearSlot { WEAPON, ARMOR, ACCESSORY }

## What a gear piece's main stat adds: weapon power, max HP, or one ability score.
enum GearStat { POWER, HP, ABILITY }

## Cosmetic time of day for an environment visit.
enum TimeOfDay { DAWN, DAY, DUSK, NIGHT }

## Cosmetic weather for an environment visit.
enum Weather { CLEAR, RAIN, SNOW, ASH, FOG, ION_STORM }

## Placeholder skyline drawn until the art pass supplies a plate.
enum Skyline { TOWERS, CRYSTALS, STACKS, DOMES }

## Side of the field a combatant stands on. Party is on the left.
enum Side { PARTY, ENEMY }

## Whether a skill fires in battle (active) or shapes the unit all the time (passive).
enum SkillKind { ACTIVE, PASSIVE }

## What a Rift Perk changes: the stage and unit level new runs begin at, gold per kill,
## offline hours, and the chance a drop rolls above common.
enum PerkEffect { START_STAGE, START_LEVEL, GOLD_PCT, OFFLINE_HOURS, RARITY_PCT, XP_PCT }

## What a permanent upgrade raises, in percent: party max HP, party damage, gold per kill, victory XP.
enum UpgradeEffect { HP, DAMAGE, GOLD, XP }
