# Idle SciFi RPG: Architecture

**Status:** v1.0 (released 2026-11-26). Design follows the interview answers. Items marked *assumed* are my defaults, listed in section 20 for confirmation. Section 21 logs where the build departs from earlier versions of this doc.
**Engine:** Godot 4.7.2 standard build, GDScript only. **Targets:** Windows desktop and web (GitHub Pages). **Repo:** `nbwillcox/IdleSciFantRPG`. **License:** all rights reserved ([LICENSE](LICENSE)).

## 1. Decisions at a glance

| Area | Decision | Why |
|---|---|---|
| Engine | Godot 4.7.2 standard build, `K:\Godot\Godot_v4.7.2-stable_win64` | C# projects cannot export to Web. The mono build is not used. |
| Language | GDScript 2.0, statically typed | Runs in the web export. |
| Renderer | Compatibility | Required for Web. |
| Web threads | Off | GitHub Pages cannot send the COOP/COEP headers that threaded builds need. |
| Resolution | 1920x1080 design; stretch `canvas_items`, aspect `expand` | Crisp on desktop; UI scales. |
| Art | ComfyUI on K: with SDXL 1.0 base and RealESRGAN x4plus | Free, local, no subscription. |
| Music | ACE-Step 1.5 through ComfyUI, shipped as 96 kbps MP3 | Free, local, no subscription. |
| SFX | Synthesized in code (`tools/gen_sfx.gd`) | Short, clean, tiny files. |
| Hosting | GitHub Actions to GitHub Pages | Static and free. |

## 2. What the game is

An endless idle roguelite with no finish line. Battles run on their own in an FF3-style active time battle: up to four active units on the left, enemies on the right.

- **Stages.** Each stage is one battle. Enemy level equals the stage number, and enemy HP and damage grow linearly with it.
- **Bosses.** Every tenth stage (10, 20, 30, ...) is a boss.
- **Wipes.** A wipe drops the stage counter by 3, not below 1. You keep levels, gear, and loot. The party then regroups: it fights that stage 3 times, and the third win pushes on. The top bar shows REGROUP 1/3, 2/3, 3/3 beside the stage, so the repeat never looks like a stall. A boss is never repeated: if the knock-back lands on a boss stage (a wipe at 13 lands on 10), beating the boss moves on and the regroup continues at the next stage.
- **Levels.** No cap. Each level adds a fixed amount to each ability score.
- **Gold.** The only currency. Each kill pays a few gold. The amount rises linearly with stage and with each ascension. Gold buys recruits and permanent upgrades; unwanted gear sells for a little.
- **Loot.** Equipment with slots and rarity tiers. Loot is the main source of stats, power, and damage.
- **Ascension.** Optional from level 50. It resets levels, XP, gear, and the stage counter to 1. It keeps recruited units, unlocked environments, and gold. Each ascension adds a permanent percentage bonus to all stats.
- **Speed.** Battles run at 1x, the pace the fight is meant to be watched at. 2x unlocks at the first ascension and 4x at the second (`speed_unlock_ascensions`). A locked speed stays in the bar, greyed, and names its unlock ("2x unlocks at Ascension 1."); so do Blitz and Auto.
- **Blitz.** Unlocked by the first ascension. One press rushes the squad through every stage up to the next boss at 16x, then play drops back to the chosen speed for the boss. The fights, rewards, and odds are the same as at any speed; only real time changes, so active play levels up faster. A wipe ends the rush. From the second ascension, AUTO starts every rush by itself, so the squad races from boss to boss.
- **Start.** The game opens on a title screen; nothing runs until the player picks Continue or New Game. A new game offers four random units; the player keeps one and the other three stay in the recruit pool.
- **Recruiting.** The permanent upgrades menu has a recruit section with 20 unique units. You start with one and can hire up to 10 in total.
- **Permanent upgrades.** The same menu sells four upgrade tracks (max HP, damage, gold, XP). They never reset, so they absorb late-game gold.
- **Skills.** Every unit has its channel's active skill, which replaces a basic attack every few turns, and its channel's passive.

Pillars: watch and steer; endless progression; sci-fantasy flavor; bright and light.

## 3. Loot

- **Slots:** weapon, armor, accessory (*assumed*).
- **Item level** equals the stage where the item drops. Stats scale linearly with item level.
- **Rarity tiers**, lowest to highest:

| Tier | Name | Color | Bonus stats rolled (*assumed*) |
|---|---|---|---|
| 1 | Common | Silver `#B8C2D6` | 0 |
| 2 | Good | Green `#7DFF5A` | 1 |
| 3 | Rare | Blue `#3DA9FF` | 2 |
| 4 | Majestic | Purple `#B26BFF` | 3 |
| 5 | Legendary | Yellow-gold `#FFE14D` | 4 |
| 6 | Glowing (artifact) | Red `#FF2E3A` | 5, plus a special effect |

- **Drops:** every battle has a chance to drop one piece. Common gear nearly always drops. Bosses drop more often and at higher tiers.
- **Opening drops:** battles in the opening (stages 1 to `opening_stages`, 5) always drop a piece (`opening_drop_pct` 100), and while a run there has no weapon at all (nobody wears one, none in the bag) its next drop is a weapon (`first_drop_slot`). From stage 6 on, the usual chance and every base apply (section 4, "The opening").
- **Stage ramp:** every 20 stages adds 25 percentage points to the chance of a drop above common, capped at 100. The ramp follows the stage, so it resets on ascension.
- **Artifacts:** red gear does not drop until the third ascension. The first artifact drop is not announced in advance. A piece is an artifact by its own data: the flag it rolled with (`special`) on a tier that carries a special effect (`Artifacts.is_artifact`). Its art, its colour, and its name never decide it; a flag on any other tier (a damaged save) is cleared on load (`Artifacts.repair`).
- **Artifact effects:** each artifact rolls one effect when it drops and keeps it (`GearItem.effect`). The eight effects are data (`ArtifactEffectDef` files in `data/artifact_effects`, listed in the catalog; id, name, kind, amount, weight), and each hooks a stat or battle rule the game already had: Overcharge +15% damage (the effect every artifact had before; weight 3), Bulwark Core +20% max HP, Quicksilver +10% turn speed, Mirage +8 points of dodge, Aegis a shield of 20% max HP at the start of each battle, Vanguard the turn gauge 50% fuller at the start of each battle (weight 2 each), Prospector +12% gold per kill and Scholar +12% victory XP while the wearer is in the active squad (weight 1 each). Effects of one kind add up across worn pieces. The roll comes from its own generator, seeded by the run and the piece (`LootRoller.effect_rng`), so the loot stream draws what it always did. An artifact with no effect id (from before effects) and a mythic relic read as Overcharge. One sentence per effect (`Artifacts.effect_text`, "Overcharge: +15% damage") is used everywhere the effect is shown: bag rows, worn cards, tooltips, comparisons, sale dialogs, loot notices, and the journal. Auto-equip scores every artifact alike (`score_special`): effects are a choice, not a ranking.
- **The journal:** `GameState.journal_bases` and `journal_effects` count the artifacts ever found, per gear base and per effect (`Artifacts.note_found`, when the drop lands; relics are left out). It records discoveries, not pieces: selling, replacing, or losing a piece changes nothing. The Gear screen's JOURNAL button opens it (`ArtifactJournal`): the 14 bases with their counts, and the effects, where one not found yet keeps its name and sentence back.
- **Bag:** holds 40 pieces. When it is full, the lowest-scoring piece that is not protected is discarded (the newcomer, when everything else is protected).
- **Protection:** the player can mark any one piece PROTECTED (`GearItem.protected`, on that piece, never on its base type; saved only when set), in the bag or worn. A protected piece is never junk and never in the artifact sale, so Sell All Junk, Sell Artifacts, both auto-sells, and a confirmed set that names it all leave it alone, and a full bag never discards it. The mark stays with the piece when a swap sends it back to the bag. Selling it by hand is refused (`Selling.sell_one` answers PROTECTED) until the player confirms that one sale in its own dialog. An ascension still resets the bag as before; what it sells from the fifth ascension on includes protected bag pieces, which would otherwise be lost for nothing.
- **Selling one piece:** every bag row has SELL for that piece at its price. An ordinary piece sells at once; a protected piece or an artifact asks first, on its own (`SellConfirm.Kind.ONE`). Worn pieces and mythic relics never sell.
- **Comparisons:** hovering (or focusing, or long-pressing) a bag row lists each stat that changes against the selected unit's worn piece in that slot, with both figures ("POWER +12 (40 to 52)"), and the effect gained, lost, or replaced (`GearCompare`). A loot notice in the battle log compares the drop with what its unit wears: the verdict by the auto-equip score and the change that matters most ("Upgrade for Vex: +12 POWER."), with the whole list in a hint on hover; the drop event carries the piece and the worn piece as they were when it dropped (`item`, `versus`). The unit is the one auto-equip would hand the piece to when auto-equip is on, otherwise the one whose score it raises most (`EquipRules.best_user`).
- **Selling junk:** one button in the gear screen sells every bag piece that would not improve any roster unit (artifacts are never junk). A piece sells for `(base + per_item_level x item level) x rarity sell %`.
- **Selling artifacts:** a second button sells every artifact in the bag (worn ones stay on); it appears once artifacts have been seen and needs a second press to confirm. The artifact sell % (3000) is 10x Legendary's, so an artifact fetches at least 10x any other piece of the same item level. Gear stat lines wrap between stats so five bonus stats never widen the gear screen.
- **Auto-sell (from the third ascension, `auto_sell_ascensions` 3):** two toggles under the gear screen's buttons, Auto-sell junk and Auto-sell artifacts, off until the player turns them on and saved with the run (`auto_sell_junk`, `auto_sell_artifacts`). When a drop lands, the sim (StageLoop) runs auto-equip first, so any upgrade is put on, then sells every junk piece and every bag artifact the toggles cover; worn pieces are never sold. Turning a toggle on also sells what it covers at once. Offline catch-up and blitz rushes sell the same way, and their gold totals count the sales. The log says "Auto-sold".

## 4. Progression and formulas

Every number lives in `data/balance.tres`. The formulas below set the shape.

**Ability scores.** Six integer scores: STR, INT, DEX, AGI, ZEAL, RES. Modifier: `mod = floor((score - 10) / 2)`.

| Score | Effect |
|---|---|
| STR | Max HP and melee damage (+ mod). |
| INT | Max Magic Capacity and caster damage (+ mod). |
| DEX | Ranged damage (+ mod). |
| AGI | Dodge % = clamp(5 + 3 x mod, 0, 40). |
| ZEAL | ATB fill speed x (100 + 8 x mod) / 100. |
| RES | Flat damage reduction = max(0, mod). Every hit deals at least 1. |

**Linear growth.** Each level adds a fixed increment to each score. No manual point allocation in v0.1 (*assumed*).

**XP.** The XP needed per level grows linearly, with no cap. The exact curve is tuned in BalanceConfig.

**Enemies.** `stat(stage) = base + k x stage` for HP, attack, and defense. Boss stages use a larger multiplier. Each enemy ability score also grows by `enemy_growth_per_stage x stage`, so party speed and modifiers cannot run away.

**Gold per kill.** `gold = base + per_stage x stage + per_ascension x ascensions`, linear in both.

**Ascension bonus.** `multiplier = 1 + bonus_per_ascension x ascensions` (*assumed*: additive stacking).

**Permanent upgrades.** Each track adds `pct_per_level` (1%) per level to party max HP, party damage, gold per kill, or victory XP. Level n + 1 costs `cost_base x (1 + cost_growth_pct)^n` (1000 x 1.2^n), rounded down each step; the first level has an intro price of 60 (see "The opening"). Geometric prices keep growth linear: with linear prices, gold, upgrades, and stage fed each other and progress ran away. Bonuses add to other percent bonuses (ascension applies first, then upgrades and passives).

**Recruit cost.** The nth hire costs `1000 x 2^(n - 1)` gold, except the first three, which have intro prices (`recruit_intro_costs` 100, 500, 1,500; the fourth hire is 8,000 as the formula always had it). Filling the roster to 10 takes nine hires if the starting unit counts toward the ten: 506,100 gold in total (511,000 by the formula alone).

**The opening** (`Opening`, all data). The first stages and the first purchases are tuned apart from the long game, so a new run earns a real upgrade inside its first minute and meets a first choice inside its first few. Nothing here reaches past the opening:
- Stages 1 to `opening_stages` (5): enemy max HP is `opening_enemy_hp_pct` (60%) of the stage formula at stage 1, rising in equal steps to 100% at stage 6. Attack, defense, gold, and XP are untouched. Every opening battle drops a piece, and a run with no weapon gets one as its first drop (section 3).
- The first level of each permanent upgrade costs 60 gold (`UpgradeDef.intro_costs`); level 2 costs 1,200 as before.
- The first three hires cost 100, 500, and 1,500.
- Measured at 1x over nine fresh runs (three starters, three seeds, hiring as gold allows): first kill and first weapon at 6 to 20 s; first hire at 2.5 to 3.6 min (first upgrade at 1.4 to 2.4 min when it is bought first); stage 5 inside 2 min; the stage 10 boss first met at 4 to 7 min and beaten at 18 to 22 min after 9 to 11 wipes; a full squad of four at 33 to 37 min; level 50 at 2 h 36 min to 2 h 52 min. Before the tuning (same runs): first kill 11 to 35 s, first hire 25 to 32 min, boss beaten at 34 to 56 min after 17 to 30 wipes, level 50 at 3 h 15 min to 3 h 50 min.

**Tuning (v0.6).** `gold_base` 8 (the first hire arrives in under 30 minutes), `xp_curve_per_level` 66 (eased from 72 when enemies gained skills), `regroup_victories` 3 (was 10 repeats, which read as a stage stuck in a loop). An idle player who hires as gold allows, then buys the cheapest upgrade once the roster is full, reached level 250 in about 7h40m-8h10m at 1x at v0.6; measured again after the regroup change (2026-11-27, seeds 1-5) it takes 8h40m-9h20m (the 1.0 build with the 10-win regroup: 8h40m-9h40m).

## 5. Stage and wipe loop

1. Start at the current stage. Enemies (1 to 5, *assumed*) appear on the right; the active party is on the left.
2. The battle runs in ticks (section 6). Each kill pays gold. Each victory pays XP to active units (100%) and reserves (50%, *assumed*) and rolls for loot.
3. Victory: the stage counter goes up by 1.
4. Wipe: the stage counter goes down by 3, not below 1. Nothing permanent is lost. The party regroups: it fights the knocked-back stage `regroup_victories` times (3), and the last of those wins advances again. Each regroup battle's `battle_start` carries a `REGROUP` flag and its number, and the top bar shows it (REGROUP 2/3). A boss victory always advances; regroup wins still owed carry to the stage after the boss, so a beaten boss is never fought twice in a row. Without a regroup, a party at its wall wipes every few battles (about 40 wipes per hour early on). Saves from builds that owed more wins are clamped to `regroup_victories` on load.
5. Idle play: stages advance automatically after a 3 s intermission (*assumed*).
6. **Blitz** (`Blitz`, from `blitz_unlock_ascensions` (1) ascensions): the BLITZ button (B / controller Y) starts a rush unless the current or next battle is a boss, a boss's fall and fanfare still hold the next stage, or time away is being caught up. The tick driver then runs at `blitz_speed` (16x; the normal speeds stop at 4x, and the speed chosen or still locked makes no difference to a rush). Battles, intermissions, rewards, and RNG are untouched: a run with a rush and the same run without one produce the same events and end in the same state, tick for tick. StageLoop marks the rush with `blitz` (the boss stage it stops in front of) and `blitz_end` (why it ended, BOSS, WIPE, or STOPPED; the stage of its last battle; its wins; an `OfflineSummary` tally) and ends it when a victory makes the boss next, on a wipe (the usual knock-back and regroup follow), when the player presses BLITZ again, or on ascending. The driver ends the frame on the tick a rush ends, so the boss's intermission and fight run at the chosen speed. A rush is never saved; leaving the run drops it.
7. **Auto blitz** (from `blitz_auto_ascensions` (2) ascensions; `Game.auto_blitz`, saved with the run's `settings`): the tick driver starts a rush by itself whenever one could start by hand, but only once a battle is under way, never in an intermission, so a broken rush's card and a boss's fall and fanfare get their moment. The squad rushes to each boss, fights it at the chosen speed, and rushes again from the next battle. A wipe breaks the rush as usual; the next one starts with the next battle. Pressing BLITZ to stop a rush also turns auto blitz off (or it would start the next one at once); turning AUTO off lets the rush running go on to its boss. Ascending keeps auto blitz on, so a new run rushes from its first battle. Turning AUTO on starts a rush at once when one can start.

## 6. Combat core

- **Ticks:** 10 per second at 1x; 2x and 4x run 20 and 40 per second. The sim does not depend on frame rate.
- **Speeds unlock by ascending** (`SpeedRules`, `speed_unlock_ascensions` 0, 1, 2 for `speed_options` 1, 2, 4): every run starts at 1x, `Game.set_speed` refuses a locked speed, and a stored speed the run has not unlocked falls back to the fastest unlocked one at or below it. The chosen speed only paces the tick driver's real time. Offline catch-up (elapsed seconds x `ticks_per_second`) and blitz rushes (`blitz_speed`) never read it, so gains per tick, offline totals, and the rush rate are the same at every speed.
- **ATB:** integer gauge 0-1000. Each tick adds `base_fill x zeal_pct / 100`, with `base_fill = 40`. At 1000 the unit takes a turn and resets to 0.
- **Turns:** a unit's active skill fires on every `every_turns`-th turn (no randomness in when); other turns are basic attacks. A healing skill waits for a hurt ally and attacks instead.
- **Targets:** the party attacks a random living enemy; enemies attack a random living active party member.
- **Hits:** roll 0-99. A roll under the dodge % is a dodge. Otherwise `raw = (power + channel_mod + gear) x damage %`, times the skill's percent for skill hits, scaled 90-110%, minus RES reduction, minimum 1.
- **Events:** dictionaries `{kind, tick, src, dst, value, flags}`. Spawn, drop, recruit, and unlock events also carry `def` (the definition id). Views consume them; the sim never references visuals.
- **Shown events:** every sim event goes out twice. `Events.sim_event` carries it the instant it happens (rules and tallies listen there); `Events.show_event` carries the same events in the same order at the moment each is to be shown, paced by `BeatQueue` (section 12, "Beats"). Everything that draws or sounds an event (the battle view, Audio, the blitz callout) listens to `show_event`, so picture and sound stay together. The sim never waits on it.
- **ATB gauges** are not events: `Events.atb_updated` sends one reused `PackedInt32Array` per frame.
- **Skill events:** `skill` (user, with `def` = skill id) precedes the skill's hits; `heal` carries the healer, the target, and the HP restored. A stage event carries a `REGROUP` flag while the party is regrouping; a regroup battle's `battle_start` carries the flag and `regroup` (which fight, 1 to `regroup_victories`). A boss met during a regroup is unmarked.
- **Determinism:** integer math and named RNG streams stored in the save.

**Skills (v0.4).** `SkillDef` holds a kind (active or passive), a channel, `every_turns`, and a list of `SkillEffect`s. Every number lives in the data files.

| Channel | Active | Passive |
|---|---|---|
| Melee | Cleave: every 3rd turn, hits every foe for 60% | Bulwark: +15% max HP |
| Ranged | Twin Shot: every 3rd turn, two hits on random foes at 80% | Quickdraw: battles start with the ATB gauge half full |
| Caster | Mending Pulse: every 4th turn, heals the most-hurt ally (by HP share) for 200% of the caster's raw attack | Attunement: +15% damage |

**Enemy skills (v0.6).** Enemies use the same SkillDef system. A reactive active (`hp_below_pct` > 0) fires once per battle, after the turn in which the user's HP first drops below that share. Two effect kinds exist for this: `SELF_DAMAGE_PCT` (enrage for the rest of the fight) and `SUMMON` (call `hits` copies of an enemy into never-used enemy slots; they count as alive at once and act from the next tick, and every enemy on the field must fall for a victory).

| Enemy | Skills |
|---|---|
| Scrap Drone | Scatter Fire: every 4th turn, two shots at 55% |
| Rift Hound | Pounce: starts battles with the ATB gauge 40% full |
| Hex Turret | Hex Burst: every 4th turn, hits every party member for 45% |
| Brass Golem | Riveted Plating: +25% max HP |
| Null Warden (boss) | Void Sweep: every 3rd turn, 70% to every party member. Rift Call: below 60% HP, once, calls two Scrap Drones. Null Fury: below 30% HP, once, +40% damage |
| Spark Wisp (from stage 6) | Static Rush: starts battles with the ATB gauge 60% full |
| Glass Wraith (from stage 16) | Shard Storm: every 4th turn, three shards at 40% |
| Cog Knight (from stage 26) | Piston Cleave: every 3rd turn, one blow at 160% |
| Rift Leech (from stage 36) | Siphon: every 4th turn, heals the most-hurt enemy for 160% of its attack |
| Clockwork Colossus (boss) | Piston Slam: every 3rd turn, two slams at 90%. Bulwark Protocol: below 70% HP, once, a shield worth 30% of max HP. Overclock: below 35% HP, once, +30% damage and a 15% shield |

**Bestiary (v0.7).** Regular enemies join the spawn table at their `min_stage`, so new foes arrive as the run deepens. Bosses take turns in catalog order (stage 10 the Null Warden, 20 the Clockwork Colossus, 30 the Warden, ...). `SHIELD` gives the user a shield of pct % of max HP that soaks damage before HP (`shield` and `absorb` events; a thin bar over the HP bar shows it).

## 7. Units and roster

- **Pool:** 20 unique units, all listed in the recruit section.
- **Roster:** up to 10. You start with one, picked from `starter_choices` (4) random units on the title screen (`Recruiting.starter_choices`, seeded by the new run's seed). The rest stay hireable. Hires are permanent. Every starter reaches level 250 in roughly 6.5-8.5 hours at 1x, so the pick changes the pace, not the outcome.
- **Identity:** each unit has a fixed stat spread that leans toward one channel (melee, ranged, or caster), plus a flavor look from one of four flavors: gun magic, magitek, magical engineering, or steampunk. Each unit carries its channel's active and passive skill (section 6).
- **Party:** up to 4 fight at once. The rest are reserves.

## 8. Ascension

- Available from level 50. Optional. Levels keep climbing with no cap if you don't ascend.
- **Resets:** levels, XP, gear, and the stage counter (to 1).
- **Artifact keeping (from the fifth ascension, `keep_artifacts_ascensions` 5):** confirming an ascension first sells every bag artifact and every junk piece for gold, then resets as usual but leaves worn artifacts on their units. Ordinary pieces a unit could use still reset. The rule checks the count before it rises: it applies once you have ascended five times, so the fifth ascension itself still resets worn artifacts and the sixth is the first to keep them. The Ascension screen says what it will sell and for how much; before the unlock it says when it starts.
- **Keeps:** recruited units, unlocked environments, gold, permanent upgrades, and the ascension count.
- **Effects:** each ascension adds +10% to all stats and +25% to all XP earned (`ascension_bonus_pct`, `ascension_xp_pct`, additive). Red artifacts begin dropping at the third ascension.
- **Rift Shards (v0.8):** ascending pays 1 shard per `shard_stage_divisor` (10) stages the run pushed past where it began, so a skip from Rift Momentum never pays twice.
- **Rift Perks (v0.8)**, bought with shards and kept forever (prices grow geometrically and always rise):

| Perk | Per level | Cap |
|---|---|---|
| Rift Insight | +10% XP | none |
| Rift Momentum | new runs start 5 stages deeper (never past best stage minus 3) | 20 |
| Veteran Drills | units start new runs 3 levels higher (never past level 49) | 15 |
| Rift Tithe | +5% gold per kill | none |
| Long Watch | +1 hour of offline progress | 4 |
| Treasure Sense | +3% chance a drop rolls above common | 10 |

- **Why ascend:** levels grow without limit, so ascension has to speed up the next run, not just add stats. With runs of 2-4 hours, an idle player who ascends reaches stage 2,000-3,800 by hour 20 against about 2,000 for one who never ascends (balance report `--ascend_every_min`). Over 30 hours with a fixed 3-hour rhythm the ascender leads through hour 25 (stage 2,337 vs 1,232 at hour 15), draws level by hour 30 (3,070 vs 3,189), and wipes far less (200 vs 1,738); longer runs pay better as bonuses stack.

## 9. Environments and time

- An environment is a background plate with a time of day, a weather type, and a music family.
- A hold timer of 10 to 20 minutes (random, from BalanceConfig) runs. When it ends, the next environment is chosen by weight, skipping the last three used. The change is a 2.5 s crossfade.
- Time of day and weather are random per environment and cosmetic in v0.1 (*assumed*).
- Weather: rain, snow, ash, fog, ion storm. Uses CPUParticles2D with capped counts.

## 10. Story and text

Light lore. Short flavor text on units, environments, and ascensions. No cutscenes, dialogue trees, or voice.

## 11. Audio

- Music is generated locally with ACE-Step 1.5 in ComfyUI. Sound effects are synthesized in code by `tools/gen_sfx.gd`.
- One boss battle track plus two tracks per environment family (city, wilds, forge, arcane). Track list in `data/audio.tres`.
- No third-party music or sound packs.
- Format: music 96 kbps MP3 (no Vorbis encoder is available locally); SFX 16-bit stereo WAV at 44.1 kHz (imported as QOA).
- **Sound effects (effects and sound pass).** `gen_sfx.gd` renders every effect, menu cue, and the fanfare in stereo at 44.1 kHz from layers: sine, triangle, saw, square, noise, FM, inharmonic metal partials, grain sparkle, and sparse crackle. Each layer has exponential pitch and amp envelopes, a swept state-variable filter (low, high, band pass) or a bank of vowel formants (choir), unison voices detuned and spread across the stereo field, a pan that can sweep (a slash passes from left to right), noise decorrelated between the channels, and optional sample-rate and bit crushing. The mix is saturated, then given early reflections, a ping-pong echo, a stereo Freeverb-style hall with pre-delay, and a high shelf of air, matched for loudness (loudest 50 ms of both channels, bass-weighted, 3 dB of mix headroom), and rounded off by a soft clipper that never passes -3 dBFS (transient-heavy sounds may push up to 4 dB into it, so a crack does not hold its body down). Tonal parts are tuned to D major so overlapping sounds agree.
- **Attacks sound by attacker.** `SfxRouter` (`src/fx/`) learns who each combatant id is from the battle's spawn events. Party units: melee `slash` (an energy-blade swish sweeping across the field into an impact, a ringing shing, and a sizzle), ranged `gunshot` (a mechanical click, a crack, a punchy body and sub kick, a faint energy zing, and a wide slapback tail), caster `spell` (a rising FM sweep into a soft impact, then a bell chord with sparkle that echoes from side to side). Regular enemies: melee `enemy_strike` (a swipe from the right into a crunch with a bony crackle), ranged `enemy_zap` (a falling laser with a ring-modulated edge), caster `enemy_hex` (a reverse swell into a dark FM hex); bosses `boss_slam` (a whoosh into a colossal slam with debris raining across the field). A dodge plays the attacker's sound plus a whiff. Skill cues follow the skill's first effect kind: area `skill_sweep`, multi-hit `skill`, heal `heal`, shield `shield`, summon `summon`, enrage `enrage`. Shields soaking a hit play `absorb`; KOs play `ko_enemy` or `ko_party`. The maps live in `data/audio.tres`.
- **Boss fall.** A boss's KO and its victory play no `ko_enemy` or `victory` jingle; the defeat sequence (section 12) sounds itself: `boss_crash` on each crash (white-noise smash, metal crunch, thud, sizzle), `boss_rumble` when the burn starts (a 2.4 s low rumble that swells with growing crackle, the bed for what follows), `boss_burst` on every second rolling explosion (set left, center, or right) until the charge, `boss_charge` as light gathers (a 0.55 s reverse swell that peaks exactly on the blast), and `boss_explode` for the final blast (a crack, a deep sub drop, a long rumble, debris crackling across the field, metal rings, a long hall tail). The music fades out at the fall and stays quiet; when the sequence ends, the boss fanfare plays on the Music bus (`boss_fanfare.wav`, about 5 s, an original tune in D major synthesized by `gen_sfx.gd`: an FM brass lead in unison with an opening saw brass, a wide detuned saw section, timpani and a roll, a choir on the turn and the last chord, a cymbal swelling into a crash, bells, and a hall; kept in the main pack so the web build has it at once). After it, the environment's music returns; any new battle ends the fanfare and restores the right music.
- **Variety and mix.** Attack, dodge, absorb, and enemy-KO sounds have 2-3 variants, grouped in an `AudioStreamRandomizer`; Audio picks a variant itself (never the last one), with up to 4-8% pitch and 1-2 dB volume spread, so web sample playback only sees plain WAVs. The same effect never restarts within 70 ms, ten voices are shared, and each extra effect started in the same frame plays 2 dB quieter (at most 8 dB), so battle-end bursts stay under full scale. **Voices:** an effect takes a voice that has finished; when all ten are busy it may take over one whose effect matters no more than it does (`AudioCatalog.sfx_priority` in `data/audio.tres`: boss cues, an artifact, and an ascension 3; skill cues, level-ups, victory, wipe, a hire, and a rare drop 2; falls, a shield's soak, a boss's blow, drops, and clicks 1; ordinary hits, dodges, and gold 0), least important first and nearest its end, and it is skipped when every voice holds something that matters more. Before, the next voice in turn was taken whatever it was playing: replaying ten minutes of a four-unit fight, that cut 89 of 551 cues short at 1x, 369 at 2x, and 427 of 541 at 4x; now none are cut, and at 4x 45 of 3,387 effects are skipped instead (none at 1x or 2x). The fanfare has its own player on the Music bus and never competes for a voice. The Master bus ends in a hard limiter on desktop (web sample playback skips bus effects); in the reel's 2x fight the unlimited web mix only goes over full scale on the densest boss turns (under 1 dB, 25 samples in 45 s). On the web, Audio decodes every effect and the fanfare at boot (about 0.2 s, `AudioServer.register_stream_as_sample`), since sample playback otherwise decodes a sound on its first play and the larger stereo files hitched a frame. `gen_sfx.gd -- --reel` renders `build/sfx_preview/sfx_preview.wav` in stereo: every sound, rapid-fire repeats, a boss fall cued on the defeat sequence's own beats into the fanfare, and a real fight routed and mixed the way Audio does it.
- Tracks are referenced by path (`MusicTrackDef.stream_path`), not embedded. The web build ships music as a second pack, `music.pck` (export preset "Web Music"), which Audio downloads after boot and mounts with `ProjectSettings.load_resource_pack`; music starts as soon as it arrives. The desktop game reads the files directly.

## 12. Visual language

Painted, high-detail digital art with bright neon lighting and hard sci-fi silhouettes.

| Token | Hex | Use |
|---|---|---|
| INK | #0B0F1E | Base background |
| PANEL | #141B33 | Panels |
| TEXT | #FFFFFF | Primary text |
| TEXT_2 | #C9D6FF | Secondary text |
| CYAN | #00F0FF | Party, ATB gauges |
| MAGENTA | #FF2E9A | Enemies, damage |
| AMBER | #FFB000 | Gold currency |
| LIME | #7DFF5A | Healing |

- Rarity colors are in section 3.
- Body text: at least 7:1 contrast against INK. Accent colors are for graphics and large labels.
- Fonts (SIL OFL): Orbitron for headings and the logo, Rajdhani for UI; tracked small caps for section labels.

**Holo glass UI (v0.5).** Minimal, light, and fast:
- **Glass panels** (`src/fx/glass.gdshader`, drawn by `GlassPanel`): a frosted blur of whatever is behind (a 16-tap golden-angle spiral rotated per pixel, on a mip level where the platform builds one; WebGL builds none, so the spiral does the work), tinted toward INK by the player's glass density, with a hairline accent border, corner brackets, faint screen-fixed scanlines, a soft top sheen, and a slow diagonal sweep. Menus and the title menu use this frosted glass. The always-visible top bar and log use `glass_solid.gdshader` (the same look with a translucent tint and no screen read), so a battle with no menu open makes no screen copies at all, and at most one frosted panel is visible at a time (the title menu hides while Settings or Backup is open).
- **Controls:** thin-outline buttons that fill with the accent on hover; nav buttons with an accent underline; title buttons with an accent bar; hairline sliders and accent toggles (drawn by UiTheme so they follow the scheme); slim rounded bars with a soft glow.
- **Icons:** hand-drawn SVG line icons in `assets/ui/icons/` (no third-party assets). Gear pieces show painted art instead (section 18, "Gear art"), falling back to their base's line icon.
- **Field:** holographic ground rings under units (accent for the party, magenta for enemies), a top and bottom vignette, small accent skill callouts, and floating numbers that stack instead of overlapping.
- **Accent schemes:** CYAN (default), AZURE, VIOLET, EMERALD, ICE, stored as `Scheme` colors in theme.tres. Picking one recolors every theme color and style box that uses the current accent (alpha kept), plus the glass shader and the toggle and slider icons. Magenta (enemies), amber (gold), lime (healing), and rarity colors never change.
- **Title screen:** a random environment plate drifting slowly, holo dust, the holographic logo (`holo_text.gdshader`), and a glass menu: Continue (with stage, level, and roster), New Game (two presses when a save exists), Settings, Quit (desktop only).
- **Settings** (title and in game): music and effects volume; accent scheme and glass density; screen shake on heavy hits (off by default), damage numbers, reduce motion, full screen (desktop). In game it also offers Save and Exit to Main Menu and a two-press Reset Save; on the title screen, a two-press Erase Save.
- Feedback: 80 ms white flash on hit, a 2 px jiggle of the struck sprite (off with reduce motion), pooled damage numbers (pool of 64) that pop in from 1.45x and settle (off with reduce motion). A fallen unit flashes white, then fades to a ghost over 0.45 s. Enemies warp in: drawn up from the ground behind a magenta scanline band (`flash.gdshader`'s cut run backward), over 0.35 s, a boss over 1.1 s, an enemy summoned mid-fight over 0.5 s out of a portal (reduce motion shows them at once). Red artifacts get a subtle glow.
- **Beats** (`BeatQueue`, owned by `Game`): the sim resolves a whole turn in one tick, so a cast, every blow it deals, the falls, the gold, and even the victory used to appear in the same frame, and the cast was lost under its own hits. Shown events now come out in order with short beats between the moments that matter (balance, milliseconds at 1x): `beat_cast_ms` 200 after a skill is called out, before anything it does shows; `beat_strike_ms` 70 between the blows of one skill; `beat_turn_ms` 60 between two turns that fall on top of each other; `beat_absorb_ms` 90 after a shield soaks a blow, before the damage that got through; `beat_shield_ms` 150 after a shield goes up and `beat_crit_ms` 120 after a critical hit, before the next blow or cast; `beat_result_ms` 120 before a victory or wipe. Blows, casts, and results wait for beats; a fall, gold, XP, or a drop shows with the action it belongs to. An event with nothing ahead of it shows at once, so a quiet fight is not delayed. Beats divide by the speed (half at 2x, a quarter at 4x), run at `beat_reduced_pct` (50%) under reduce motion, and vanish (everything shows at once) in a blitz rush, during catch-up, and while the driver is stopped; no event ever waits more than `beat_max_lag_ms` (600 at 1x), past which beats give way. Presentation only: nothing is reordered or dropped, the ticks keep their pace, and the same run comes out with or without beats. A boss battle's start and a boss win also wait for the queue to empty before the next tick, so the view's hold is in place before the fight moves on.
- **Strike step:** the attacker steps `lunge_px` (26) toward its target and back over `lunge_ms` (240) as it strikes (a boss 1.6 times as far), so every turn shows who took it; a dodge still shows the swing, and a shield's soak and the damage behind it are one step. Off with reduce motion; the fallen do not step.
- **Effects are light** (`FxDraw`): every hit, skill, and boss effect is drawn from three soft white textures built from gradients on first use (a glow, a solid spark, and a wide and a thin ring; no image ships), tinted and added, so light builds up where effects overlap. Quads are reused, so drawing allocates nothing; `FxPool` keeps a fixed pool of effects per control and works out each effect's spark flights from its age alone. Effects scale with the art they land on (its height over a regular unit's 190 px, 0.7 to 1.5).
- **Hit sparks** (`HitSparkPool`, a pool of 24): the shape follows the attacker, matching its sound. Ranged: a white-hot core, an anamorphic flare, a diagonal glint, a quick thin shock ring, and ricochet sparks thrown back toward the shooter. Melee: a tapered blade of light drawn along a bowed arc through the target, its tail following, with a soft glow, a white cutting edge, an afterimage just inside it, a contact flash, and sparks flung along the cut. Caster: a bloom with a shaft of light, a shock ring, a hexagram sigil turning as it grows, and motes spiraling out. Boss: a big core and halo, a double shockwave, six rays, a level flare, and heavy sparks falling away. A shield soak flashes a hexagon shell with honeycomb spokes. A fall (not a boss's) bursts into a flash, two rings, sparks, and shards of light drifting up. Accent color for party attacks, magenta for enemy attacks (a fall takes the fallen side's color).
- **Skill and status effects** (`SkillFxPool`, a pool of 24, drawn under the hit sparks): a skill lights a hexagram sigil turning on the ground at the user's feet with a pillar of light and lifting motes (accent for the party, magenta for enemies); an enrage flares red with a shockwave, a ground ring, and rising flames; a heal blooms lime with a cross glint and motes climbing the body; a shield draws a hexagon barrier with a honeycomb inside and a band of light sweeping up; a level-up raises a pillar of light with rings climbing it and golden motes; a summoned enemy steps out of a tall rift ring with motes swirling into it; gold glints in amber where an enemy fell.
- **Boss intro card** (`BossCard`): when a boss spawns, a dark band with magenta hairlines fades in across mid-field: "WARNING // STAGE n BOSS", the boss's name, and its flavor line. It holds 1.6 s, then fades; it never blocks clicks, and the next battle clears it. Reduce motion drops its slide. When a boss's fall ends, the same card returns in amber while the fanfare plays: "STAGE n // BOSS DEFEATED", VICTORY settling from slightly larger (still under reduce motion), and "<boss> has fallen."; it holds 2.6 s.
- **Boss entrance:** a boss battle's first tick ends its frame, and the battle view holds the tick driver for `boss_entrance_ms` (1.3 s; `boss_entrance_reduced_ms` 0.5 s under reduce motion, where the boss is simply there) while the boss warps in and its card arrives. Real time at any speed, so no blow lands on a boss that is not on the field yet; like every hold, it changes no result.
- **Bosses loom:** a boss draws 2.5 times a regular enemy's size, standing low in the front enemy column (its slot moves there for the fight, so the art fits under the top bar and summoned adds stand beside it), over a doubled ground shadow, with a soft red aura that pulses and a slow breath from its feet. Reduce motion stills the aura and stops the breath.
- **Boss defeat** (`BossDefeatFx`, after the 16-bit RPG boss deaths, as in StickDoosh, staged as a finale): when a boss falls, two crashes 0.45 s apart (the boss flashes to a white silhouette, light blooms from it over the screen, a thin shock ring and a spray of sparks fly out, the field jolts); from 0.9 s the boss trembles and burns red (`flash.gdshader` `burn`) while god rays wheel out from it, brightening as it goes, and from 1.3 s to 3.2 s it dissolves from the top down behind a hot scanline band with a white-hot edge (`dissolve`), embers lifting off the cut, under rolling fireballs every 0.11 s (each a white core in three billowing lobes of fire with a red halo, a thin shock ring, and falling sparks) and a pulsing red wash; from 2.75 s rings of light close in on it and its core swells; at 3.3 s the final blast: five big fireballs, a flash, a shockwave that crosses the whole field in 0.9 s and bends the picture at its front with a slight color split (`shockwave.gdshader`, a screen read only while it runs), a ring along the ground, a pillar of light shooting up, the rays flaring, a rain of sparks and embers, and an afterglow that fades over 1.4 s. The wash fades and the sequence ends at 3.8 s; its sparks and afterglow play out under the fanfare. Its name and bars fade over 1.2 s. Then the fanfare plays and the victory card shows. Reduce motion keeps the burn, dissolve, fireballs, and light but drops the screen flashes, jolts, the tremble, the bending shockwave, and the turning of the rays. A new battle (ascension, catch-up) cancels it.
- **The next stage waits:** a boss win ends that frame's ticks, and the battle view asks the tick driver to wait in real time (any speed): `Game.hold()` for the defeat sequence, and `Game.hold_through()` for the sequence and the fanfare together. `hold_through` waits until what is left of the sequence equals the intermission still to run at the speed of the moment, then lets that intermission run under the fanfare's end, so the next battle starts as the fanfare ends even when the player changes speed while it plays (before, a faster speed picked mid-fanfare cut it off). The hold is presentation only: ticks and results are the same with or without it, and offline catch-up never holds. A hold ends with the battle screen that asked for it (`Game.stop()` and `Game.start()` clear it).
- **Screen shake** (setting, off by default): a light 6 px, 240 ms shake of the battlefield when a boss lands a blow, and at each crash and the final blast of its fall. Never with reduce motion.
- HP bar: lime; amber below 50%; magenta below 25%.
- **Layout:** the battlefield is a fixed 1920x1080 box centered in the window, so 4:3, 16:10, and ultrawide windows keep the formation; the top bar and log stretch to the edges. When the menu would run into the gold readout (4:3 windows), the top bar's nav buttons keep only their icons, named by their tooltips. Floating numbers never rise into the top bar.
- **Mobile layout (v1.1):** phones and tablets get their own layout; desktop is unchanged. The `Layout` autoload reads the window once per resize (on the web also the page's CSS size, its pointer type, and the safe area from the `#safe-probe` element in `web/shell.html`) and emits `changed`; views read it instead of measuring the window.
  - **Who gets it:** a touch-first page (coarse pointer) with a short side under 1000 CSS px (under 600 is a phone, `COMPACT`; otherwise a tablet, `REGULAR`), and any page under 500 CSS px on its short side. Desktop builds only on `--layout=mobile` (the web also reads `?layout=`). Everything else is `LARGE`: the 1920x1080 canvas as before.
  - **Canvas:** the mobile layout swaps the stretch base for a square one, so the short side of the screen is always `compact_base` (540) or `regular_base` (720) logical pixels and the long side follows the screen. One logical pixel is 0.67 to 0.8 CSS px on phones, so the game's own sizes come out thumb-sized, and each screen reflows for the narrow canvas instead of shrinking the desktop picture.
  - **Tokens** (theme.tres `Mobile` constants, logical pixels):

    | Token | Value | Use |
    |---|---|---|
    | compact_base | 540 | A phone's short side |
    | regular_base | 720 | A tablet's short side |
    | touch_min | 72 | Smallest side of anything tappable (48 CSS px on a 360 px phone) |
    | touch_primary | 84 | Primary actions: the dock, Resume, Ascend, Begin (56 CSS px) |
    | font_min | 22 | Smallest text (14.7 CSS px on a 360 px phone) |
    | margin | 16 | Screen-edge padding |
    | narrow_max | 900 | Under this much safe width, side-by-side panel columns stack |

  - **Enforced centrally:** on the mobile layout `Layout` raises every theme font below `font_min`, grows every button to `touch_min` on both sides and every slider to that height as it enters the tree (the control's own size is kept and comes back on desktop), and draws the toggle and slider grabber 1.5 times larger. UI icons are redrawn at 2.5x from their SVG text (`IconSources`, which a test keeps equal to the files), since a phone shows them larger than their 32 px import.
  - **Safe area:** the canvas runs under the notch and the home indicator (`viewport-fit=cover`); every control stays inside `Layout.safe_rect()` and backgrounds bleed past it.
  - **Battle, upright:** a status strip on top (stage, with the BOSS or REGROUP chip under it; gold; the pause button), the action dock at the bottom (Gear, Upgrades, Ascend, one speed button that steps through the speeds, Blitz, Auto; icon over word, theme type `DockButton`), and the log as a one-line ticker above the dock that a tap opens. Enemies stand above (a back pair, then a front three with the middle one forward; a boss in the middle) and the party below (front pair, back pair). The dock drops its words only when six buttons would not fit.
  - **Battle, sideways:** one top bar (stage, gold, the actions, pause), the ticker at the bottom, and the desktop formation scaled to fit between them.
  - **Scaled field:** the field is scaled about its middle, so effects, numbers, and the boss's fall follow it. Unit names grow back to `font_min` on screen and the bars thicken; floating numbers shrink with the field but never under `font_min`. The boss card and blitz callouts narrow to the screen and shrink a long title to fit.
  - **Pause menu** (`PauseView`): the strip's pause button opens Resume, Gear, Records, Settings, Keyboard and Controller, and Save and Exit; Records and Settings leave the bar for it (their hotkeys still work). While it is open `Game.paused` stops the tick driver; like `hold()`, that is presentation only and results are the same.
  - **Panels:** the frame fills the safe area and the body scrolls as one page; lists that scroll on their own on desktop grow to their content instead. Rows built with `OverlayPanel.flow_box()` stack into columns when the layout is narrow. Gear shows first names so two unit buttons fit a row (its action row sits under the unit buttons on every layout, so selling never needs a scroll); Backup gains Paste from clipboard; Settings gains Reduce effects and Vibration.
  - **Title and starter pick:** the logo and menu center in the safe area (side by side on a phone held sideways); the starter cards become a scrolling list with Back and Begin fixed below.
  - **Touch** (`TouchTips`): holding a finger on anything with a tooltip shows it above the finger (and cancels the click); dragging a list scrolls it wherever the drag starts, with a glide after a flick (the engine alone only scrolls from bare list background). The web shell turns off the long-press menu, text selection, and overscroll on the canvas.
  - **Haptics:** a short vibration on button taps and tips, a longer one on an artifact, a boss's fall, and an ascension, through the web vibration API; off with the Vibration setting and silent where the browser cannot vibrate.
  - **Reduce effects** (setting, shown on the mobile layout, on by default on phones): menus use the plain glass with no screen read, and weather particles and blitz streaks are off. A system "reduce motion" preference starts Reduce motion on at first launch.
- **Ascension chamber (v1.2):** the Ascension screen has its own fixed palette (theme.tres `Rift` colors; the accent scheme never recolors it) and look (`RiftStyle`): a nearly opaque obsidian frame, 90% of the window wide up to 1728 x 1012, with bevelled corners and a faint teal edge over a darker veil; Orbitron only for headings, Rajdhani for text and figures.

  | Token | Hex | Use |
  |---|---|---|
  | BG | #070D17 | Frame |
  | PANEL | #101827 | Cards, buttons |
  | BORDER | #284351 | Outlines, rules, empty pips |
  | TEAL | #35E7C0 | Headings, actions, next values |
  | VIOLET | #B46BFF | Rift Shards |
  | AMBER | #E7B65A | Resets, the artifact milestone |
  | TEXT | #F3F6FF | Primary text |
  | TEXT_2 | #B4C2D6 | Secondary text, disabled labels (9.8:1 on PANEL) |

  - **Header:** emblem, ASCENSION and a subtitle, the ascension count, the Rift Shards on hand, and close. What ascending would pay shows only in the summary: a projection never counts as spendable.
  - **Rift Perks** (two thirds of the width, three columns by two rows; `PerkCard`): icon (eye, chevrons, shield, coins, hourglass, crystals), name, rank (`LV 5 / 20`, or `LV 9` with no cap), pips only for a capped perk (exactly level of max lit), the effect per rank, the limit the rules apply (best stage minus 3, level 49, 12 hours), the total now and after the next rank from the rules' own functions (`PerkText`; a total the limit holds back says `(cap)`), and the buy area: UPGRADE, a shard, and the price, then Available, Insufficient shards, Upgrading…, or Maximum rank reached in words. A purchase goes through `Game.buy_perk` (the price is checked again and spent once), saves at once, locks the button for 0.35 s (a double click buys one rank), and pulses the card (not under reduce motion).
  - **Next ascension** (one third): III to IV, the shards it pays with its rule, all-stat and XP bonuses NOW and AFTER, RESETS and KEEPS (icons and words, not only color; with the artifact exception once it applies), the ascension V milestone (LOCKED with when it starts, or ACTIVE with what sells first and for how much), the highest level against the requirement with its percent, Ascend, and the reason it is locked. Ascend opens a confirmation (`AscendConfirm`): what it pays, where the new run starts (level and stage from the perks), what stays, and the artifact rule; Confirm ascends once, Cancel and Esc change nothing. The lore line for the next ascension closes the screen. The emblem's glow breathes (not under reduce motion).
  - **Mobile layout:** the count and shards drop under the title, the summary comes first (rewards, bonuses, requirement, Ascend) with what resets and stays folded behind SHOW WHAT RESETS, then the cards in as many columns as fit (one on a phone held upright, two on a tablet, three on a phone held sideways, whose summary splits into two blocks side by side).
- **Gear and Upgrades (v1.2):** both screens join the Ascension chamber's family through `RiftPanel` (the chamber's frame, veil, and header: emblem, title over a subtitle, chips, a currency readout, Close) and share `RiftKit` (section heads, chips, notices, tiles, tab buttons), `RiftSwitch` (an on/off setting that says ON, OFF, or LOCKED in words beside its pill; a CheckButton, so its checked value is what keys and assistive tech see), and `RiftPriceButton` (caption, coin, short price; a short lock after a purchase). Gear: one tab per roster unit (a grid that wraps), about two thirds inventory (ALL / WEAPONS / ARMOR / ACCESSORIES filters and a sort, `GearSort`, that change only the list; ties fall back to the uid), one third the selected unit on a teal platform with its three worn pieces (`GearSlotCard`; the artifact line comes from the item's own flag), and a management footer with the automation switches (run settings for the whole squad) and the bulk sales. Each bag row (`GearRow`) shows its score change against the selected unit's worn piece in that slot: the auto-equip score (`GearMath.item_score`), with its sign and the word HIGHER, LOWER, or EQUAL, never color alone. Each row also carries its piece's own actions: EQUIP, a PROTECT toggle (a lock; the row then says PROTECTED in words and its picture carries a small lock), and SELL; an artifact's badge names its effect and its sentence sits under the stats. The worn cards have the PROTECT toggle too, under the picture. JOURNAL, beside the sort, opens the artifact journal. Rows are reused per piece, so focus and scroll stay put as loot lands. Bulk sales and turning on auto-sell for artifacts confirm first (`SellConfirm`, keys start on Cancel); the dialog shows the exact pieces and gold, sells exactly that set, and shows new figures instead of selling when the bag changed meanwhile. Upgrades: the four tracks two by two (`UpgradeCard`: level, bonus now, price, and Available, Need N gold, or Insufficient gold in words; the shortfall is exact, shown in full digits under 100,000), the owned roster (`RosterTile`, ACTIVE or RESERVE in words; a full party or the last active unit disables the button and says why), and recruitment (`RecruitRow` with a DETAILS toggle for the flavor text and skills, the next hire's price, and a notice that tells a full active party, where hires join the reserve, from a full roster). Mobile: sections stack; on Gear the sales and switches sit right under the tabs (a phone reaches them without scrolling) and the worn pieces' bonus stats fold behind a toggle; locked auto-sell switches give their room up on phones; PROTECT and SELL sit on their own line under each bag piece, thumb-sized and in words (SELL with its price), and the artifact badge is the word alone so a long effect name never widens a row.
- **Guide** (`GuideStrip`, in the Rift family's look; rules in `Guide`, which reads the run and owns no state):
  - **Objective:** one line with the thing to work on now, from an ordered list whose first unfinished entry shows: win a battle, equip a first weapon, buy a first upgrade, recruit a second unit, beat the stage 10 boss, fill the squad, reach level 50, ascend, spend Rift Shards, find a first artifact (from ascension 3), reach the next ascension that unlocks something, and after that the next boss ahead of the deepest stage reached. It is derived from the run, so an old save lands on the right line at once, and it carries a count where one helps (60 gold, Lv 12 / 50, Stage 7 / 10).
  - **Next strip:** NEXT BUY names the cheapest thing gold buys next (a hire while the roster has room, or an upgrade level) with its price, a meter that fills as the gold comes in, and READY in words once it is affordable. NEXT UNLOCK names the next ascension that unlocks something and what it unlocks, from the same balance fields the rules read (ascension 1: 2x speed, Blitz; 2: 4x speed, Auto blitz; 3: Auto-sell, Artifacts; 5: Artifact keeping), with the level it needs; it goes away once nothing is left. Only features that exist are named: move a gate in the balance and the strip follows.
  - **Hints:** eight one-time hints (speed, gear, a first affordable upgrade, a first affordable hire, a first wipe, a first boss, level 50, Rift Shards to spend). A hint whose moment has come takes the Next strip's place for `hint_hold_ms` (14 s) unless it is dismissed first by a click or tap on it; the next waits `hint_gap_ms` (4 s). A hint is marked seen and saved the moment it shows (`hints_seen`), so each shows once per run; none shows before the welcome panel is closed.
  - **Where:** on desktop the guide sits bottom right, level with the log, up to 600 px wide and never over the log or a unit (at 1280 wide it narrows to 300 px and drops the unlock meter). On a phone held upright it takes its own height under the status strip and the field is fitted below it; on its side it lies over the field's top-left corner. On phones the Next strip is one short line (Recruit, Upgrade, Ascension 1) and a hint is one thumb-sized button.
- **Help:** hovering a unit (in battle or in menus) or a gear piece shows a tooltip with its stats and skills. New runs open a short welcome panel once. The web build shows "click anywhere to turn on sound" until the first input, because browsers keep audio locked until then.
- **Menus** rebuild only when the content they show changes, so tooltips survive the constant gold ticks.
- **Numbers** (`UiFormat.short_text`): every quantity on screen (gold, costs, shards, damage, heals, records, sell totals) is a short number, so the layout never moves as it grows. Under 100,000 every digit shows with thousands separators (`99,999`); from there a suffix per three digits, K, M, B, T, with one decimal while under 100 of that unit (`100K`, `999K`, `1.0M`, `12.3M`, `100M`, `98.7B`, `999T`), then `1.2e15` past the last suffix. Figures are cut toward zero, never rounded up (`999,999` is `999K`, `1,999,999` is `1.9M`), so a shown figure is never more than the real one. Full figures (`UiFormat.int_text`, `1,234,567`) are in tooltips: the gold readout, cost buttons, summary chips, sell buttons, record tiles, and offline lines; ordinals (stage, level, counts under 100) stay plain. Every box a number sits in keeps the width of the widest short number in its font (`UiFormat.reserve_width`; the fonts' digits are proportional, so it measures the widest digit and suffix), so a value changing never resizes it or moves its neighbors: the gold readout (the coin stays put and the desktop menu keeps its words at any total), the buy, hire, and sell buttons, the Upgrades summary and the Ascension shards line (chips that wrap between pieces, `OverlayPanel.chip_row`), the bag's score column (right-aligned, so every EQUIP lines up), and the Gear unit buttons (room for a three-digit level). On desktop an upgrade card stacks its text over its buy button, like a Rift Perk card, so the four still fit the frame at high levels. A record value keeps one line in its tile (two for the two-part ones on a phone held upright), stepping its font down to fit rather than wrapping or widening the grid.
- **Keyboard and gamepad:** every menu works with only keys (arrows, Tab, Enter or Space, Esc) or only a gamepad (d-pad or left stick, A to confirm, B to go back). `UiNav` builds on Godot's `ui_*` actions and adds gamepad A and B to `ui_accept` and `ui_cancel`, which Godot leaves keyboard-only.
  - Two modes. With the mouse (or touch) nothing holds focus, so clicks leave no focus look and mouse play looks as before. The first navigation or confirm press only wakes focus; an accent ring (theme type `FocusRing`) marks it, and after the hover delay the focused control's tooltip, or its card's, shows beside it. The next mouse move or click hides the ring and drops focus; the next press resumes there. Esc alone never shows the ring.
  - Each screen and panel is a focus scope: only the top one can take focus, Esc or B closes it (or steps back from the starter pick), and focus returns to the control that opened it.
  - First controls: title Continue (or New Game); starter pick the first card (confirm picks it, confirm again begins); Gear the selected unit; Upgrades the first upgrade; Ascension the first perk, not Ascend; Settings Music; Backup Copy; the welcome panel Start; Records and the offline summary Close; Credits the scrolling text.
  - Rows and columns wrap where it helps. Sliders step with left and right. Lists scroll to the focused row, and rebuilt lists keep focus on the same row. Worn gear pieces take focus so their tooltips show.
  - In battle, any arrow key or left-stick push wakes the top bar on Gear (the d-pad opens panels there, below).
  - Battle hotkeys (`Bindings`, InputMap actions), keyboard / controller defaults: Gear I / d-pad Left, Upgrades U / d-pad Up, Ascension A / d-pad Right, Records R / d-pad Down, Settings Esc / Start, speed up Page Up / RT, speed down Page Down / LT, Blitz B / Y (starts or stops a rush; from the battle or a top-bar panel), Auto blitz N / X. A hotkey works like clicking its top-bar button; pressed again it closes that panel, and from another top-bar panel it switches. The welcome panel, Backup, Controls, and the offline summary ignore hotkeys. A binding that also works menus (a d-pad direction, Esc, or any other input bound to a menu action) is a hotkey only while no panel is open; inside a panel it keeps its menu job, so Esc still only closes a panel and the d-pad still moves focus. Triggers count once per pull. A gamepad hotkey opens its panel in key mode. Letters match the printed key (keycode), and modified presses (Shift+I) do nothing. Top-bar tooltips name the current bindings.
  - Controls panel (Settings → Keyboard and Controller, on the title and in game, opened on top of Settings): every menu action (Up, Down, Left, Right, Confirm, Back) and battle hotkey with one keyboard and one controller binding. Choosing a binding listens for the next key, or button, trigger, or stick push; a press on the other device, a click, or 6 s of nothing cancels. Taking an input that another action in the same list uses swaps the two; the menu and battle lists share inputs on purpose. Reset to Defaults restores all. Changes are saved in settings.cfg (`bindings`, only those that differ from the defaults) and applied at start-up. Fixed extras stay bound: the left stick moves menu focus, and Space and keypad Enter confirm.
- **Speed bar:** one button per speed (`SpeedBar`). A speed the run has not unlocked is greyed with a small lock and a tooltip naming its unlock; it can take key focus (so the tip can be read) but cannot be picked, and Page Up against a locked speed writes the same sentence to the log. On the mobile layout the one step button steps through the unlocked speeds; while any speed is locked it carries the lock (under the figure in the dock, beside it in a top bar), its long-press tip names every locked speed, and a tap that has to pass a locked speed says so in the ticker.
- **Blitz:** the BLITZ button (lightning icon) sits after the speed buttons. Until the first ascension it is greyed and its tooltip says "Blitz unlocks at Ascension 1."; from then on it is pressed while a rush runs (press again to stop), and disabled, with the reason in its tooltip, on a boss stage or while a boss's fall and fanfare play. The AUTO toggle (a circling arrow round a bolt) follows it, greyed with "Auto blitz unlocks at Ascension 2." until the second ascension, then pressed while auto blitz is on; the chip then reads AUTO BLITZ and the log says Auto blitz. A rush opens with BLITZ sliding in over the top of the field with its goal (RUSH TO THE STAGE 30 BOSS); the goal stays as a chip counting the stages to go (`BlitzCallout`). It closes with BLITZ COMPLETE (wins, level-ups, real seconds) or, after a wipe, BLITZ BROKEN in magenta; a stopped rush just fades. Accent speed streaks race right to left behind the units while it runs (`BlitzStreaks`: 28 reused lines with fading tails, additive). The opening plays `skill_sweep`; while rushing, an effect waits `blitz_sfx_gap_pct` (400%) of the usual gap before it replays, so 16x fights sound about as busy as 4x ones. The log notes the start, the end (wins, level-ups, gold), and the unlock at the first ascension. Reduce motion drops the streaks and the callouts' slide and settle.
- Reduce motion halves the beats (it shortens effects; it never unlocks a speed) and turns off the strike step, the glass sweep, the title drift, portrait bobbing, panel open animations, the hit jiggle, the damage numbers' pop, the enemy warp-in, the screen shake, the boss card's slide and the victory text's settle, the boss's breath and aura pulse, the boss defeat's screen flashes, tremble, bending shockwave, and turning rays, and the blitz streaks.

## 13. Architecture

**Layers.**
1. **Core** (`src/core`): pure GDScript (`RefCounted`). No Nodes, no wall-clock time, no file I/O.
2. **Services** (autoloads): own state, the tick driver, saves, and timers. They call Core and publish events.
3. **Views** (`scenes`, `view`, `fx`, `ui`): draw state and send commands. Views never compute damage, gold, drops, or XP.

**Autoloads.** `Events` (signal hub: `sim_event` as things happen, `show_event` as they are shown), `Data` (loads definitions), `Settings` (player preferences in `user://settings.cfg`), `Layout` (phone or desktop layout, orientation, size class, safe area, touch and font minimums, haptics; owns `TouchTips`), `UiTheme` (accent scheme, glass density, full screen; owns the shared glass material), `UiNav` (keyboard and gamepad menu focus, focus scopes, the focus ring; installs `Bindings` at start-up), `Game` (state, tick driver, stage and wipe logic, new runs and leaving to the title), `SaveService` (versioned saves, offline catch-up), `EnvDirector` (environments, weather, timers), `Audio` (music crossfades and SFX).

**Scene flow.** Boot → Title → (Continue or New Game with a starter pick) → Battle. Settings → Main Menu saves, drops the run, and returns to the title; Continue reloads it and catches up the time away. Dev run arguments (`--party`, `--stage`, ...) skip the title.

**Data (`data/`).** Resources: `AbilityBlock`, `UnitDef` (20 entries), `EnemyDef` (with a boss flag), `GearDef` (slot and base stat), `RarityDef` (six tiers), `AffixDef` (later), `SkillDef` and `SkillEffect` (`data/skills/`), `UpgradeDef` (`data/upgrades/`), `EnvironmentDef`, `BalanceConfig`. `data/catalog.tres` indexes every definition; `data/audio.tres` holds the track list and SFX.

**Runtime.** `Unit`, `Battle`, `Inventory`, `StageState`, `AscensionState`, `Blitz` (a rush in progress, owned by StageLoop and never saved): RefCounted objects. Saves are plain Dictionaries.

**Folder layout.**
```
Idle SciFi RPG/
├─ project.godot
├─ export_presets.cfg
├─ src/
│  ├─ core/        (stats, progression, combat, loot, stages, rng)
│  ├─ autoload/    (Events, Data, Game, SaveService, EnvDirector, Audio)
│  ├─ scenes/      (boot, title, battle, settings, recruit, gear, ascension, intro, offline)
│  ├─ view/        (scene scripts)
│  ├─ fx/          (weather, flashes, effect pools and drawing kit, boss defeat, damage-number pool, sound-effect router)
│  └─ ui/          (theme.tres, fonts, controls)
├─ data/           (units/, enemies/, gear/, rarities/, environments/, skills/,
│                   upgrades/, balance.tres, catalog.tres, audio.tres)
├─ assets/         (bg/, sprites/, ui/icons/, audio/)
├─ tests/
├─ tools/comfy/    (workflow JSON, prompts, seeds)
├─ LICENSE  README.md  ARCHITECTURE.md  THIRD_PARTY.md  NEW_SESSION_PROMPT.md
├─ .gitignore  .gitattributes  Play.bat (runs the game from source)
```

## 14. Persistence and offline play

- Player preferences (volumes, scheme, glass density, motion and feedback toggles, full screen) live in `user://settings.cfg`, separate from the run. Older saves' volumes are carried over once.
- **Backup and restore (v0.9):** Settings → Backup and Restore shows the save as one base64 line to copy, and takes one pasted back (validated, two presses; the restored run's time away starts at the restore).
- **Records (v0.9):** lifetime counters in `records` (kills, bosses, victories, wipes, gold earned, drops, artifacts, party skills used, ticks played), kept through ascension; the Records screen (bar-chart button in the top bar) shows them with this run's start and best stage.
- **Versions and migration:** a save carries `version` (now 4). `SaveMigrations` (core, pure data) brings an older dictionary up to the current version one step at a time and gives every field a newer build reads the value an older run should have; a step never drops gear, levels, gold, recruits, artifacts, or environments. Before a migration runs, `SaveService` copies the old file's exact text beside the save (`save.v1.backup.json`; a different save of the same old version gets its own time-stamped copy, so no backup is ever overwritten). The migrated run replaces `save.json` only at the next ordinary save. Version 2: speeds unlock by ascending, so a migrated run starts at 1x once (`settings.speed_index` 0); after that the player's pick is saved as before and held to what is unlocked on every load. Version 3: `hints_seen` (the one-time hints a run has been shown); an older run is taken to have seen every hint whose moment is already behind it (it has gear, upgrades, hires, wipes, a boss, an ascension), except the speed hint, which tells it once that speeds now unlock by ascending. Version 4: every artifact an older run owns (worn or in the bag, not a relic) is given the legacy effect by name (`effect: "overcharge"`, the +15% damage it always gave), and `journal` starts from the artifacts the run owns; no piece is protected.
- File: `user://save.json`. Fields: `version`, `seed`, `last_seen_unix`, `stage`, `level`, `xp`, `gold`, `ascensions`, `ascension_bonus`, `roster`, `party`, `gear`, `env`, `settings` (speed, `intro_seen`, `auto_blitz`), `rng_states`, `upgrades` (level by track id), `regroup_left`, `shards`, `perks`, `run_start_stage`, `run_best_stage`, `records`, `auto_equip`, `auto_sell_junk`, `auto_sell_artifacts`, `hints_seen`, `journal` (`bases`, `effects`: counts by id). A gear piece also carries `effect` (artifacts) and `protected` (only when set). Missing fields load with defaults, so older saves keep working.
- Autosave every 30 s and on focus loss. Write to a temp file, then rename.
- **Offline:** elapsed time is capped at 8 hours (*assumed*). The sim fast-forwards in chunks behind a progress overlay, then shows a summary: kills, gold, drops, stages cleared, and level-ups.

## 15. Art and music pipeline (ComfyUI)

**Install.** The active ComfyUI is `K:\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI` (v0.42.1). Shared models live in `K:\Comfy-Desktop\ComfyUI-Shared\models`. Models for this project live only on K:.

**Models** (verified on K; the ComfyUI server lists all three):
- `checkpoints\sd_xl_base_1.0.safetensors`: Stability AI SDXL 1.0 base, 6.46 GiB. License: CreativeML Open RAIL++-M.
- `upscale_models\RealESRGAN_x4plus.pth`: xinntao/Real-ESRGAN v0.1.0, 63.9 MB, SHA-256 `4FA0D38905F75AC06EB49A7951B426670021BE3018265FD191D2125DF9D682F1`. License: BSD-3-Clause.
- `checkpoints\ace_step_1.5_turbo_aio.safetensors`: ACE-Step 1.5 all-in-one, 9.34 GB, from Comfy-Org on Hugging Face. Music and SFX.

**Process.**
1. Backgrounds: SDXL at 1344x768, RealESRGAN x4, crop to 16:9, resize to 1920x1080, save as WebP.
2. Sprites: SDXL on a flat light-gray background (SDXL ignores green-screen prompts), then a code-based key: fit a surface to the background, flood-fill from the edges, remove enclosed holes. 512 px tall, WebP with alpha. Three candidates per sprite are scored automatically and reviewed on a contact sheet.
3. Plates add a background negative prompt (people, figures, silhouettes, statues). Saying "no people" in the positive prompt made SDXL draw them. Each plate is picked from several candidate seeds (`gen_art.py plates <id> --seeds=...`), and the chosen seed is pinned in `art_jobs.json`.
4. Every image prompt starts with the style line: "high-detail digital painting, bright saturated neon palette, strong rim light, cyan magenta amber accents, hard sci-fi silhouettes, cinematic contrast." Negative: "muddy, desaturated, blurry, watermark, text."
5. Music: one prompt per environment family, plus the battle loop. Prompts, seeds, and workflow JSON are saved in `tools/comfy/`. Weak tracks are re-rolled from candidate seeds (`gen_music.py candidates <id> --seeds=...`). Render one model at a time: SDXL and ACE-Step do not fit in 12 GB of VRAM together.
6. Third-party notices (model and font licenses) go in `THIRD_PARTY.md` when assets ship.

**Not installed, needs approval:** Flux.1 schnell, only if SDXL falls short. No background-removal model is used.

**Budgets (targets):** background 350 KB or less; sprite 80 KB or less; music about 0.7 MB per minute (96 kbps MP3); first load 25 MB or less compressed. Measured in v0.6: about 13.7 MB compressed before play (engine 10.2 MB, game pack 3.5 MB), then 6.9 MB of music in the background.

## 16. Performance rules

- No per-tick allocation beyond reused arrays.
- At most about 300 live nodes in the battle scene. Pool damage labels and effects: hit sparks, skill effects, and the boss defeat's fireballs and particles are fixed pools, each drawn by one control from three textures built once.
- CPUParticles2D only; cap particles per weather preset.
- Update bars on events, not every frame.
- One background plate in memory at a time.
- Glass costs one screen copy with mipmaps per frame, shared by every panel; panels share one material. The boss's bending shockwave reads the screen only during its 0.9 s.
- Phones: Reduce effects (on by default there) drops the glass blur's screen copy, the weather particles, and the blitz streaks. Not yet measured on real phones.
- Targets: 60 FPS on a mid-range laptop in Chrome or Edge; one tick under 1 ms for a 4-vs-5 battle. Measured in v1.0 (`tools/perf_report.gd`): 23 us per tick at stage 40, 51 us at stage 300, 61 us at stage 1200.

## 17. Testing

- Headless: `K:\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe --headless --path "K:\Idle SciFi RPG" -s res://tests/run_all.gd`
- Required tests: keyboard and gamepad navigation (first press wakes focus, every screen and panel starts on its first control, back closes and returns focus, settings change from keys, rebuilt lists keep focus, focus tooltips, mouse input hides the ring, battle hotkeys (keys, d-pad, triggers) open, switch, and close panels and step the speed, rebinding swaps within a list, saves, loads, and skips bad entries, the Controls panel captures keys, buttons, and triggers without letting them act); hit feedback (sparks by attacker, a fall's burst but none for a boss, effects sized to their target, skill and status effects by kind, enemies warping in and fallen units fading, popping numbers, boss card, opt-in shake); boss defeat (bosses loom over twice a regular enemy's height below the top bar, the fall's crashes, burn under god rays, top-down dissolve shedding embers, explosions, and final blast with its bending shockwave in order, its sound cues in order, sparks and embers settling, no flashes or bending under reduce motion, a boss win ends the frame and the hold covers the sequence and fanfare, the victory card, a new battle cancels it, the fanfare is short and under the peak limit, the charge ends on the blast); sound effects (every channel and active skill maps to a sound, every catalog sound loads, every sound stereo at 44.1 kHz, peaks and lengths within bounds, real battles route every hit to its attacker); ability modifiers; linear growth; XP curve; ATB ticks; battle determinism (same seed, same event hash); boss on every tenth stage; wipe knock-back (-3, floor 1); regroup after a wipe (3 fights at the knocked-back stage, each marked for the top bar, never repeating a beaten boss, no stage fought more than 3 times in a row away from the floor, old saves clamped); ascension reset and bonus; gold formula; recruit costs; upgrade prices and bonuses; skills (fire cadence, area hits, multi-hits, heals, passives, determinism); junk and artifact selling (artifacts worth 10x, confirm press, gear screen fits its frame); drop ramp (+25 per 20 stages, cap 100); item level scaling; offline determinism; save round-trip.
- Ascension chamber tests (`tests/test_ascension_view.gd`): the concept's reference state (ascension III, no shards, perks at 9, 5, 1, 1, 2, 7) shows the rules' own costs (60, 13, 4, 3, 16, 56), ranks, pips, totals now and next, limits, III to IV, +3 shards, +30% to +40%, +75% to +100%, 17 / 50 and 34%; projected shards buy nothing; an exact-cost real click buys one rank, spends once, ignores repeated presses during the lock, and saves (the save reloads); a stale price is refused; maximum rank; the level requirement at 49 and 50; Cancel and Esc change nothing and Confirm ascends exactly once (and saves); the artifact milestone at four and five ascensions (what the screen says, and what ascending then does); desktop windows from 1280x1024 to 2560x1080 fit without scrolling, with three columns at two thirds; the phone, tablet, and sideways layouts; keys start on the first perk, names, and no pulse under reduce motion; the Rift tokens; the start-stage and start-level helpers against the run rules.
- Gear and Upgrades screen tests (`tests/test_gear_screen.gd`, `tests/test_upgrades_screen.gd`, built on `tests/fixtures/concept_fixtures.gd`, the approved concepts' states from real data): Gear shows 31 / 40, 64,342 gold, the four level-22 tabs with Vex selected, the five listed pieces with score changes -173, -181, -185, -200, -22 (the two revolvers as two rows), the worn Glowing Rivet Maul, Rare Rune Harness, and Glowing Ion Band with artifact lines from the item flag, switches ON / OFF / OFF, Sell all junk 31 for +775, and no artifact sale (worn artifacts never count); comparisons follow the selected unit and its gear; a manual equip takes a lower score, swaps through EquipRules, and keeps a full bag at 40 / 40; filters and sorts change only the list and keep identical pieces in uid order; empty and unmatched lists say so; switches change run settings, survive a save, and never turn on by opening the screen; auto-sell is locked before its ascension; bulk sales confirm, Cancel changes nothing, a changed bag asks again, late junk is not sold, gold is credited once, and repeated presses sell once. Upgrades shows roster 4 / 10, active 4 / 4, 64,056 gold, next hire 8,000, levels 23 / 30 / 36 / 35 at 66,169, 237K, 707K, 589K with Need 2,113 gold then Insufficient gold; shortfalls come from exact prices; an exact-cost purchase empties the purse once on a double click; a hire pays once, joins the reserve when the party is full, locks every hire button briefly, and raises the next price to 16,000; a full roster blocks hires; party changes wait for the next battle; details open in place. Screenshots of both states: `tools/capture_menus.gd`.
- Speed and pacing tests (`tests/test_speed.gd`): the gate table (1x always, 2x at ascension 1, 4x at ascension 2) and its validation; new and reset runs start at 1x and a locked speed is refused; ascending unlocks the next speed; reduce motion keeps the gate; a stored speed is held to what is unlocked; the two version-1 fixtures (`tests/fixtures/save_v1_*.json`, written by the build before the gate: an early run and a five-ascension run with worn artifacts, perks, and ten units, both storing 4x) migrate to 1x with the run itself byte-identical, and the late one can pick 4x again and keeps it; a migration writes the old file's bytes to a backup first, once, and a second old save gets its own; reward totals recorded from the build before the gate (two hours offline, 20,000 raw ticks, a blitz rush through the driver at 60 frames a second) still come out the same; offline gains are identical at every stored speed; the same ticks through the driver at 1x, 2x, and 4x leave the same run and only the frame count changes; a rush takes the same frames and ticks at 1x and 4x; locked speeds and the BLITZ and AUTO buttons show greyed, never hidden, each naming its unlock, and Page Up against a lock says so in the log; a boss's entrance holds the fight for the balance's wait at 4x and under reduce motion; turning the speed up mid-fanfare leaves the next battle starting as the fanfare ends.
- Opening and guide tests (`tests/test_guide.gd`): the opening's numbers are balance data and bad ones are refused; enemy HP is lightened only on stages 1 to 5 and attack never; a run's first piece in the opening is a weapon for 24 seeds, later drops cover every slot, and past the opening the rule never applies; intro prices touch only the first upgrade level and the first three hires; eight fresh runs from raw ticks get their first kill inside 40 s with a weapon equipped on that kill, a first upgrade inside three minutes, and a second unit inside seven; the objective walks its whole list as a run advances, and the two version-1 fixtures land on the right line; the next buy is the cheapest of a hire and an upgrade level; the next unlock names exactly 2x speed and Blitz, 4x speed and Auto blitz, Auto-sell and Artifacts, and Artifact keeping at ascensions 1, 2, 3, and 5, each checked against the rule it names, and follows the balance when a gate moves; hints come due with the run, most pressing first, show once, survive a save, and are not shown to an older run that is past them; on screen the strip shows the objective, the next buy with its meter and READY, and the next unlock; a hint shows once, is saved at once, can be dismissed, leaves a gap, times out, and does not return after a reload; no hint shows before the welcome panel closes; the strip stays on screen, clear of the log, the top bar, every unit, and every health bar at 1920, 1440, and 1280 wide; on 360x640, 390x844, and 844x390 phones it is inside the safe area under the status strip, units stand below it, and a hint is a thumb-sized target.
- Readable-hit tests (`tests/test_beats.gd`): a lone blow, its fall, and its gold show at once; a cast shows before its blows, each later blow a strike beat apart, falls and gold with their blow; a soak before the damage that got through; shields, critical hits, and results get their beats; beats shrink with the scale and never reorder; a pile-up of forty casts loses nothing and stays inside the cap; flush shows everything in order and owes nothing; beat lengths are balance data and validated; a stopped driver, a blitz rush, and catch-up show events at once (a rush first shows what waited); the beat scale is 1, 1/2, and 1/4 at 1x, 2x, and 4x and 50% under reduce motion; a running fight holds the blow for the cast in real time, through a hold and not through the pause menu; ninety seconds of a four-unit fight at 1x and 4x show every sim event exactly once in order while the sim runs its exact tick count, and the paced run equals raw ticks; a boss win waits for its last blow to show and the view's hold is in place before any tick; the attacker steps toward its target (the balance's distance, a boss further, one step for a soak and its damage, none under reduce motion or for the fallen); sound priorities name real sounds and rank boss cues over skill cues over hits; a busy voice is only taken by an effect that matters as much, a lesser one is skipped, and a replayed ten-minute fight cuts no cue at 1x or 4x where the old rule did; the fanfare has its own player; the settings screen has the music and effects sliders and the reduce motion switch, and they act at once.
- Blitz tests (`tests/test_blitz.gd`): unlock at the first ascension; the boss ahead; a rush stops in front of the boss with its tally, on a wipe (knock-back and regroup as usual), when stopped, and on ascending; a rush changes no event or state against the same run without one; the driver runs it at `blitz_speed`, ends the frame when it ends, and waits for a boss's fanfare; the button (greyed with its unlock named, pressed, disabled with a reason), B and Y, the callouts, no streaks under reduce motion, a rush that ends inside catch-up clearing the screen, and the longer effect gap; auto blitz (unlock at the second ascension, a rush from boss to boss with the boss at the chosen speed, a new rush only once the next battle is under way after a wipe, BLITZ turning it off, ascending keeping it, the saved setting, the AUTO button, N and X, the AUTO BLITZ chip, and the icon-only top bar at 4:3).
- Layout tests (`tests/test_layout.gd`; the ones that wait for a frame are coroutines, which the runner awaits): phones, tablets, and desktop classify as documented; the tokens give 48 CSS px targets and 14 CSS px text on a 360 px phone; desktop keeps its canvas, theme, top bar, and panel frames; the mobile layout raises fonts and grows buttons and gives both back. Then at 360x640, 390x844, 412x915, 640x360, 844x390, 915x412, 768x1024, and 1024x768, each with a notch: on the battle screen, every panel, the title, and the starter pick, every button and slider is at least `touch_min`, inside the safe area, and clear of every other; no text is under `font_min`; nothing runs off the side; units stand between the bars with readable names. Also the Gear panel's sell buttons in view without scrolling on phones (and under the unit buttons on desktop too), the pause menu (no ticks while open, every entry), the speed button, the ticker, turning the phone mid-fight and returning to desktop, long-press tips, and drag scrolling with its glide.
- Auto-sell tests (`tests/test_auto_sell.gd`): the thresholds are balance fields; once unlocked, a landing drop sells junk and bag artifacts as switched on (marked auto, paid, worn gear kept); nothing sells before the unlock; the toggles survive a save and older saves start with them off; from the fifth ascension, ascending keeps worn artifacts, sells the bag's artifacts and junk, and resets the rest; before it, every piece resets; the Gear toggles show from the unlock and sell at once, and the Ascension screen says what it sells.
- Artifact, protection, and comparison tests (`tests/test_artifacts.gd`): eight effects in data, each kind once, the legacy one first at the balance's figure; each effect changes exactly the stat its sentence names and nothing else (damage, max HP, gauge fill, dodge, a starting shield, a starting gauge), stacks, and Prospector and Scholar raise the first kill's gold and the first victory's XP by their figure for the active squad only; a starting shield is announced; 300 super drops are the same pieces with and without effects and leave the loot stream where it was; an ordinary Ember Sigil and a flagless Glowing piece are not artifacts anywhere (flag, picture layers, tooltip, battle totals, the artifact sale), over the very same art, and a flag on a Rare piece is cleared on load; the effect's sentence is the same in the row, the badge, the tooltip, the worn card, and the sale dialog; protected pieces survive Sell All Junk, Sell Artifacts, a confirmed set that names them, auto-sell over many drops, and a full bag (the newcomer goes when everything is protected; unprotected bags discard as before); selling a protected piece by hand is refused until confirmed, pays once, and never takes a worn piece or a relic; protection belongs to one of two twin pieces, is saved worn or in the bag, and follows the piece through a swap; a comparison lists each stat that changes with both figures, against an empty slot, armor's HP, and an effect gained, lost, or replaced; the drop event carries the piece and what its unit wore before the swap; a loot notice says Upgrade or No upgrade with the headline change, the effect's sentence, and a hint holding the list; the Gear rows protect, sell at once or ask on their own, and a relic can do neither; worn cards protect and the mark follows the piece to the bag; the journal counts finds, not pieces, survives a sale and a save, and its panel reveals an effect only once found; a version 3 save and the oldest fixture gain the legacy effect and a journal without changing anything else; on desktop the three actions sit on the row's one line inside the list, and at 360x640, 390x844, and 844x390 they are thumb-sized, apart, on screen, and in words, as are the one-piece dialog and the journal.
- Number tests (`tests/test_numbers.gd`): short numbers at every threshold, negatives, and int64's ends; full figures; the widest short number covers every value in the UI fonts; reserved widths never grow; the battle top bar, Upgrades, Ascension, Gear, and Records hold every control still from 0 to 1e12 on desktop and on a phone (upright and, for the top bar, sideways); one figure reads the same in the top bar, Upgrades, and Records, with the full figure in the readout's tooltip.
- Balance report: `tools/balance_report.gd` simulates an idle player at 1x; print drop rates by tier, gold per hour, and time per stage. `--set=field=value` tries a tuning without editing data. Check five seeds.

## 18. Build, export, deploy

- **Web export preset:** Thread Support off; Compatibility renderer; output `build/web/index.html`; excludes `assets/audio/music/*`. A second preset, "Web Music", exports only the music to `build/web/music.pck` (`--export-pack "Web Music" build/web/music.pck`). Standard 4.7.2 export templates are installed at `%APPDATA%\Godot\export_templates\4.7.2.stable\`.
- **Windows build (v1.0):** preset "Windows Desktop" exports one self-contained `build/windows/IdleSciFiRPG.exe` (pck embedded, no console). CI builds it on every push as a downloadable workflow artifact, in its own `windows` job after the tests and beside the deploy; the export sometimes crashes on the Linux runner, so it tries up to three times (`WINDOWS_EXPORT_TRIES`), and the site deploy never waits on it. Nothing is published as a release.
- **Credits (v1.0):** Title → Credits lists the version (`application/config/version`), the models behind the art and music, the fonts, and the Godot Engine license text from `Engine.get_license_text()`, which every exported build must carry.
- **Art gallery:** a static page at `<site>/gallery/` shows every image under `assets/` (audio skipped) in tabs: Heroes, Enemies, Bosses, Backgrounds, Gear, Icons, and More for anything else. `tools/gallery/gallery_manifest.gd` builds the list: art a definition points at takes its tab, name, tags, skills, and flavor text from that definition; any other image takes its folder's tab and a name from its file name, so new art needs no gallery edit. `tools/gen_gallery.gd -- --out=build/web/gallery` copies the page (`web/gallery/`), the game fonts with their OFL texts, and the art, and writes `art.js`; CI runs it after the web export. The title menu and the in-game Settings panel have an Art Gallery button (`GalleryLink`): the web build opens its own `gallery/` in a new tab, desktop builds open the live site. Tests check that every asset image appears once.
- **Gear art:** painted icons for gear bases, cut from generated sheets of 8 x 3 items. The sheets live unchanged in `art/gear_sheets/<sheet id>.png|.webp` (eight planned: blades and polearms, impact, ranged, arcane weapons and foci, body armor, helmets/shields/gauntlets/boots, jewelry, magitek relics; 192 icons). `python tools/gear_icons/extract_gear_icons.py` (Pillow, numpy, scipy) cuts every cell into a 256 px transparent PNG with 12% clear padding, `art/gear_icons/<sheet>_r<row>_c<col>.png`, and writes `art/gear_icons/manifest.json` (id, category, type, description, source, row, column, cell, search region, final bounds, scale, notes, which bases use it) and `contact_sheet.png` (every icon over split dark and light tiles, plus the shipped icons at 42 and 54 px); `--check` rebuilds in memory and reports any file that would change. Cells come from the image's real size (edges `round(i x size / count)`, half up, so every pixel belongs to one cell); each cell is searched with a 10% margin and split into connected pieces, keeping the pieces mostly inside it, small pieces near them (chain links, string ends), and dropping a neighbour's overhang and far specks. The source alpha is kept (haze at alpha 6 or less becomes 0; RGB under zero alpha is ignored and zeroed); a sheet with a semi-transparent hazy background (the arcane and jewelry sheets) is keyed from each cell's border by alpha and colour (on jewelry, enclosed haze such as ring centres and chain gaps goes too), edge pixels take the nearest solid colour, and per-cell overrides live in `tools/gear_icons/sheets.json` (the arcane fork wand keeps its near-white glow). `tools/gear_icons/mapping.json` maps each gear base id to one icon; the tool copies it to `assets/gear/<def id>.png` (imported with mipmaps), the only art the game ships, so unused icons stay out of the build. `GearArt` loads by base id alone: rarity, the artifact flag, names, and item instances never choose art, and nothing about art is saved. `ItemIcon` draws every gear picture (bag rows, worn-slot cards, `GearTooltip`): a rarity frame, the art in its own colours (or the base's line icon tinted by rarity until it has art), and for an artifact (`GearItem.is_artifact()`, the saved `special` flag, never a colour or name) a static dark-red radial glow behind the art at about 22%, a thin `#FF445F` outline, and a shard emblem, all inside the square. Bag rows and worn cards add an ARTIFACT badge (with the effect on worn cards and tooltips); the battle log says "an artifact: +15% damage" on artifact drops. Debug builds mark a piece drawn without painted art with a magenta corner (`GearArt.diagnostics`).
- **Game icon and boot splash:** `tools/gen_brand.py` draws `assets/brand/game_icon.png` (512 px: a cyan and magenta rift crystal in a glowing hex on a dark tile) and `assets/brand/splash_screen.png` (1920x1080: the web loader's brackets, IDLE / SCIFI RPG, and the tagline, with the icon beside the name), in theme colors and the game fonts. `application/config/icon` sets the window icon and the web favicon; the Windows preset embeds it in the exe (`application/icon`, `modify_resources` on). `application/boot_splash/image` shows the splash on desktop and web, for at least `minimum_display_time` (700 ms). Both images also appear in the gallery's Brand tab.
- **Loading screen:** `web/shell.html` is the custom HTML shell: the logo, corner brackets, and a glowing progress bar in the theme colors (no external fonts or files). It sizes itself to small screens and stays inside the safe area.
- **Phones (v1.1):** the shell's viewport is `width=device-width, initial-scale=1, minimum-scale=1, viewport-fit=cover` with the canvas fixed in place (without both, a phone turned upright keeps the wider page it had on its side). It sets the theme color and home-screen tags, links the favicon and touch icon the export already writes, and links `web/manifest.webmanifest`, which CI copies beside the build (full-screen display, the same two icons; no service worker, so a new deploy is never served stale).
- **Local check:** serve `build/web` with any static server and open it in a browser. Python's `http.server` lets the browser reuse a stale `index.pck`; after re-exporting, force a fresh fetch (or use a private window) before judging a change.
- **Deploy (M10):** GitHub Actions exports with the standard Godot 4.7.2 build and uploads `build/web` to GitHub Pages. Expected URL: `https://nbwillcox.github.io/IdleSciFantRPG/`.
- **Visibility:** a free GitHub account can only publish Pages from a public repo, so the source is visible. LICENSE still reserves all rights.
- **Git:** commit `project.godot`, `export_presets.cfg`, and `.import` files; ignore `.godot/` and `build/`.

## 19. Roadmap

M0-M10 are done and deployed (2026-11-26).

| Milestone | Goal | Done when |
|---|---|---|
| M0 Setup | Project skeleton, Web export preset, one test export | Blank scene loads from `build/web` in a browser |
| M1 Core sim | Stats, linear growth, ATB, basic attacks, stage loop, wipe rule, bosses | Tests pass; battles are deterministic |
| M2 Battle view | Party left, enemies right, bars, damage numbers, log, speed control | A battle plays at 1x, 2x, 4x |
| M3 Gold and loot | Gold per kill, gear model, rarity tiers, drop ramp, item levels, gear screen | Simulated drop rates match section 3 |
| M4 Roster | 20 units, recruit section, doubling costs, 10-unit cap | Hires and costs work; roster persists |
| M5 Ascension | Reset, stacking bonus, artifacts from the third ascension | Reset and bonus verified in tests |
| M6 Environments | Plates, time of day, weather, timed crossfades | Plates change on schedule |
| M7 Idle and saves | Autosave, offline catch-up, summary | Reopening after 2 hours shows a correct summary |
| M8 Audio | ACE-Step battle loop and environment tracks, synth SFX | Music changes with environment family |
| M9 Art pass | ComfyUI backgrounds and sprites replace placeholders | Art pass approved |
| M10 Web deploy | GitHub Pages via Actions | Public URL plays |
| M11 Post-launch pass | Regroup, upgrades, skills, UX, art re-rolls, junk selling | Tests pass; level 250 near 8 h |
| M12 UI art pass | Holo glass UI, title screen, starter pick, settings, accent schemes | Art pass approved |
| v0.6 | Enemy and boss skills; web music pack | Done |
| v0.7 Rift bestiary | Four stage-gated enemies, a second boss with shields, boss rotation | Spawn and shield tests pass; level 250 near 8 h |
| v0.8 Ascension depth | Rift Shards from ascending; Rift Perks (start deeper, start stronger, gold, offline hours, rarity) | Perk tests pass; an ascending run beats a non-ascending one |
| v0.9 Quality | Stats screen, UI scale, branded web loader, save backup and restore | Tests pass; web check |
| v1.0 Release | Credits screen, Windows export preset, long-run balance check, docs | Done: 145 tests, 23-61 us per tick, 30 h runs stay smooth |

## 20. Assumptions to confirm

These are my defaults. Anything you don't correct stays as written.

1. Platforms: Windows desktop and web browsers, mouse first (menus also work with keys or a gamepad). No mobile in v0.1.
2. The starting unit counts toward the 10.
3. Gold carries through ascension.
4. Offline cap: 8 hours.
5. 1 to 5 enemies per stage.
6. Reserves earn 50% XP.
7. Level-ups add fixed growth with no manual allocation.
8. Gear slots: weapon, armor, accessory.
9. Rarity bonus-stat counts and colors (section 3).
10. The ascension bonus stacks additively.
11. Copyright holder in LICENSE: nbwillcox.
12. Bosses are stronger enemies; special mechanics come later.
13. Time of day and weather are cosmetic in v0.1.

## 21. Deviations log

Changes from v0.2, now written into the sections above.

1. Music ships as 96 kbps MP3, not OGG: no Vorbis encoder is available locally (sections 1, 11, 15).
2. Sound effects are synthesized in code, not generated by ACE-Step (sections 1, 11).
3. Sprites are cut out with a code-based key, not a background-removal model (section 15).
4. Spawn, drop, recruit, and unlock events carry a `def` key; ATB gauges go out as one reused array per frame, not as events (section 6).
5. Enemy ability scores grow with stage through `enemy_growth_per_stage` (section 4).
6. Added `data/skills/`, `data/catalog.tres`, `data/audio.tres`, `THIRD_PARTY.md`, and `.gitattributes` (section 13).

Changes from v0.3 (v0.4):

7. Regroup rule after a wipe (sections 2 and 5).
8. Permanent upgrades as the gold sink, with geometric prices (sections 2, 4, and 8).
9. Skills: one active and one passive per channel, with skill and heal events (sections 2, 6, and 7).
10. Junk selling from the gear screen (section 3).
11. Retuned numbers: `gold_base` 8, `xp_curve_per_level` 72 (section 4).
12. Centered battlefield, tooltips, welcome panel, sound hint, reset save (section 12).
13. Save fields `upgrades`, `regroup_left`, `settings.intro_seen` (section 14).
14. Background negative prompt and candidate-seed re-rolls for plates and music (section 15).

Changes from v0.4 (v0.5):

15. Title screen before play; Continue, New Game, Settings, Quit (sections 2, 12, 13).
16. New games offer four random starters; the player keeps one (sections 2 and 7).
17. Holo glass UI with shared glass shader, hand-drawn icons, and accent schemes (section 12).
18. Settings menu and a separate settings file (sections 12 and 14).
19. New autoloads `Settings` and `UiTheme` (section 13).

Changes from v0.5 (v0.6):

20. Enemy and boss skills, reactive skills, summons, and enrage (section 6).
21. `xp_curve_per_level` 72 -> 66 to keep level 250 near 8 hours with tougher enemies (section 4).
22. Music ships as a separate web pack loaded after boot; tracks are referenced by path (sections 11, 15, 18).

Changes from v0.6 (v0.7):

23. Four stage-gated enemies, the Clockwork Colossus, boss rotation, and the `SHIELD` effect (section 6).
24. Roadmap to 1.0 (section 19).

Changes from v0.7 (v0.8):

25. Rift Shards and six Rift Perks; ascension adds +25% XP per ascension (section 8).
26. Upgrade and perk prices always rise by at least 1 (rounding fix).

Changes from v0.8 (v0.9):

27. Lifetime records and the Records screen; save backup and restore (section 14).
28. Branded web loading screen (section 18).
29. Frosted glass uses a spiral blur that works without mipmaps; bars use solid glass (section 12).

Changes from v0.9 (v1.0):

30. Credits screen with the engine license; version 1.0.0 (sections 18 and 19).
31. Windows export preset and CI artifact (section 18).
32. `tools/perf_report.gd` and the measured tick cost (section 16).

Changes after v1.0 (audio pass):

33. Sound effects rebuilt: layered synthesis at 44.1 kHz, attack sounds by attacker channel (gunshot, slash, spell, enemy and boss sounds), skill, shield, absorb, summon, and enrage cues, variants with pitch and volume spread, same-frame stacking duck (`sfx_stack_db`, `sfx_stack_max_db`), a Master-bus limiter, and a preview reel (section 11). `ko` split into `ko_enemy` and `ko_party`. The web game pack grows by about 0.4 MB.
34. Hit feedback: hit sparks shaped by the attacker's channel, a boss intro card, and an opt-in battlefield shake on heavy hits. The old always-on "screen shake" setting only jiggled the struck sprite; the jiggle is now part of the base hit feedback, and the setting is a new key (`heavy_hit_shake`, off by default) for the field shake (section 12).

Changes after v1.0 (art gallery):

35. Art gallery page at `<site>/gallery/`, built from every image under `assets/` on each deploy, with an Art Gallery button on the title menu and in the in-game Settings panel (section 18).

Changes after v1.0 (name):

36. One name everywhere: the title logo (IDLE / SCIFI RPG), the web loader, the credits, and the Windows exe (`IdleSciFiRPG.exe`, product name "Idle SciFi RPG", CI artifact `IdleSciFiRPG-windows`) all match `application/config/name`. The tagline stays (section 18).

Changes after v1.0 (keyboard and gamepad):

37. Keyboard and gamepad menu navigation: the `UiNav` autoload (pointer and key modes, focus scopes, gamepad A and B added to `ui_accept` and `ui_cancel`), `FocusRing` (accent ring and focus tooltips), and a `FocusRing` style in theme.tres. Menu controls are focusable again (they were `FOCUS_NONE` so clicks left no focus look); pointer mode now holds no focus instead. Dev argument `--nav=wake,down,accept,...` sends key presses for movie checks (sections 12, 13, and 17).

Changes after v1.0 (icon and splash):

38. Game icon and boot splash replace Godot's on desktop (window and exe), web (favicon and engine splash), and the gallery favicon; `tools/gen_brand.py` draws both (section 18).

Changes after v1.0 (fix):

39. Mouse clicks press menu buttons again. UiNav dropped a clicked control's focus right after the press, and a Button that loses focus mid-click cancels the press, so no focusable button (title menu, panels, top bar) responded to clicks since change 37. Focus now drops after the release is handled; `test_a_click_presses_focusable_buttons` sends a real press and release (section 12).

Changes after v1.0 (deploy):

40. The Windows export moved out of the site build into its own CI job that retries a crashed export; a crash no longer stops the Pages deploy (section 18).

Changes after v1.0 (battle hotkeys):

41. Battle hotkeys: I, U, A, R, and Esc (or gamepad Start) open Gear, Upgrades, Ascension, Records, and Settings; Page Up and Page Down step the speed. `Hotkeys` installs them as InputMap actions at start-up; `battle_view.gd` handles them (section 12).

Changes after v1.0 (controller hotkeys and rebinding):

42. Controller hotkeys (d-pad Left, Up, Right, and Down open Gear, Upgrades, Ascension, and Records in battle; RT and LT step the speed) and a Controls panel where every keyboard and controller binding can be changed, swapped, and reset. `Bindings` replaces `Hotkeys` and owns the defaults, rebinding, and the saved `bindings` setting. Battle hotkeys now act in `_input`, ahead of menu navigation, so the d-pad opens panels at the battle base but still moves focus inside panels (section 12).

Changes after v1.0 (bosses):

43. Bosses loom (2.5x size, aura, breath) and fall like 16-bit RPG bosses: two white crashes, a red burn, a top-down scanline dissolve under rolling explosions, and a final blast (`BossDefeatFx`), then an original synthesized fanfare. The next stage waits for both through `Game.hold()`, a real-time pause of the tick driver that never changes results (sections 11 and 12).

Changes after v1.0 (regroup loop):

44. A regroup no longer looks like a stage stuck in a loop. It was 10 repeat wins after every wipe (11 fights at one stage, and a party at its wall went 7 x11, 8, 9, boss 10 wipe, 7 x11 ...), shown only in the log. Now the party fights the knocked-back stage 3 times and the third win pushes on; each regroup battle is marked, and the top bar shows REGROUP 1/3 to 3/3 next to the stage. Wipes per hour rise (about 57 over a 10-hour idle run, was 33), but level 250 comes slightly sooner. Old saves owing more wins are clamped on load (sections 2, 4, 5, 6, and 17).

Changes after v1.0 (blitz):

45. Blitz: after the first ascension, the BLITZ button (B / controller Y) rushes every stage up to the next boss at 16x, then drops back to the chosen speed for the boss; a wipe or a second press ends it early (sections 2, 5, 12, 13, and 17). The sim is untouched: `Blitz` holds the rules, StageLoop marks and tallies the rush (`blitz` and `blitz_end` events), the tick driver only runs it faster, and nothing new is saved. New balance fields `blitz_unlock_ascensions` (1), `blitz_speed` (16), and `blitz_sfx_gap_pct` (400); `Events.blitz_changed`; dev arguments `--ascensions=N` and `--blitz`. The top bar now drops its nav buttons' words in narrow windows; at 4:3 the menu had already run into the gold readout, and the new button made that worse.

Changes after v1.0 (effects and sound pass):

46. A pass on hit, skill, and boss effects and on every sound, for a more majestic, sleek, and vibrant finish (sections 11, 12, 13, 16, and 17). Effects are now soft additive light from three gradient textures (`FxDraw`, `FxPool`) instead of flat lines and circles: reworked hit sparks (anamorphic gun flares, tapered blades with afterimages, turning spell sigils) plus a burst for every fall, a new `SkillFxPool` for skills, enrage, heals, shields, level-ups, summon portals, and gold, enemies warping in, fading falls, and popping damage numbers. The boss's fall gains a tremble, god rays, embers off the dissolve, billowing fireballs, a gathering charge, a field-wide shockwave that bends the picture (`shockwave.gdshader`), a ground ring, a pillar of light, and an afterglow, then an amber VICTORY card during the fanfare. Every sound is resynthesized in stereo at 44.1 kHz (unison, panning, a stereo hall, echo, crackle, choir formants, a soft clipper; the menu cues no longer use the v0.1 note lists), the fanfare keeps its tune in a fuller arrangement, and two cues join the boss's fall, `boss_rumble` and `boss_charge` (rolling bursts fall quiet during the charge). The imported SFX grow from about 0.8 MB to about 2 MB; the web build decodes them all at boot (about 0.2 s) so no first play hitches. `tools/fx_showcase.gd` plays every effect and a boss fall for movie checks.

Changes after v1.0 (auto blitz):

47. Auto blitz: from the second ascension an AUTO toggle (N / controller X) next to BLITZ starts every rush by itself, so the squad races from boss to boss and fights each boss at the chosen speed. A new rush waits for the next battle to be under way, stopping a rush with BLITZ turns it off, and the setting is saved with the run (`auto_blitz`). New balance field `blitz_auto_ascensions` (2) and dev argument `--auto-blitz` (sections 2, 5, 12, 14, and 17).

Changes after v1.0 (mobile pass, v1.1):

48. Phones and tablets get their own layout; desktop is unchanged (sections 12, 13, 16, 17, and 18). A new `Layout` autoload classifies the window (size class, orientation, safe area) and swaps the canvas for a phone-sized one, so each screen reflows instead of shrinking: an upright battle screen with a status strip, a bottom action dock, a log ticker, and enemies above the party; a sideways one with a single top bar; full-screen panels that scroll as one page; a centered title and a scrolling starter pick. Touch-target and font minimums are theme tokens (`Mobile` constants) that `Layout` enforces on every button, slider, and theme font. New: a pause button and menu (`PauseView`, `Game.paused`), long-press tooltips and drag scrolling with a glide (`TouchTips`), haptics through the web vibration API, the Reduce effects and Vibration settings (`reduce_effects`, `haptics`), a `DockButton` theme type, sharper icons redrawn from their SVGs, Paste from clipboard in Backup, and a web manifest. The web shell gains the safe-area probe, a viewport that holds its width through rotation, and home-screen tags. The sim is untouched. The test runner now awaits coroutine tests. Dev argument `--layout=mobile|desktop` (web: `?layout=`). Not done in this pass: a text-size option, colorblind cues beyond the existing labels, a frame-rate profile on real phones, and the first-load size (still about 14 MB).

Changes after v1.1 (gear selling on phones):

49. On the mobile layout the Gear panel's action row (auto-equip, Sell All Junk, Sell Artifacts) moves from the bottom of the page to just under the unit buttons. The page scrolls past the equipped pieces and the whole bag there, so selling took a long scroll; desktop, where the bag scrolls on its own and the row is always in view, keeps it at the bottom (sections 12 and 17).

50. The Gear panel's action row sits under the unit buttons on desktop too (it was at the bottom of the panel), so the panel reads the same on every layout: units, actions, then worn gear and the bag. The worn pieces can no longer push the panel's content past its frame, as a unit wearing an artifact or two (wrapped stat lines) did: on desktop the portrait shrinks to make room (230 px down to 110), and past that the worn pieces scroll inside the panel (sections 12 and 17).

Changes after v1.1 (short numbers):

51. Large numbers no longer push the interface around (sections 12 and 17). Every on-screen quantity is a short number (`UiFormat.short_text`: every digit under 100,000, then K, M, B, T with one decimal under 100 of the unit, then `1.2e15`), full figures move to tooltips, and every box a number sits in keeps the width of the widest short number (`UiFormat.reserve_width`). Before, gold, costs, and totals in full digits widened the Upgrades panel past its frame at high levels (cards ran off the right edge), dropped the top bar's nav words once the gold readout grew, slid the coin on phones, rewrapped the Upgrades summary and the Ascension shards line as gold ticked, and grew record tiles and the grid. Now the Upgrades summary and shards line are chips (`OverlayPanel.chip_row`), desktop upgrade cards stack their text over the buy button, record values fit their tile by stepping the font down, the bag's score column is right-aligned at a fixed width, and the battle log and floating numbers use the same short form. Display only: no balance, cost, or save change.

Changes after v1.1 (auto-sell and artifact keeping):

52. From the third ascension the gear screen offers Auto-sell junk and Auto-sell artifacts: when a drop lands, the sim puts on any upgrade (auto-equip), then sells the junk and bag artifacts the toggles cover, also during offline catch-up and blitz rushes. From the fifth ascension, ascending keeps worn artifacts on their units and first sells the bag's artifacts and junk for gold (sections 3, 8, 14, and 17). New balance fields `auto_sell_ascensions` (3) and `keep_artifacts_ascensions` (5); new saved run fields `auto_sell_junk` and `auto_sell_artifacts` (older saves load with both off); SELL events gain `FLAG_AUTO` and `FLAG_ASCEND`; the offline and blitz gold totals now include sales. With the toggles off, and before the fifth ascension, results are unchanged.

Changes after v1.1 (the Ascension chamber):

53. The Ascension screen is rebuilt as the Ascension chamber (sections 8, 12, and 17). A fixed `Rift` palette in theme.tres (BG, PANEL, BORDER, TEAL, VIOLET, AMBER, TEXT, TEXT_2; skipped by the accent recolor) and `RiftStyle` give it a nearly opaque bevelled frame sized to the window (90% wide, up to 1728 x 1012, scrolling inside if ever too short), Orbitron headings, and Rajdhani text. The header carries the count and the shards on hand; the Rift Perks fill two thirds in three columns by two rows of `PerkCard`s with an icon each (new hand-drawn SVGs), the rank with pips for capped perks, the effect per rank (the data descriptions are per rank, not totals), the limit, the total now and after the next rank (`PerkText`, from the rules' own functions), and a buy area with written states; the next ascension fills the last third (rewards, NOW and AFTER bonuses, RESETS and KEEPS, the ascension V artifact milestone, the requirement with the blocking reason, Ascend). Ascend opens `AscendConfirm` instead of a second press. Phones and tablets put the summary first with its details folded and drop to two or one card columns. `OverlayPanel` gains `frame_surface()`, `frame_margin()`, `scrolls_on_desktop()`, `header()`, and `title_label()`; `RiftPerks` gains `start_stage_with`, `start_stage_cap`, `start_level_with`, and `start_level_cap` (the run rules now call them; same results), and `Game` gains `offline_cap_for`. `Game.buy_perk` now returns its result and, like `Game.ascend`, saves at once. New dev arguments `--shards=N` and `--perks=id:level,...`. No balance, cost, or formula change.

Changes after v1.1 (Gear and Upgrades screens):

54. The Gear and Upgrades screens are rebuilt in the Ascension chamber's look, from the approved concepts (sections 3, 7, 12, and 17). `RiftPanel` holds the shared frame and header; `RiftKit`, `RiftSwitch`, and `RiftPriceButton` are the shared controls; new icons cover each gear base, the four upgrade tracks, and the screens' furniture. Rules are unchanged; what the screens now do: bulk sales and turning on auto-sell for artifacts confirm first and sell exactly the confirmed bag pieces (`Selling.sell_confirmed`, `Game.sell_confirmed`, which also saves at once); `Game.equip`, `Game.recruit`, `Game.buy_upgrade`, and `Game.set_active` return their results, and a purchase or hire saves at once; the artifact sale shows NO ARTIFACTS TO SELL instead of hiding; the auto-sell switches show locked, with the ascension that unlocks them, instead of hiding (on phones they still give up their room); the bag rows' figure is labelled SCORE (the auto-equip score change), and a manual equip may pick a lower score as before (auto-equip still only acts when gear drops or when it is turned on).

55. Gear pieces show painted art (sections 12 and 18, "Gear art"). Six of the eight planned sheets are in (blades and polearms, impact, ranged, arcane, body armor, jewelry; 144 of 192 icons; helmets/shields/gauntlets/boots and magitek relics are not yet supplied), and `tools/gear_icons/extract_gear_icons.py` cuts them. All 14 gear bases have art: Arc Blade, Rivet Maul, Sigil Revolver, Ward Staff, Focus Lens, Mind Prism, Clockwork Charm, Ember Sigil (arcane foci), Brass Cuirass, Plated Coat, Rune Harness, Ion Weave, Ion Band, Ward Ring. The other 130 icons stay in `art/gear_icons` for later bases. New: `ItemIcon` (one picture for bag rows, worn cards, and hover tooltips, with the artifact layers), `GearArt`, `GearTooltip`, `GearItem.is_artifact()`, the ARTIFACT badge, and a Gear tab in the art gallery; on phones a bag artifact's badge sits under its category line. Presentation only: no balance, drop, sale, auto-equip, ascension, or save change.

Changes after v1.1 (improvement pass: speed and pacing):

56. Speeds unlock by ascending, and every run starts at 1x (sections 2, 5, 6, 12, 14, and 17). Before, 1x, 2x, and 4x were free from the first battle and a run kept whatever was last picked, so most play happened at 4x, too fast to read. New balance fields `speed_unlock_ascensions` (0, 1, 2), `boss_entrance_ms` (1300), and `boss_entrance_reduced_ms` (500); new `SpeedRules` and `SaveMigrations`; save version 2 with a backup before migration (a migrated run starts at 1x once). Locked speeds, BLITZ, and AUTO show greyed and name their unlock instead of hiding (the phone dock always has its six buttons, and is now measured with its words on: it overflowed the safe area by 8 px whenever the words were measured off). A boss's entrance holds the fight (it used to be struck mid warp-in at 2x and 4x), and the fanfare wait follows a speed change (`Game.hold_through`). `Game.start()` and `Game.stop()` clear any hold: one left by an earlier battle screen used to stall the next (it made `test_layout`'s pause-menu test fail on some runs). Sim, rewards, offline catch-up, and blitz are untouched: `tests/test_speed.gd` replays scenarios recorded from the build before the change and gets the same totals. Measured at 1x on a fresh run with the unchanged balance: first hit at 2.2 s, first kill, win, drop, and equip between 11 s and 35 s (32.2 s in the logged run), the stage 10 boss first met after 6 to 33 minutes and first beaten after 34 to 56 minutes (17 to 30 wipes on the way), the first hire after 25 to 32 minutes, and level 50 after 3 h 15 min to 3 h 50 min. The opening is tuned later in this pass (change 58).

Changes after v1.1 (improvement pass: readable hits):

57. Hits get room to read (sections 6, 11, 12, 13, and 17). `Events.show_event` and `BeatQueue` pace what is shown: a cast before its blows, the blows of a skill one after another, a shield's soak before the damage, a beat after a shield and before a result, all in real time and never at the sim's cost (a critical hit's beat is ready for change 60). The attacker steps toward its target as it strikes. Sound voices are taken by importance (`sfx_priority`), so a skill's cue, a level-up, or a boss's blast is no longer cut off by the next hits. A boss win and a boss battle's start wait for their events to be shown before the next tick. New balance fields `beat_cast_ms` (200), `beat_strike_ms` (70), `beat_turn_ms` (60), `beat_absorb_ms` (90), `beat_shield_ms` (150), `beat_crit_ms` (120), `beat_result_ms` (120), `beat_max_lag_ms` (600), `beat_reduced_pct` (50), `lunge_px` (26), and `lunge_ms` (240); `BattleEvent.FLAG_CRIT` is reserved. No new effect was added without a combat event behind it. The settings screen already had the music and effects volumes and Reduce motion; a test now holds them there.

Changes after v1.1 (improvement pass: opening loop and guidance):

58. The opening is tuned through data and the battle screen says what to do next (sections 3, 4, 12, 14, and 17). With every run now at 1x, the first hire took about half an hour and the first boss fell after 34 to 56 minutes and 17 to 30 wipes. New `Opening` rules, all balance or definition data and none reaching past the opening: lighter enemies on stages 1 to 5 (`opening_stages`, `opening_enemy_hp_pct` 60), certain drops there (`opening_drop_pct` 100) with a weapon first (`first_drop_slot`), a 60 gold first level for each upgrade (`UpgradeDef.intro_costs`), and 100, 500, and 1,500 for the first three hires (`recruit_intro_costs`). Later stages, levels, and hires keep their formulas: the reward totals recorded before the pass (change 56) are unchanged. New `Guide` and `GuideStrip`: the objective line, the Next strip (next buy, next unlock), and eight one-time hints kept in the save (`hints_seen`, save version 3, `hint_hold_ms` 14000, `hint_gap_ms` 4000). The web build's sound hint moved up to clear the guide. Measured results are in section 4, "The opening".

Changes after v1.1 (improvement pass: artifacts, protection, comparisons):

59. Artifacts get identities, pieces can be protected, and gear is compared stat by stat (sections 3, 12, 14, and 17). Before, every artifact gave the same +15% damage, nothing stopped a bulk sale or auto-sell from taking a piece the player wanted, a single piece could not be sold, and a bag row showed only a score. New `ArtifactEffectDef` data (eight effects, each on an existing stat or battle rule) and `Artifacts` (what an artifact is, its effect, its one sentence, the journal). `GearItem` gains `effect` and `protected`; `GearMath.Totals` gains the effect totals and `CombatantFactory` applies them; a battle announces a shield that is up from the start. `Selling` leaves protected pieces out of every bulk sale and auto-sell and adds `sell_one` (a protected piece only once confirmed); `Inventory.add` never discards a protected piece. `GearCompare` writes the stat difference for bag tooltips and loot notices; the drop event carries the piece and what it is measured against. The Gear screen gains PROTECT and SELL on every row, PROTECT on worn cards, a lock on `ItemIcon`, a one-piece `SellConfirm`, and the `ArtifactJournal`. Save version 4 names the legacy effect on old artifacts and starts the journal from what a run owns. Nothing here changes a run without artifacts: the reward totals recorded before the pass (change 56) are unchanged, and the effect roll does not draw from the loot stream. Auto-equip still scores all artifacts alike. The artifact art, frame, glow, and badge (change 55) are unchanged; the badge now names the effect.
