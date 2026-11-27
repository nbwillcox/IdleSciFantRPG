class_name UnitSlotView
extends Control
## One battle slot: sprite, name, HP bar, ATB gauge.
## Holds display state only; every change comes from a sim event via BattleView.

const EMPTY_TEXT: String = ""
const EMPTY_ALPHA: float = 1.0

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


## Party slots show a faint ground ring; enemy slots hide.
func show_empty(enemy: bool) -> void:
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


func knock_out() -> void:
	hp = 0
	_refresh_hp()
	_atb_bar.set_values(0, 1)
	sprite.set_knocked_out(true)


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
