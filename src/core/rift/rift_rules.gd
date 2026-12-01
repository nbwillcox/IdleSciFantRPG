class_name RiftRules
extends RefCounted
## When rifts open and close, what they offer, and the Void Core reward track (ARCHITECTURE.md
## section 21, change 73). Pure rules over GameState. Every time here is on the active-play
## clock (GameState.active_seconds), which never moves while the player is away, so a rift
## neither opens nor runs out behind their back. Rolls come from a generator seeded by the run
## and the number of rifts opened so far: no saved stream moves.

enum Change { NONE, OPENED, CLOSED }

const SEED: String = "%d:rift:%d"
const OFFER_SIZE: int = 2 ## Modifiers rolled per rift; the second only counts from rift_second_modifier_tier.


## Moves the schedule on to the save's current active time. Call it on live, active frames.
static func update(state: GameState, catalog: Catalog, b: BalanceConfig) -> Change:
	if state.rift_open_until > 0:
		if state.active_seconds < state.rift_open_until:
			return Change.NONE
		_close(state, b)
		return Change.CLOSED
	if state.rift_next_at <= 0:
		_schedule(state, b)
		return Change.NONE
	if state.active_seconds < state.rift_next_at or catalog.rift_modifiers.is_empty():
		return Change.NONE
	var rng := _rng(state)
	state.rift_offer.clear()
	var pool: Array[RiftModifierDef] = catalog.rift_modifiers.duplicate()
	# One set of OFFER_SIZE, and one more for each Fork in the Rift: the first set is drawn first,
	# so it is the set the rift would have had without the star.
	var sets := 1 + Constellation.amount(state, catalog, StarNodeDef.Kind.RIFT_CHOICE)
	for _i: int in mini(OFFER_SIZE * sets, pool.size() - pool.size() % OFFER_SIZE):
		var at := rng.randi_range(0, pool.size() - 1)
		state.rift_offer.append(pool[at].id)
		pool.remove_at(at)
	state.rift_open_until = state.active_seconds + b.rift_window_active_s
	state.rift_count += 1
	return Change.OPENED


static func is_open(state: GameState) -> bool:
	return state.rift_open_until > 0 and state.active_seconds < state.rift_open_until


## Active seconds the open rift has left (0 when none is open).
static func seconds_left(state: GameState) -> int:
	return maxi(0, state.rift_open_until - state.active_seconds) if state.rift_open_until > 0 else 0


## Active seconds until the next rift opens (0 while one is open or none is scheduled yet).
static func seconds_to_next(state: GameState) -> int:
	return maxi(0, state.rift_next_at - state.active_seconds) if state.rift_open_until <= 0 else 0


## How many sets of modifiers the open rift offers: one, or two with the Fork in the Rift star.
static func choices(state: GameState) -> int:
	return maxi(1, state.rift_offer.size() / OFFER_SIZE)


## The modifiers a rift of `tier` entered now would be fought under: the first on offer, and
## the second from rift_second_modifier_tier. `choice` picks the set when there are two.
static func offered(state: GameState, catalog: Catalog, b: BalanceConfig, tier: int, choice: int = 0) -> Array[RiftModifierDef]:
	var out: Array[RiftModifierDef] = []
	var from := clampi(choice, 0, maxi(0, choices(state) - 1)) * OFFER_SIZE
	for index: int in mini(OFFER_SIZE, state.rift_offer.size() - from):
		if index > 0 and tier < b.rift_second_modifier_tier:
			break
		var def := catalog.find_rift_modifier(state.rift_offer[from + index])
		if def != null:
			out.append(def)
	return out


## The highest tier the save may enter: one past the highest it has cleared.
static func max_tier(state: GameState, b: BalanceConfig) -> int:
	return clampi(state.rift_tier + 1, 1, b.rift_tier_max)


static func can_enter(state: GameState, b: BalanceConfig, tier: int) -> bool:
	return is_open(state) and tier >= 1 and tier <= max_tier(state, b)


## Enters the open rift at `tier`: the offer is used up, the next rift is scheduled, and the
## run comes back ready to tick. Null, changing nothing, when it cannot be entered.
static func begin(state: GameState, catalog: Catalog, b: BalanceConfig, tier: int, choice: int = 0) -> RiftRun:
	if not can_enter(state, b, tier) or choice < 0 or choice >= choices(state):
		return null
	var rules := offered(state, catalog, b, tier, choice)
	var seed_value := (SEED % [state.rng.base_seed, state.rift_count]).hash()
	_close(state, b)
	return RiftRun.new(b, catalog, state, tier, rules, seed_value)


# --- The reward track -------------------------------------------------------------------------------

## Steps of the track the save's lifetime Void Cores have reached.
static func steps_reached(state: GameState, catalog: Catalog) -> int:
	var reached := 0
	for step: RiftTrackStep in _steps(catalog):
		if state.void_cores_earned >= step.cores:
			reached += 1
	return reached


static func can_claim(state: GameState, catalog: Catalog) -> bool:
	return state.rift_track_claimed < steps_reached(state, catalog)


## Claims the next reached step, in order: supplies go to the stock (up to their cap), an
## accent scheme is unlocked, and a bonus counts from here on (track_bonus). Returns the step,
## or null when nothing is waiting.
static func claim(state: GameState, catalog: Catalog) -> RiftTrackStep:
	if not can_claim(state, catalog):
		return null
	var step := _steps(catalog)[state.rift_track_claimed]
	state.rift_track_claimed += 1
	match step.kind:
		RiftTrackStep.Kind.SUPPLIES:
			var def := catalog.find_consumable(step.id)
			if def != null:
				Supplies.add(state, def, step.amount)
		RiftTrackStep.Kind.SCHEME:
			if not state.cosmetics.has(step.id):
				state.cosmetics.append(step.id)
	return step


## The permanent bonus the claimed steps of one kind add up to, in percent.
static func track_bonus(state: GameState, catalog: Catalog, kind: RiftTrackStep.Kind) -> int:
	if state.rift_track_claimed <= 0:
		return 0
	var steps := _steps(catalog)
	var total := 0
	for index: int in mini(state.rift_track_claimed, steps.size()):
		if steps[index].kind == kind:
			total += steps[index].amount
	return total


static func _steps(catalog: Catalog) -> Array[RiftTrackStep]:
	return catalog.rift_track.steps if catalog.rift_track != null else ([] as Array[RiftTrackStep])


static func _close(state: GameState, b: BalanceConfig) -> void:
	state.rift_open_until = 0
	state.rift_offer.clear()
	_schedule(state, b)


## The next rift opens rift_interval_active_s of active play from now, give or take the jitter.
static func _schedule(state: GameState, b: BalanceConfig) -> void:
	var span := b.rift_interval_active_s * b.rift_interval_jitter_pct / IntMath.PERCENT
	state.rift_next_at = state.active_seconds + b.rift_interval_active_s + _rng(state).randi_range(-span, span)


static func _rng(state: GameState) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (SEED % [state.rng.base_seed, state.rift_count]).hash()
	return rng
