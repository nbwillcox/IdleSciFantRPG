class_name UnitSlotView
extends Control
## One battle slot: sprite, name, HP bar, ATB gauge.
## Holds display state only; every change comes from a sim event via BattleView.

const EMPTY_TEXT: String = ""
const EMPTY_ALPHA: float = 1.0
## The scene's layout (field scale 1): name, shield bar, HP bar, ATB bar, top to bottom.
const NAME_TOP: float = 192.0
const NAME_HEIGHT: float = 30.0
const BAR_LEFT: float = 30.0
const BAR_RIGHT: float = 270.0
const SHIELD_TOP: float = 224.0
const SHIELD_HEIGHT: float = 3.0
const HP_TOP: float = 230.0
const HP_HEIGHT: float = 8.0
const ATB_GAP: float = 5.0
const ATB_HEIGHT: float = 4.0
## On a field scaled down for a phone the name grows back to the font floor (and may run past
## the slot by NAME_OVERHANG a side); the bars thicken up to BAR_GROW_MAX times.
const NAME_OVERHANG: float = 70.0
const BAR_GROW_MAX: float = 1.75
## A bleeding fighter's name carries its stacks, in words.
const BLEED_TEXT: String = "%s  ·  BLEED %d"

@onready var sprite: UnitSprite = $Sprite
@onready var _name_label: Label = $NameLabel
@onready var _hp_bar: StatBar = $HpBar
@onready var _atb_bar: StatBar = $AtbBar
@onready var _shield_bar: StatBar = $ShieldBar

var combatant_id: int = BattleEvent.NONE
var display_name: String = ""
var max_hp: int = 1
var hp: int = 0
var is_enemy: bool = false
var shield: int = 0
var bleed: int = 0
var _mark: SlotMark


## Keeps the name and bars readable on a field drawn at `field_scale` (the mobile layout):
## the name is never smaller than `font_floor` logical pixels on screen. Scale 1 (desktop) is
## the scene's own layout.
func set_field_scale(field_scale: float, font_floor: int) -> void:
	var base := Palette.THEME.get_font_size(&"font_size", &"NameLabel")
	var font_px := base
	if field_scale < 1.0 and font_floor > 0:
		font_px = maxi(base, ceili(font_floor / field_scale))
	var grow := float(font_px) / float(base)
	if grow <= 1.0:
		_name_label.remove_theme_font_size_override(&"font_size")
		_name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_span(_name_label, 0.0, size.x, NAME_TOP, NAME_HEIGHT)
		_span(_shield_bar, BAR_LEFT, BAR_RIGHT, SHIELD_TOP, SHIELD_HEIGHT)
		_span(_hp_bar, BAR_LEFT, BAR_RIGHT, HP_TOP, HP_HEIGHT)
		_span(_atb_bar, BAR_LEFT, BAR_RIGHT, HP_TOP + HP_HEIGHT + ATB_GAP, ATB_HEIGHT)
		return
	var bars := minf(grow, BAR_GROW_MAX)
	_name_label.add_theme_font_size_override(&"font_size", font_px)
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var y := NAME_TOP - 2.0
	_span(_name_label, -NAME_OVERHANG, size.x + NAME_OVERHANG, y, NAME_HEIGHT * grow)
	y += NAME_HEIGHT * grow + 2.0
	_span(_shield_bar, BAR_LEFT, BAR_RIGHT, y, SHIELD_HEIGHT * bars)
	y += SHIELD_HEIGHT * bars + 3.0
	_span(_hp_bar, BAR_LEFT, BAR_RIGHT, y, HP_HEIGHT * bars)
	y += HP_HEIGHT * bars + ATB_GAP
	_span(_atb_bar, BAR_LEFT, BAR_RIGHT, y, ATB_HEIGHT * bars)


func _span(control: Control, left: float, right: float, top: float, height: float) -> void:
	control.offset_left = left
	control.offset_right = right
	control.offset_top = top
	control.offset_bottom = top + height


## Party slots show a faint ground ring; enemy slots hide.
## Brackets around the unit: whose command is being chosen, or the target under the cursor
## (SlotMark). The mark covers the unit's art, so it grows with a boss.
func set_mark(kind: SlotMark.Kind) -> void:
	if _mark == null:
		if kind == SlotMark.Kind.NONE:
			return
		_mark = SlotMark.new()
		_mark.name = "Mark"
		add_child(_mark)
	_mark.position = sprite.position
	_mark.size = sprite.size
	_mark.kind = kind


func mark_kind() -> SlotMark.Kind:
	return _mark.kind if _mark != null else SlotMark.Kind.NONE


func show_empty(enemy: bool) -> void:
	set_mark(SlotMark.Kind.NONE)
	combatant_id = BattleEvent.NONE
	is_enemy = enemy
	visible = not enemy
	modulate.a = EMPTY_ALPHA
	tooltip_text = ""
	_hp_bar.visible = false
	_atb_bar.visible = false
	_set_shield(0)
	sprite.setup(Palette.PANEL, "", enemy, false)
	_name_label.text = EMPTY_TEXT
	_hp_bar.set_values(0, 1)
	_atb_bar.set_values(0, 1)


func occupy(id: int, name_text: String, tag: String, enemy: bool, boss: bool, max_hp_value: int, art: Texture2D = null) -> void:
	combatant_id = id
	display_name = name_text
	is_enemy = enemy
	max_hp = maxi(1, max_hp_value)
	hp = max_hp
	visible = true
	modulate.a = 1.0
	_hp_bar.visible = true
	_atb_bar.visible = true
	_set_shield(0)
	fade_info(1.0)
	sprite.setup(Palette.MAGENTA if enemy else Palette.CYAN, tag, enemy, boss, art)
	bleed = 0
	_name_label.text = name_text
	_atb_bar.set_values(0, 1)
	_refresh_hp()


func apply_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	_refresh_hp()


func add_shield(amount: int) -> void:
	_set_shield(shield + amount)


func absorb(amount: int) -> void:
	_set_shield(maxi(0, shield - amount))


func _set_shield(value: int) -> void:
	shield = value
	_shield_bar.visible = shield > 0
	_shield_bar.set_values(mini(shield, max_hp), max_hp)


func apply_heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)
	_refresh_hp()


## Shows how many Bleed stacks this fighter carries (0 takes the words away).
func set_bleed(stacks: int) -> void:
	bleed = maxi(0, stacks)
	_name_label.text = BLEED_TEXT % [display_name, bleed] if bleed > 0 else display_name


func knock_out() -> void:
	set_bleed(0)
	hp = 0
	_refresh_hp()
	_atb_bar.set_values(0, 1)
	sprite.set_knocked_out(true)


## Starts the battle already hurt (the Gauntlet carries HP from fight to fight).
func set_hp(hp_value: int) -> void:
	hp = clampi(hp_value, 0, max_hp)
	_refresh_hp()


## Back on its feet with `hp_value` HP (a Nano-Revive).
func revive(hp_value: int) -> void:
	hp = clampi(hp_value, 1, max_hp)
	_refresh_hp()
	sprite.set_knocked_out(false)


## Fades the name and bars (a defeated boss's info fades as it burns away).
func fade_info(alpha: float) -> void:
	for node: CanvasItem in [_name_label, _hp_bar, _atb_bar, _shield_bar]:
		node.modulate.a = alpha


func set_atb(value: int, maximum: int) -> void:
	_atb_bar.set_values(value, maximum)


func set_label(text: String) -> void:
	_name_label.text = text


## Where floating numbers for this slot appear (top center of the sprite), in global coordinates.
func number_anchor() -> Vector2:
	return sprite.art_top_global()


## Where hit sparks land: the middle of the drawn art, in global coordinates.
func spark_anchor() -> Vector2:
	return sprite.art_center_global()


## Where the unit stands (bottom center of the drawn art), in global coordinates.
func feet_anchor() -> Vector2:
	return sprite.art_bottom_global()


func _refresh_hp() -> void:
	_hp_bar.set_values(hp, max_hp)
	var pct: int = hp * IntMath.PERCENT / max_hp
	var b := Data.balance
	if pct < b.hp_danger_pct:
		_hp_bar.set_fill_token(Palette.MAGENTA)
	elif pct < b.hp_warn_pct:
		_hp_bar.set_fill_token(Palette.AMBER)
	else:
		_hp_bar.set_fill_token(Palette.LIME)
