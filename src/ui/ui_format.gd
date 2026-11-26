class_name UiFormat
extends RefCounted
## Text helpers for views. Display only; no game rules.

const GROUP: int = 1000
const GROUP_DIGITS: int = 3


## 1234567 -> "1,234,567".
static func int_text(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > GROUP_DIGITS:
		out = "," + digits.right(GROUP_DIGITS) + out
		digits = digits.left(digits.length() - GROUP_DIGITS)
	return ("-" if value < 0 else "") + digits + out


static func ability_name(ability: int) -> String:
	return str(AbilityBlock.Ability.find_key(ability))


static func channel_name(channel: int) -> String:
	return str(DefEnums.Channel.find_key(channel))


static func flavor_name(flavor: int) -> String:
	return str(DefEnums.Flavor.find_key(flavor)).replace("_", " ").capitalize()


## What a permanent upgrade raises, for menus: "max HP", "damage", "gold", "XP".
static func upgrade_effect_name(effect: int) -> String:
	match effect:
		DefEnums.UpgradeEffect.HP:
			return "max HP"
		DefEnums.UpgradeEffect.DAMAGE:
			return "damage"
		DefEnums.UpgradeEffect.GOLD:
			return "gold per kill"
	return "victory XP"


static func slot_name(slot: int) -> String:
	return str(DefEnums.GearSlot.find_key(slot)).capitalize()


## Wraps text in a BBCode color tag.
static func colored(text: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), text]
