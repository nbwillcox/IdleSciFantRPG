class_name Inventory
extends RefCounted
## Unequipped gear. Equipped pieces live on each Unit.

var items: Array[GearItem] = []


func find(uid: int) -> GearItem:
	for item: GearItem in items:
		if item.uid == uid:
			return item
	return null


func remove(uid: int) -> GearItem:
	for i: int in items.size():
		if items[i].uid == uid:
			var item := items[i]
			items.remove_at(i)
			return item
	return null


## Adds an item. If the bag is over `capacity`, drops and returns the lowest-scoring item that
## is not protected (the newcomer is never protected, so there is always one).
func add(item: GearItem, capacity: int, b: BalanceConfig) -> GearItem:
	items.append(item)
	if items.size() <= capacity:
		return null
	var worst: int = -1
	for i: int in items.size():
		if items[i].protected:
			continue
		if worst < 0 or GearMath.generic_score(items[i], b) < GearMath.generic_score(items[worst], b):
			worst = i
	if worst < 0:
		worst = items.size() - 1
	var dropped := items[worst]
	items.remove_at(worst)
	return dropped
