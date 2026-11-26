extends "res://tests/test_case.gd"
## Theme tokens match ARCHITECTURE.md section 12 (palette) and section 3 (rarities).

const PALETTE_HEX: Dictionary[StringName, String] = {
	&"INK": "0b0f1e", &"PANEL": "141b33", &"TEXT": "ffffff", &"TEXT_2": "c9d6ff",
	&"CYAN": "00f0ff", &"MAGENTA": "ff2e9a", &"AMBER": "ffb000", &"LIME": "7dff5a",
}
const RARITY_HEX: Dictionary[StringName, String] = {
	&"COMMON": "b8c2d6", &"GOOD": "7dff5a", &"RARE": "3da9ff",
	&"MAJESTIC": "b26bff", &"LEGENDARY": "ffe14d", &"GLOWING": "ff2e3a",
}


func test_palette_tokens() -> void:
	for token: StringName in Palette.TOKENS:
		check(Palette.THEME.has_color(token, Palette.PALETTE_TYPE), "palette has %s" % token)
		check_eq(Palette.color(token).to_html(false), PALETTE_HEX[token], "palette %s" % token)


func test_rarity_tokens() -> void:
	for token: StringName in Palette.RARITIES:
		check_eq(Palette.rarity(token).to_html(false), RARITY_HEX[token], "rarity %s" % token)


func test_body_text_contrast() -> void:
	# Body text needs at least 7:1 against INK.
	var ink := Palette.color(Palette.INK)
	for token: StringName in [Palette.TEXT, Palette.TEXT_2]:
		var ratio := _contrast(Palette.color(token), ink)
		check(ratio >= 7.0, "%s on INK is %.1f:1" % [token, ratio])


func _contrast(a: Color, b: Color) -> float:
	var la := a.get_luminance()
	var lb := b.get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
