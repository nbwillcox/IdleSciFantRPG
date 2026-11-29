class_name Palette
extends RefCounted
## Color tokens from src/ui/theme.tres (ARCHITECTURE.md sections 3 and 12).
## Views ask for colors by token; no view hard-codes a color.

const THEME: Theme = preload("res://src/ui/theme.tres")
const PALETTE_TYPE: StringName = &"Palette"
const RARITY_TYPE: StringName = &"Rarity"
## The Ascension chamber's fixed palette (Rift/colors in theme.tres; the accent scheme never
## recolors it).
const RIFT_TYPE: StringName = &"Rift"

const INK: StringName = &"INK"
const PANEL: StringName = &"PANEL"
const TEXT: StringName = &"TEXT"
const TEXT_2: StringName = &"TEXT_2"
const CYAN: StringName = &"CYAN"
const MAGENTA: StringName = &"MAGENTA"
const AMBER: StringName = &"AMBER"
const LIME: StringName = &"LIME"

const TOKENS: Array[StringName] = [INK, PANEL, TEXT, TEXT_2, CYAN, MAGENTA, AMBER, LIME]
const RIFT_BG: StringName = &"BG"
const RIFT_PANEL: StringName = &"PANEL"
const RIFT_BORDER: StringName = &"BORDER"
const RIFT_TEAL: StringName = &"TEAL"
const RIFT_VIOLET: StringName = &"VIOLET"
const RIFT_AMBER: StringName = &"AMBER"
const RIFT_TEXT: StringName = &"TEXT"
const RIFT_TEXT_2: StringName = &"TEXT_2"
const RIFT_TOKENS: Array[StringName] = [RIFT_BG, RIFT_PANEL, RIFT_BORDER, RIFT_TEAL, RIFT_VIOLET, RIFT_AMBER,
	RIFT_TEXT, RIFT_TEXT_2]
const RARITIES: Array[StringName] = [&"COMMON", &"GOOD", &"RARE", &"MAJESTIC", &"LEGENDARY", &"GLOWING"]


static func color(token: StringName) -> Color:
	return THEME.get_color(token, PALETTE_TYPE)


static func rarity(token: StringName) -> Color:
	return THEME.get_color(token, RARITY_TYPE)


## A color of the Ascension chamber's palette, with `alpha`.
static func rift(token: StringName, alpha: float = 1.0) -> Color:
	var col := THEME.get_color(token, RIFT_TYPE)
	return Color(col.r, col.g, col.b, alpha)
