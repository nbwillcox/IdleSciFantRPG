extends Node
## Loads balance and definitions. Everything here is read-only at runtime.

var balance: BalanceConfig = preload("res://data/balance.tres")
var catalog: Catalog = preload("res://data/catalog.tres")


func _ready() -> void:
	for problem: String in balance.validate():
		push_error("balance.tres: " + problem)
	for problem: String in catalog.validate():
		push_error("catalog.tres: " + problem)
