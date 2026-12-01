class_name BalanceConfig
extends Resource
## Every tunable number in the game. The values live in data/balance.tres.
## Fields named *_pct are percents (100 = x1). Fields named *_x100 are hundredths (250 = 2.5).

@export_group("Ability scores")
@export var score_min: int = 0 ## Scores never drop below this.
@export var mod_base: int = 0 ## mod = floor((score - mod_base) / mod_divisor).
@export var mod_divisor: int = 0

@export_group("Derived stats")
@export var dodge_base_pct: int = 0 ## Dodge % = clamp(base + per_mod x AGI mod, min, max).
@export var dodge_pct_per_mod: int = 0
@export var dodge_min_pct: int = 0
@export var dodge_max_pct: int = 0
@export var zeal_base_pct: int = 0 ## ATB speed % = base + per_mod x ZEAL mod, at least zeal_min_pct.
@export var zeal_pct_per_mod: int = 0
@export var zeal_min_pct: int = 0
@export var reduction_min: int = 0 ## Flat reduction = max(reduction_min, RES mod).
@export var hp_base: int = 0 ## Max HP = hp_base + hp_per_str x STR.
@export var hp_per_str: int = 0
@export var mc_base: int = 0 ## Max Magic Capacity = mc_base + mc_per_int x INT.
@export var mc_per_int: int = 0

@export_group("Growth and XP")
@export var start_level: int = 0
@export var growth_per_level: AbilityBlock ## Added to each score per level above start_level.
@export var xp_curve_base: int = 0 ## XP to next level = base + per_level x (level - start_level).
@export var xp_curve_per_level: int = 0
@export var xp_reward_base: int = 0 ## Victory XP = base + per_stage x stage.
@export var xp_reward_per_stage: int = 0
@export var boss_xp_pct: int = 0
@export var active_xp_pct: int = 0
@export var reserve_xp_pct: int = 0

@export_group("ATB and ticks")
@export var atb_max: int = 0
@export var atb_base_fill: int = 0 ## Gauge gain per tick at 100% speed.
@export var atb_min_fill: int = 0
@export var ticks_per_second: int = 0 ## At 1x.
@export var speed_options: PackedInt32Array = PackedInt32Array() ## Tick multipliers offered in the UI.
## Ascensions each speed in speed_options needs before the player may pick it, in the same order.
## The first must be 0 (the default speed is always there); later ones never ask for fewer.
@export var speed_unlock_ascensions: PackedInt32Array = PackedInt32Array()
@export var max_ticks_per_frame: int = 0

@export_group("Hits")
@export var dodge_roll_sides: int = 0 ## Roll 0..sides-1; under dodge % is a dodge.
@export var variance_min_pct: int = 0
@export var variance_max_pct: int = 0
@export var min_damage: int = 0

@export_group("Stages")
@export var start_stage: int = 0
@export var stage_floor: int = 0
@export var boss_every: int = 0
@export var wipe_knockback: int = 0
@export var regroup_victories: int = 0 ## After a wipe, the knocked-back stage is fought this many times; the last win pushes on (0 or 1 = push at once).
@export var intermission_ticks: int = 0
@export var battle_max_ticks: int = 0 ## A battle still running at this tick counts as a wipe.

@export_group("Opening")
## The first opening_stages stages are the opening (Opening): lighter enemies and surer drops,
## so a new run reads and pays off at once. Later stages never see these numbers.
@export var opening_stages: int = 0 ## 0 turns the opening off.
@export var opening_enemy_hp_pct: int = 0 ## Enemy max HP at the first stage, as a percent; rises to 100 at stage opening_stages + 1.
@export var opening_drop_pct: int = 0 ## Regular battles in the opening drop a piece at least this often.
@export var first_drop_slot: int = -1 ## While a run has no piece for this gear slot at all, its next drop is one (-1 = off).
## Prices of the first hires, in order; the hire after them follows recruit_base_cost x factor^(n - 1) as always.
@export var recruit_intro_costs: PackedInt32Array = PackedInt32Array()

@export_group("Enemies")
@export var enemy_hp_base: int = 0 ## stat(stage) = base + per_stage_x100 x stage / 100.
@export var enemy_hp_per_stage_x100: int = 0
@export var enemy_atk_base: int = 0
@export var enemy_atk_per_stage_x100: int = 0
@export var enemy_def_base: int = 0
@export var enemy_def_per_stage_x100: int = 0
@export var boss_hp_pct: int = 0
@export var boss_atk_pct: int = 0
@export var boss_def_pct: int = 0
@export var boss_adds: int = 0 ## Regular enemies that join a boss.
@export var enemy_count_min: int = 0
@export var enemy_count_max: int = 0
@export var enemy_count_step_stages: int = 0 ## The count cap rises by one every this many stages.
@export var enemy_growth_per_stage: AbilityBlock ## Enemy level = stage: scores grow like a unit's per level.

@export_group("Gold")
@export var gold_base: int = 0 ## Gold per kill = base + per_stage_x100 x stage / 100 + per_ascension x ascensions.
@export var gold_per_stage_x100: int = 0
@export var gold_per_ascension: int = 0
@export var boss_gold_pct: int = 0

@export_group("Loot")
@export var drop_pct: int = 0 ## Chance a normal battle drops a piece.
@export var boss_drop_pct: int = 0
@export var upgrade_base_pct: int = 0 ## Chance above common = base + step_pct x (stage / step_stages), capped.
@export var upgrade_step_pct: int = 0
@export var upgrade_step_stages: int = 0
@export var upgrade_cap_pct: int = 0
@export var boss_upgrade_bonus_pct: int = 0
@export var affix_base: int = 0 ## Bonus stat value = base + per_ilvl_x100 x item level / 100.
@export var affix_per_ilvl_x100: int = 0
@export var artifact_damage_pct: int = 0 ## The glowing tier's special effect: + this % damage.
@export var inventory_max: int = 0
@export var sell_base: int = 0 ## Junk price = (base + per_item_level_x100 x item level / 100) x rarity sell_pct.
@export var sell_per_item_level_x100: int = 0
@export var score_power_pct: int = 0 ## Auto-equip weights.
@export var score_hp_pct: int = 0
@export var score_channel_pct: int = 0
@export var score_ability_pct: int = 0
@export var score_special: int = 0

@export_group("Recruiting and ascension")
@export var recruit_base_cost: int = 0 ## nth hire costs base x factor^(n - 1).
@export var recruit_cost_factor: int = 0
@export var ascension_min_level: int = 0
@export var ascension_bonus_pct: int = 0
@export var ascension_xp_pct: int = 0 ## Each ascension adds this % to all XP earned (additive).
@export var shard_stage_divisor: int = 0 ## Ascending pays 1 Rift Shard per this many stages pushed this run. ## Per ascension, additive, on every stat.
@export var auto_sell_ascensions: int = 0 ## Auto-sell (junk and bag artifacts as they drop) unlocks at this many ascensions.
@export var keep_artifacts_ascensions: int = 0 ## From this many ascensions, ascending keeps worn artifacts and sells the bag's artifacts and junk.

@export_group("Blitz")
@export var blitz_unlock_ascensions: int = 0 ## Blitz unlocks once the run has ascended this many times.
@export var blitz_auto_ascensions: int = 0 ## Auto blitz (rushes start by themselves) unlocks at this many ascensions.
@export var blitz_speed: int = 0 ## Tick multiplier while blitzing (the fastest normal speed is the last of speed_options).
@export var blitz_sfx_gap_pct: int = 0 ## While blitzing, an effect waits this % of sfx_min_gap_ms before it replays.

@export_group("Environments")
@export var env_hold_min_s: int = 0 ## Each environment holds for a random time in this range.
@export var env_hold_max_s: int = 0
@export var env_crossfade_ms: int = 0
@export var env_skip_recent: int = 0 ## The next pick skips this many most recent environments.
@export var time_of_day_weights: PackedInt32Array = PackedInt32Array() ## DAWN, DAY, DUSK, NIGHT.
@export var weather_weights: PackedInt32Array = PackedInt32Array() ## CLEAR, RAIN, SNOW, ASH, FOG, ION_STORM.
@export var weather_max_particles: int = 0

@export_group("Saves and offline")
@export var autosave_s: int = 0
@export var offline_cap_s: int = 0 ## Offline time beyond this is ignored.
@export var offline_min_s: int = 0 ## Shorter gaps catch up silently, with no summary.
@export var offline_chunk_ticks: int = 0 ## Ticks per catch-up step; steps repeat until the frame budget is spent.
@export var offline_frame_budget_ms: int = 0
@export var catchup_gap_s: int = 0 ## A frame gap longer than this (hidden tab) is caught up like offline time.

@export_group("Audio")
@export var music_crossfade_ms: int = 0
@export var default_scheme: StringName = &"" ## UI accent scheme id (Scheme colors in theme.tres) for new installs.
@export var default_glass_pct: int = 0 ## Glass panel density for new installs: 0 clear, 100 solid.
@export var music_volume_pct: int = 0 ## Defaults; players change them in the sound panel.
@export var sfx_volume_pct: int = 0
@export var sfx_voices: int = 0
@export var sfx_min_gap_ms: int = 0 ## The same effect never restarts faster than this.
@export var sfx_stack_db: int = 0 ## Each extra effect started in the same frame plays this much quieter...
@export var sfx_stack_max_db: int = 0 ## ...down to at most this much (battle-end bursts stay under full scale).
@export var rare_drop_tier: int = 0 ## Drops at or above this tier use the rare chime.

@export_group("Party")
@export var party_size: int = 0
@export var roster_max: int = 0
@export var starting_unit_id: StringName = &"" ## Used by dev runs, tests, and the balance report.
@export var starter_choices: int = 0 ## A new game offers this many random units; the player keeps one.

@export_group("Presentation")
@export var damage_number_pool: int = 0
@export var damage_number_life_ms: int = 0
@export var damage_number_rise_px: int = 0
@export var hit_flash_ms: int = 0
@export var hit_shake_px: int = 0 ## The struck sprite jiggles this much (off with reduce motion).
@export var hit_spark_pool: int = 0
@export var screen_shake_px: int = 0 ## Battlefield shake on heavy hits, when the setting is on.
@export var screen_shake_ms: int = 0
@export var boss_card_ms: int = 0 ## How long the boss intro card holds before fading.
## A boss's entrance: the fight waits this long (real time, any speed) while the boss warps in
## and its card arrives, so no blow lands on a boss that is not there yet. Presentation only.
@export var boss_entrance_ms: int = 0
@export var boss_entrance_reduced_ms: int = 0 ## The same wait under reduce motion (no warp-in to show).
## Beats (BeatQueue): how long the showing of sim events waits so the moments that matter read.
## Milliseconds at 1x; they shrink with the speed, and under reduce motion by beat_reduced_pct.
## The sim never waits on them.
@export var beat_cast_ms: int = 0 ## After a skill is called out, before its first effect lands.
@export var beat_strike_ms: int = 0 ## Between the blows of one skill.
@export var beat_turn_ms: int = 0 ## Between two turns that fall on top of each other.
@export var beat_absorb_ms: int = 0 ## After a shield soaks a blow, before the damage that got through.
@export var beat_shield_ms: int = 0 ## After a shield goes up.
@export var beat_crit_ms: int = 0 ## After a critical hit.
@export var beat_result_ms: int = 0 ## Before a battle's victory or wipe.
@export var beat_max_lag_ms: int = 0 ## No event is ever shown later than this after it happened.
@export var beat_reduced_pct: int = 0 ## Beats under reduce motion, as a percent of their length.
@export var lunge_px: int = 0 ## An attacker steps this far toward its target as it strikes (off with reduce motion).
@export var lunge_ms: int = 0
@export var hint_hold_ms: int = 0 ## A one-time hint stays up this long unless it is dismissed first.
@export var hint_gap_ms: int = 0 ## The quiet between one hint going and the next showing.
## Critical hits and triggers (Battle, TriggerDef). No fighter has critical chance or a trigger
## unless an artifact effect gives it one, so none of these touch a run without them.
@export var crit_damage_pct: int = 0 ## What a critical hit deals, as a percent of the hit (150 = half again).
@export var chain_max_bounces: int = 0 ## No chain jumps more often than this, whatever its trigger says.
@export var bleed_max_stacks: int = 0 ## The most Bleed stacks one fighter can carry.
@export var bleed_duration_ticks: int = 0 ## How long Bleed lasts after its newest stack.
@export var bleed_interval_ticks: int = 0 ## Bleed deals its damage once every this many ticks.
@export var trigger_depth_max: int = 0 ## A hit made by a trigger is one deeper; nothing fires at this depth.
@export var doctrine_unlock_ascensions: int = 0 ## From this many ascensions a save may choose its doctrine (Doctrines).
@export var log_lines: int = 0
@export var hp_warn_pct: int = 0 ## HP bar turns amber below this.
@export var hp_danger_pct: int = 0 ## HP bar turns magenta below this.


@export_group("Super bosses")
## Every this many stages a super boss guards the boss stage instead (0 = none). These
## multipliers stack on the boss ones.
@export var super_boss_every: int = 0
@export var super_hp_pct: int = 0
@export var super_atk_pct: int = 0
@export var super_def_pct: int = 0
@export var super_gold_pct: int = 0
@export var super_xp_pct: int = 0
@export var super_drops: int = 1 ## A super boss always drops this many pieces.
@export var super_min_tier: int = 0 ## Every super drop is at least this tier (best of three upgrade rolls).
## A super boss's entrance holds the fight this long (real time) for its longer arrival.
@export var super_entrance_ms: int = 0

@export_group("Manual command")
@export var defend_damage_pct: int = 100 ## Share of damage a defending unit takes.
@export var defend_atb_pct: int = 0
## What playing by hand adds while manual command is on. Never needed to progress.
@export var manual_gold_pct: int = 0
@export var manual_xp_pct: int = 0
@export var manual_boss_tier_bonus: int = 0 ## Tiers added to a boss's drop, never past Legendary.
@export var supply_boss_drop_pct: int = 0 ## Chance a boss beaten during active play leaves one supply.
@export var supply_super_drops: int = 0 ## A super boss leaves this many, for certain. ## How full a defending unit's gauge starts toward its next turn.

@export_group("Rift Incursions")
## A rift opens every rift_interval_active_s of active play, give or take the jitter percent,
## and stays open for rift_window_active_s of active play.
@export var rift_interval_active_s: int = 1
@export var rift_interval_jitter_pct: int = 0
@export var rift_window_active_s: int = 1
@export var rift_waves_min: int = 1
@export var rift_waves_max: int = 1
@export var rift_tier_max: int = 1
@export var rift_tier_power_pct: int = 0 ## Enemy HP and attack added per tier above the first.
@export var rift_second_modifier_tier: int = 1 ## From this tier a rift is fought under two modifiers.
@export var rift_cores_per_wave: int = 0 ## Void Cores per wave won, times the tier.
@export var rift_cores_clear: int = 0 ## Void Cores for the rift boss, times the tier.
@export var rift_supply_pct: int = 0 ## Chance a cleared rift leaves a supply.
@export var rift_artifact_pct: int = 0 ## Chance a cleared rift leaves an artifact.

@export_group("Gauntlet")
@export var gauntlet_unlock_ascensions: int = 0 ## Open from this many ascensions...
@export var gauntlet_unlock_bosses: int = 0 ## ...or this many different bosses beaten.
@export var gauntlet_waves: int = 1
@export var gauntlet_super_every: int = 1 ## Every this many waves the boss is a super boss.
@export var gauntlet_heal_pct: int = 0 ## Max HP a living unit regains between fights.
@export var gauntlet_step_pct: int = 0 ## Enemy HP and attack added per wave after the first.
@export var gauntlet_milestones: PackedInt32Array = PackedInt32Array() ## Waves that pay Void Cores; the first opens the trophy shelf.
@export var gauntlet_milestone_cores: int = 0 ## Paid at the first milestone; the nth pays n times this.

@export_group("Seasons")
@export var season_active_hours: int = 1 ## Active play a week's season run may be played for.
@export var season_banned_units: int = 0 ## Units the week keeps out of the recruit pool.
@export var season_thresholds: PackedInt32Array = PackedInt32Array() ## Stages that pay; the last also gives the week's scheme and a badge.
@export var season_threshold_cores: int = 0 ## Void Cores for the first threshold; the nth pays n times this.
@export var season_board_weeks: int = 1 ## Weeks the local board keeps.

## Transcendence (TranscendRules): open from transcend_min_ascensions ascensions. It pays
## transcend_fragments_per_ascension Star Fragments for each ascension spent and one for every
## transcend_fragments_stage_step stages of the deepest stage since the last one. Each
## transcendence counts as transcend_pressure_ascensions ascensions of Rift Pressure, for good.
@export var transcend_min_ascensions: int = 1
@export var transcend_min_stage: int = 0 ## And the deepest stage since the last transcendence must have reached this (0: no such gate).
@export var transcend_fragments_per_ascension: int = 0
@export var transcend_fragments_stage_step: int = 1
@export var transcend_pressure_ascensions: int = 0
@export var transcend_pressure_cap: int = 0 ## Transcendences that count toward pressure, at most: past it another adds none.

@export_group("Active play")
## The player counts as here for this long after their last input (ActivePlay); the endgame's
## systems move only while they are.
@export var active_idle_grace_s: int = 1
@export var active_hint_after_s: int = 0 ## The hint that explains the dot shows after this much active play.

@export_group("Enemy power")
## Past enemy_growth_linear_stages the stage formula compounds (EnemyScaling): every
## enemy_growth_band_stages stages multiply HP by 100 + enemy_hp_growth_pct percent and attack by
## 100 + enemy_atk_growth_pct, a part of a band counting in proportion. Defense stays linear:
## damage is subtractive, and a wall made of defense is a stalemate.
@export var enemy_growth_linear_stages: int = 0
@export var enemy_growth_band_stages: int = 1
@export var enemy_hp_growth_pct: int = 0
@export var enemy_atk_growth_pct: int = 0
@export var enemy_stat_max: int = 0 ## HP and attack stop here, so nothing downstream can pass int64.
## Rift Pressure: each ascension adds this many percent to enemy HP and attack, up to the soft
## cap; each one past it adds pressure_pct_after_cap.
@export var pressure_pct_per_ascension: int = 0
@export var pressure_soft_cap_ascensions: int = 0
@export var pressure_pct_after_cap: int = 0
## One hit takes at most this share of a boss's max HP (0 = no cap), after critical hits,
## chains, and Bleed are worked out. The safety net under the curve.
@export var boss_hit_cap_pct: int = 0
@export var super_hit_cap_pct: int = 0
@export var mythic_hit_cap_pct: int = 0
## When the fastest fighter in a battle fills its turn gauge faster than this per tick, every
## fill in the battle is scaled so the fastest fills at exactly this (0 = off).
@export var atb_fill_ceiling: int = 0
## A save from before the curve regroups at the deepest stage whose wave it beats within this
## many party rounds, found in at most rebalance_max_probes battles (Rebalance).
@export var rebalance_wall_turns: int = 1
@export var rebalance_max_probes: int = 1
## Unit mastery (MasteryRules). mastery_xp[n] is the seconds of active play in the squad that
## reach level n + 1 (rising); its length is the top level, where a unit awakens.
@export var mastery_xp: PackedInt32Array = PackedInt32Array()
@export var mastery_hp_pct: int = 0 ## Max HP per mastery level, in percent.
@export var mastery_damage_pct: int = 0 ## Damage per mastery level, in percent.
@export var mastery_skill_level: int = 0 ## The level the second skill unlocks at.
## Expeditions (ExpeditionRules): reserve units sent out for minutes of active play.
@export var expedition_slots: int = 0 ## How many may be out at once (the Constellation can add to it).
@export var expedition_level_step: int = 1 ## Every this many unit levels: +1% success and +1% haul...
@export var expedition_success_level_max: int = 0 ## ...up to this much success
@export var expedition_reward_level_max: int = 0 ## ...and this much haul.
@export var expedition_success_mastery_pct: int = 0 ## Success per mastery level, in percent.
@export var expedition_reward_mastery_pct: int = 0 ## Haul per mastery level, in percent.
@export var expedition_fail_pct: int = 0 ## What a failure keeps of the materials, gold and XP (it brings no supplies).
@export var expedition_swing_min_pct: int = 100 ## Each material amount lands between this
@export var expedition_swing_max_pct: int = 100 ## and this percent of its figure.
## Salvage and the Forge (ForgeRules).
@export var salvage_amounts: PackedInt32Array = PackedInt32Array() ## Materials a salvaged piece yields, by rarity tier (index 0 = tier 1), in its tier's grade.
@export var forge_reroll_materials: int = 0 ## A reroll: this many of the piece's grade, times (1 + its rerolls)...
@export var forge_reroll_gold_pct: int = 0 ## ...and this percent of its sale value in gold, times the same.
@export var forge_lock_cores: int = 0 ## Void Cores to hold one bonus stat through a reroll.
@export var forge_tier_materials: PackedInt32Array = PackedInt32Array() ## A tier-up from tier n (index n - 1): this many of the new tier's grade.
@export var forge_tier_gold_pct: int = 0 ## And this percent of the piece's sale value in gold.
@export var forge_tier_ups: int = 0 ## How often one piece's tier can be raised.
@export var forge_effect_cores: int = 0 ## An artifact effect reroll: Void Cores, times (1 + its rerolls)...
@export var forge_effect_materials: int = 0 ## ...and this many of the top grade, times the same.

## Returns a list of problems; empty means the config is usable.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if mod_divisor <= 0:
		problems.append("mod_divisor must be > 0")
	if dodge_min_pct > dodge_max_pct:
		problems.append("dodge_min_pct > dodge_max_pct")
	if atb_max <= 0 or atb_base_fill <= 0 or atb_min_fill <= 0:
		problems.append("atb_max, atb_base_fill, atb_min_fill must be > 0")
	if ticks_per_second <= 0 or max_ticks_per_frame <= 0:
		problems.append("ticks_per_second and max_ticks_per_frame must be > 0")
	if speed_options.is_empty():
		problems.append("speed_options is empty")
	if speed_unlock_ascensions.size() != speed_options.size():
		problems.append("speed_unlock_ascensions needs one entry per speed option")
	elif speed_unlock_ascensions[0] != 0:
		problems.append("the first speed must unlock at 0 ascensions")
	else:
		for i: int in range(1, speed_unlock_ascensions.size()):
			if speed_unlock_ascensions[i] < speed_unlock_ascensions[i - 1]:
				problems.append("speed_unlock_ascensions must never decrease")
	if boss_entrance_ms < 0 or boss_entrance_reduced_ms < 0 or boss_entrance_reduced_ms > boss_entrance_ms:
		problems.append("boss entrance waits must be >= 0, the reduced one no longer than the full one")
	for beat: int in [beat_cast_ms, beat_strike_ms, beat_turn_ms, beat_absorb_ms, beat_shield_ms, beat_crit_ms, beat_result_ms]:
		if beat < 0 or beat > beat_max_lag_ms:
			problems.append("beats must be >= 0 and no longer than beat_max_lag_ms")
			break
	if beat_reduced_pct < 0 or beat_reduced_pct > IntMath.PERCENT:
		problems.append("beat_reduced_pct must be 0..100: reduce motion shortens beats, never lengthens them")
	if dodge_roll_sides <= 0:
		problems.append("dodge_roll_sides must be > 0")
	if variance_min_pct > variance_max_pct:
		problems.append("variance_min_pct > variance_max_pct")
	if min_damage <= 0:
		problems.append("min_damage must be > 0")
	if boss_every <= 0 or enemy_count_step_stages <= 0:
		problems.append("boss_every and enemy_count_step_stages must be > 0")
	if super_boss_every < 0 or (super_boss_every > 0 and boss_every > 0 and super_boss_every % boss_every != 0):
		problems.append("super_boss_every must be 0 (off) or a multiple of boss_every")
	if super_drops < 1:
		problems.append("super_drops must be >= 1")
	if regroup_victories < 0:
		problems.append("regroup_victories must be >= 0")
	if stage_floor > start_stage:
		problems.append("stage_floor > start_stage")
	if xp_curve_base <= 0 or xp_curve_per_level < 0:
		problems.append("xp curve must be positive")
	if enemy_count_min <= 0 or enemy_count_min > enemy_count_max:
		problems.append("enemy count range is invalid")
	if shard_stage_divisor <= 0:
		problems.append("shard_stage_divisor must be > 0")
	if blitz_unlock_ascensions < 0 or blitz_speed <= 0 or blitz_sfx_gap_pct < IntMath.PERCENT:
		problems.append("blitz_unlock_ascensions >= 0, blitz_speed > 0, blitz_sfx_gap_pct >= 100")
	if auto_sell_ascensions < 0 or keep_artifacts_ascensions < 0:
		problems.append("auto_sell_ascensions and keep_artifacts_ascensions must be >= 0")
	if blitz_auto_ascensions < blitz_unlock_ascensions:
		problems.append("blitz_auto_ascensions must be >= blitz_unlock_ascensions")
	if starter_choices <= 0:
		problems.append("starter_choices must be > 0")
	if party_size <= 0 or roster_max < party_size:
		problems.append("party_size / roster_max invalid")
	if sell_base < 0 or sell_per_item_level_x100 < 0:
		problems.append("sell prices must be >= 0")
	if upgrade_step_stages <= 0 or inventory_max <= 0:
		problems.append("upgrade_step_stages and inventory_max must be > 0")
	if recruit_base_cost <= 0 or recruit_cost_factor <= 0:
		problems.append("recruit costs must be > 0")
	if opening_stages < 0 or opening_stages >= boss_every:
		problems.append("opening_stages must be 0..boss_every - 1 (the opening ends before the first boss)")
	if opening_stages > 0 and (opening_enemy_hp_pct <= 0 or opening_enemy_hp_pct > IntMath.PERCENT):
		problems.append("opening_enemy_hp_pct must be 1..100: the opening only lightens enemies")
	if opening_drop_pct < 0 or opening_drop_pct > IntMath.PERCENT:
		problems.append("opening_drop_pct must be 0..100")
	var hire_cost: int = 0
	for index: int in recruit_intro_costs.size():
		var formula: int = recruit_base_cost
		for _i: int in index:
			formula *= recruit_cost_factor
		if recruit_intro_costs[index] <= hire_cost or recruit_intro_costs[index] > formula:
			problems.append("recruit_intro_costs must rise and never exceed the formula's price for that hire")
			break
		hire_cost = recruit_intro_costs[index]
	if crit_damage_pct < IntMath.PERCENT:
		problems.append("crit_damage_pct must be >= 100: a critical hit never deals less")
	if chain_max_bounces < 0:
		problems.append("chain_max_bounces must be >= 0")
	if bleed_max_stacks < 1 or bleed_duration_ticks < 1 or bleed_interval_ticks < 1:
		problems.append("bleed_max_stacks, bleed_duration_ticks, and bleed_interval_ticks must be >= 1")
	if doctrine_unlock_ascensions < 0:
		problems.append("doctrine_unlock_ascensions must be >= 0")
	if trigger_depth_max < 1 or trigger_depth_max > 3:
		problems.append("trigger_depth_max must be 1..3: triggers must stop")
	if enemy_growth_linear_stages < opening_stages or enemy_growth_band_stages < 1:
		problems.append("enemy_growth_linear_stages must cover the opening and enemy_growth_band_stages must be >= 1")
	if enemy_hp_growth_pct < 0 or enemy_atk_growth_pct < 0 or enemy_stat_max < 1:
		problems.append("enemy growth percents must be >= 0 and enemy_stat_max >= 1")
	if pressure_pct_per_ascension < 0 or pressure_pct_per_ascension >= ascension_bonus_pct \
			or pressure_pct_after_cap < 0 or pressure_pct_after_cap > pressure_pct_per_ascension \
			or pressure_soft_cap_ascensions < 0:
		problems.append("pressure must be >= 0, below ascension_bonus_pct, and no larger past its soft cap: ascending stays a gain")
	for cap: int in [boss_hit_cap_pct, super_hit_cap_pct, mythic_hit_cap_pct]:
		if cap < 0 or cap > IntMath.PERCENT:
			problems.append("hit cap percents must be 0..100")
	if atb_fill_ceiling < 0 or atb_fill_ceiling > atb_max:
		problems.append("atb_fill_ceiling must be 0..atb_max")
	if defend_damage_pct < 1 or defend_damage_pct > IntMath.PERCENT or defend_atb_pct < 0 or defend_atb_pct >= IntMath.PERCENT:
		problems.append("defend_damage_pct must be 1..100 and defend_atb_pct 0..99")
	if manual_gold_pct < 0 or manual_xp_pct < 0 or manual_boss_tier_bonus < 0:
		problems.append("the manual bonuses must be >= 0")
	if supply_boss_drop_pct < 0 or supply_boss_drop_pct > IntMath.PERCENT or supply_super_drops < 0:
		problems.append("supply_boss_drop_pct must be 0..100 and supply_super_drops >= 0")
	if rift_interval_active_s < 1 or rift_window_active_s < 1 or rift_interval_jitter_pct < 0 or rift_interval_jitter_pct >= IntMath.PERCENT:
		problems.append("rift_interval_active_s and rift_window_active_s must be >= 1 and the jitter 0..99")
	if rift_waves_min < 1 or rift_waves_max < rift_waves_min or rift_tier_max < 1 or rift_tier_power_pct < 0 or rift_second_modifier_tier < 1:
		problems.append("rift waves, tiers, and tier power must be sane")
	if rift_cores_per_wave < 0 or rift_cores_clear < 0 or rift_supply_pct < 0 or rift_supply_pct > IntMath.PERCENT or rift_artifact_pct < 0 or rift_artifact_pct > IntMath.PERCENT:
		problems.append("rift rewards must be >= 0 and the chances 0..100")
	if gauntlet_unlock_ascensions < 0 or gauntlet_unlock_bosses < 0 or gauntlet_waves < 1 or gauntlet_super_every < 1 \
			or gauntlet_heal_pct < 0 or gauntlet_heal_pct > IntMath.PERCENT or gauntlet_step_pct < 0 or gauntlet_milestone_cores < 0:
		problems.append("the gauntlet's gate, waves, heal, step, and cores must be sane")
	var last_milestone := 0
	for milestone: int in gauntlet_milestones:
		if milestone <= last_milestone or milestone > gauntlet_waves:
			problems.append("gauntlet_milestones must rise and stay inside gauntlet_waves")
			break
		last_milestone = milestone
	if transcend_min_ascensions < 1 or transcend_fragments_per_ascension < 0 or transcend_fragments_stage_step < 1 or transcend_pressure_ascensions < 0 or transcend_pressure_cap < 0:
		problems.append("transcend_min_ascensions and the stage step must be >= 1, fragments and pressure >= 0")
	if season_active_hours < 1 or season_banned_units < 0 or season_threshold_cores < 0 or season_board_weeks < 1:
		problems.append("season hours and board weeks must be >= 1, bans and cores >= 0")
	var last_threshold := 0
	for threshold: int in season_thresholds:
		if threshold <= last_threshold:
			problems.append("season_thresholds must rise")
			break
		last_threshold = threshold
	if active_idle_grace_s < 1 or active_hint_after_s < 0:
		problems.append("active_idle_grace_s must be >= 1 and active_hint_after_s >= 0")
	if rebalance_wall_turns < 1 or rebalance_max_probes < 1:
		problems.append("rebalance_wall_turns and rebalance_max_probes must be >= 1")
	for i: int in mastery_xp.size():
		if mastery_xp[i] <= (mastery_xp[i - 1] if i > 0 else 0):
			problems.append("mastery_xp must rise from above 0")
			break
	if mastery_hp_pct < 0 or mastery_damage_pct < 0:
		problems.append("mastery_hp_pct and mastery_damage_pct must be >= 0")
	if mastery_skill_level < 1 or mastery_skill_level > maxi(1, mastery_xp.size()):
		problems.append("mastery_skill_level must be a mastery level")
	if salvage_amounts.is_empty() or forge_tier_materials.is_empty() or forge_reroll_materials < 0 or forge_reroll_gold_pct < 0 \
			or forge_lock_cores < 0 or forge_tier_gold_pct < 0 or forge_tier_ups < 0 or forge_effect_cores < 0 or forge_effect_materials < 0:
		problems.append("salvage_amounts and forge_tier_materials need entries, and no forge price may be negative")
	if expedition_slots < 1 or expedition_level_step < 1:
		problems.append("expedition_slots and expedition_level_step must be >= 1")
	if expedition_fail_pct < 0 or expedition_fail_pct > 100 or expedition_swing_min_pct < 1 or expedition_swing_max_pct < expedition_swing_min_pct:
		problems.append("expedition_fail_pct must be 0..100 and the swing a rising pair of percents")
	if growth_per_level == null or enemy_growth_per_stage == null:
		problems.append("growth_per_level or enemy_growth_per_stage missing")
	return problems
