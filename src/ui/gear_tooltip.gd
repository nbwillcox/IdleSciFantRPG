class_name GearTooltip
extends RefCounted
## The hover tooltip for a gear piece (GearRow, GearSlotCard): its picture (ItemIcon, with the
## artifact layers when it is one) beside the tooltip text, for an artifact an ARTIFACT badge
## naming its effect (GearText.badge_extra), and for a protected piece a PROTECTED badge.
## Keyboard focus (FocusRing) and long presses (TouchTips) show the same text, which carries the
## effect's whole sentence and the protection too, without the picture.

const ICON_PX: float = 72.0
const BADGE_PX: int = 16


static func make(item: GearItem, text: String, catalog: Catalog, b: BalanceConfig) -> Control:
	var row := HBoxContainer.new()
	row.name = "GearTooltip"
	row.add_theme_constant_override(&"separation", 14)
	var icon := ItemIcon.new(ICON_PX)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.show_item(item, catalog)
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 6)
	row.add_child(words)
	var badges := HFlowContainer.new()
	badges.name = "Badges"
	badges.add_theme_constant_override(&"h_separation", 8)
	badges.add_theme_constant_override(&"v_separation", 4)
	if item.is_artifact():
		badges.add_child(ItemIcon.badge(GearText.badge_extra(item, catalog), BADGE_PX))
	if item.protected:
		badges.add_child(ItemIcon.protected_badge(BADGE_PX))
	if badges.get_child_count() > 0:
		words.add_child(badges)
	else:
		badges.free()
	var label := Label.new()
	label.name = "Text"
	label.theme_type_variation = &"TooltipLabel"
	label.text = text
	words.add_child(label)
	return row
