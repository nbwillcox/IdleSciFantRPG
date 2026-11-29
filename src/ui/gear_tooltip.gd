class_name GearTooltip
extends RefCounted
## The hover tooltip for a gear piece (GearRow, GearSlotCard): its picture (ItemIcon, with the
## artifact layers when it is one) beside the tooltip text, and for an artifact an ARTIFACT badge
## naming its effect from the balance. Keyboard focus (FocusRing) and long presses (TouchTips)
## show the same text, which names the artifact effect too, without the picture.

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
	if item.is_artifact():
		words.add_child(ItemIcon.badge(effect_text(b), BADGE_PX))
	var label := Label.new()
	label.name = "Text"
	label.theme_type_variation = &"TooltipLabel"
	label.text = text
	words.add_child(label)
	return row


## The artifact effect in words ("+15% DAMAGE").
static func effect_text(b: BalanceConfig) -> String:
	return "+%d%% DAMAGE" % b.artifact_damage_pct
