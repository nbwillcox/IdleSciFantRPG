extends Node
## Signal hub. Services publish; views subscribe. Nothing here holds state.

## A sim event dictionary: {kind, tick, src, dst, value, flags}. See BattleEvent. Sent the
## instant it happens; rules and tallies listen here.
signal sim_event(ev: Dictionary)

## The same events, in the same order, at the moment each is to be shown: Game paces them with
## BeatQueue so a cast reads before its hits. Everything that draws or sounds an event listens
## here, so picture and sound stay together.
signal show_event(ev: Dictionary)

## ATB gauges for the current battle, indexed by combatant id. Reused array, sent once per frame.
signal atb_updated(gauges: PackedInt32Array)

## The tick-speed multiplier changed (1x, 2x, 4x...).
signal speed_changed(multiplier: int)

## A blitz rush started (true) or ended (false), however it ended: at the boss, on a wipe, by
## the player, or with the run. The blitz and blitz_end sim events carry the details.
signal blitz_changed(active: bool)

## The environment, time of day, or weather changed (cosmetic).
signal env_changed(env_id: StringName, time_of_day: int, weather: int)

## Offline catch-up progress, in ticks.
signal offline_progress(done: int, total: int)

## Offline catch-up finished. summary is OfflineSummary.to_dict() plus "seconds".
signal offline_finished(summary: Dictionary)

## Gold, gear, roster, or other menu-visible state changed. Menus re-read Game on this.
signal state_changed()

## The player erased the save and a brand-new run began.
signal run_reset()
signal run_swapped() ## Another run is on screen now (a season's, or the main one back): not a new game.

## A local achievement was earned in play (Achievements); `id` is its AchievementDef id.
signal achievement_unlocked(id: StringName)
signal rift_changed() ## A rift opened, closed, was entered, or ended.
signal supply_found(id: StringName) ## A boss beaten during active play left a consumable.
signal echoes_found(mythic_id: StringName, count: int) ## A repeat mythic kill during active play left Mythic Echoes.
signal relic_awakened(relic_id: StringName, tier: int)
signal lore_unlocked(id: StringName) ## A lore entry was unlocked while the player is here.
signal gear_salvaged(pieces: int, materials: PackedInt32Array) ## Bag pieces were turned into crafting materials.
signal gear_forged(uid: int, action: int) ## The Forge changed a piece (ForgeRules.Action).
signal expedition_returned(dest_id: StringName, unit_id: StringName) ## An expedition's time is up; it waits to be claimed.
signal expedition_claimed(dest_id: StringName, unit_id: StringName, success: bool)
signal mastery_reached(unit_id: StringName, level: int) ## A fielded unit reached a new mastery level during active play.

## A keyboard or controller binding changed (Bindings); hotkey hints re-read their labels.
signal bindings_changed()
