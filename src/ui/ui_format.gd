class_name UiFormat
extends RefCounted
## Text helpers for views. Display only; no game rules.

const GROUP: int = 1000
const GROUP_DIGITS: int = 3
## Short numbers (ARCHITECTURE.md section 12): every digit below SHORT_FROM, then a suffix per
## group of three digits, with one decimal while under SHORT_DECIMALS_BELOW of that unit.
const SHORT_FROM: int = 100000
const SHORT_DECIMALS_BELOW: int = 100
const SHORT_SUFFIXES: PackedStringArray = ["K", "M", "B", "T"]
const TENTHS: int = 10
const EXPONENT_MARK: String = "e"
## Stands for one widest digit in a reserve_width() format (%s stands for a short number).
const DIGIT_SLOT: String = "#"


## 1234567 -> "1,234,567". The full figure, for tooltips and detail lines.
static func int_text(value: int) -> String:
	var digits := _magnitude_digits(value)
	var out := ""
	while digits.length() > GROUP_DIGITS:
		out = "," + digits.right(GROUP_DIGITS) + out
		digits = digits.left(digits.length() - GROUP_DIGITS)
	return ("-" if value < 0 else "") + digits + out


## The compact form every on-screen quantity uses: "99,999", "100K", "1.2M", "98.7B", "999T",
## then "1.2e15" past the last suffix. Cut toward zero, never rounded up, so "999K" never turns
## into "1000K" and a shown figure is never more than the real one.
static func short_text(value: int) -> String:
	if value > -SHORT_FROM and value < SHORT_FROM:
		return int_text(value)
	var sign := "-" if value < 0 else ""
	var digits := _magnitude_digits(value)
	var unit_digits := GROUP_DIGITS
	for suffix: String in SHORT_SUFFIXES:
		if digits.length() <= unit_digits + GROUP_DIGITS:
			var whole := digits.left(digits.length() - unit_digits)
			if whole.to_int() < SHORT_DECIMALS_BELOW:
				return "%s%s.%s%s" % [sign, whole, digits[whole.length()], suffix]
			return sign + whole + suffix
		unit_digits += GROUP_DIGITS
	return "%s%s.%s%s%d" % [sign, digits[0], digits[1], EXPONENT_MARK, digits.length() - 1]


## The widest text short_text() can return in this font (a value like "88,888" or "88.8M" in its
## widest digit and suffix), for sizing a box that must never grow.
static func widest_short(font: Font, font_size: int) -> String:
	var digit := widest_digit(font, font_size)
	var suffix := SHORT_SUFFIXES[0]
	for candidate: String in SHORT_SUFFIXES:
		if _width(font, font_size, candidate) > _width(font, font_size, suffix):
			suffix = candidate
	var d2 := digit + digit
	var shapes := PackedStringArray([
		d2 + "," + d2 + digit, # 99,999
		d2 + digit + suffix, # 999K
		d2 + "." + digit + suffix, # 99.9M
		digit + "." + digit + EXPONENT_MARK + "1" + digit, # 9.2e18
	])
	var widest := shapes[0]
	for shape: String in shapes:
		if _width(font, font_size, shape) > _width(font, font_size, widest):
			widest = shape
	return widest


## The widest of the ten digits in this font (its digits are proportional).
static func widest_digit(font: Font, font_size: int) -> String:
	var widest := "0"
	for n: int in range(1, TENTHS):
		if _width(font, font_size, str(n)) > _width(font, font_size, widest):
			widest = str(n)
	return widest


## Gives a Label or Button (one that does not wrap) its own minimum width for the widest of
## `formats`, each filled with the widest values (every %s a short number, every DIGIT_SLOT one
## digit), so a changing number never resizes it or moves what is beside it. Returns the width
## (0 until the control is in the tree: theme variations only resolve there, so it measures
## when it enters). Call it again when the layout changes (the mobile layout raises fonts).
static func reserve_width(control: Control, formats: PackedStringArray) -> float:
	if not control.is_inside_tree():
		control.tree_entered.connect(func() -> void: reserve_width(control, formats), CONNECT_ONE_SHOT)
		return 0.0
	var font := control.get_theme_font(&"font")
	var font_size := control.get_theme_font_size(&"font_size")
	var number := widest_short(font, font_size)
	var digit := widest_digit(font, font_size)
	var shown: String = control.get(&"text")
	var width := 0.0
	for format: String in formats:
		control.set(&"text", format.replace("%s", number).replace(DIGIT_SLOT, digit))
		width = maxf(width, ceilf(control.get_minimum_size().x))
	control.set(&"text", shown)
	var own: Vector2 = control.get_meta(Layout.META_MIN, control.custom_minimum_size)
	Layout.set_min(control, Vector2(width, own.y))
	return width


static func _width(font: Font, font_size: int, text: String) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## The digits of |value| (int64's lowest value has no positive twin, so it is spelled out).
static func _magnitude_digits(value: int) -> String:
	if value == -9223372036854775807 - 1:
		return "9223372036854775808"
	return str(absi(value))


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
