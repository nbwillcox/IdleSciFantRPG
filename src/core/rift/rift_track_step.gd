class_name RiftTrackStep
extends Resource
## One step of the Void Core reward track (RiftRules): reached at `cores` lifetime Void Cores.

enum Kind {
	SUPPLIES, ## `amount` of consumable `id`.
	GOLD_PCT, ## +amount % gold from kills, for good.
	XP_PCT, ## +amount % victory XP, for good.
	CORES_PCT, ## +amount % Void Cores, for good.
	SCHEME, ## Unlocks accent scheme `id`.
}

@export var cores: int = 0
@export var kind: Kind = Kind.SUPPLIES
@export var id: StringName = &""
@export var amount: int = 0
