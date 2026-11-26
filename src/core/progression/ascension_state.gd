class_name AscensionState
extends RefCounted
## Ascension count and the permanent bonus it grants. Extension point for M5.
##
## M5 plan (ARCHITECTURE.md section 8): optional from level 50; resets levels, XP, gear,
## and stage to 1; keeps roster, environments, gold, and this count. The stat multiplier
## is 1 + bonus_per_ascension x count (additive). Red artifacts drop from count 3.

var count: int = 0
