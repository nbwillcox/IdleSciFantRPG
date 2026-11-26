# Idle SciFi RPG: Architecture

**Status:** v0.3. Design follows the interview answers. Items marked *assumed* are my defaults, listed in section 20 for confirmation. Section 21 logs where the build departs from earlier versions of this doc.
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
- **Wipes.** A wipe drops the stage counter by 3, not below 1. You keep levels, gear, and loot.
- **Levels.** No cap. Each level adds a fixed amount to each ability score.
- **Gold.** The only currency. Each kill pays a few gold. The amount rises linearly with stage and with each ascension.
- **Loot.** Equipment with slots and rarity tiers. Loot is the main source of stats, power, and damage.
- **Ascension.** Optional from level 50. It resets levels, XP, gear, and the stage counter to 1. It keeps recruited units, unlocked environments, and gold. Each ascension adds a permanent percentage bonus to all stats.
- **Recruiting.** The permanent upgrades menu has a recruit section with 20 unique units. You start with one and can hire up to 10 in total.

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
- **Stage ramp:** every 20 stages adds 25 percentage points to the chance of a drop above common, capped at 100. The ramp follows the stage, so it resets on ascension.
- **Artifacts:** red gear does not drop until the third ascension. The first artifact drop is not announced in advance.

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

**Recruit cost.** The nth hire costs `1000 x 2^(n - 1)` gold. Filling the roster to 10 takes nine hires if the starting unit counts toward the ten: 511,000 gold in total (*assumed*).

## 5. Stage and wipe loop

1. Start at the current stage. Enemies (1 to 5, *assumed*) appear on the right; the active party is on the left.
2. The battle runs in ticks (section 6). Each kill pays gold. Each victory pays XP to active units (100%) and reserves (50%, *assumed*) and rolls for loot.
3. Victory: the stage counter goes up by 1.
4. Wipe: the stage counter goes down by 3, not below 1. Nothing permanent is lost.
5. Idle play: stages advance automatically after a 3 s intermission (*assumed*).

## 6. Combat core

- **Ticks:** 10 per second at 1x; 2x and 4x run 20 and 40 per second. The sim does not depend on frame rate.
- **ATB:** integer gauge 0-1000. Each tick adds `base_fill x zeal_pct / 100`, with `base_fill = 40`. At 1000 the unit makes a basic attack and resets to 0.
- **Targets:** the party attacks a random living enemy; enemies attack a random living active party member.
- **Hits:** roll 0-99. A roll under the dodge % is a dodge. Otherwise `raw = power + channel_mod + gear`, scaled 90-110%, minus RES reduction, minimum 1.
- **Events:** dictionaries `{kind, tick, src, dst, value, flags}`. Spawn, drop, recruit, and unlock events also carry `def` (the definition id). Views consume them; the sim never references visuals.
- **ATB gauges** are not events: `Events.atb_updated` sends one reused `PackedInt32Array` per frame.
- **Determinism:** integer math and named RNG streams stored in the save.

Basic attacks only in v0.1. `SkillDef` is the extension point for later attacks.

## 7. Units and roster

- **Pool:** 20 unique units, all listed in the recruit section.
- **Roster:** up to 10. You start with one. Hires are permanent.
- **Identity:** each unit has a fixed stat spread that leans toward one channel (melee, ranged, or caster), plus a flavor look from one of four flavors: gun magic, magitek, magical engineering, or steampunk. Passives and attacks come later.
- **Party:** up to 4 fight at once. The rest are reserves.

## 8. Ascension

- Available from level 50. Optional. Levels keep climbing with no cap if you don't ascend.
- **Resets:** levels, XP, gear, and the stage counter (to 1).
- **Keeps:** recruited units, unlocked environments, gold, and the ascension count.
- **Effects:** the permanent stat bonus grows with each ascension. Red artifacts begin dropping at the third ascension.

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
- Format: music 96 kbps MP3 (no Vorbis encoder is available locally); SFX 16-bit WAV.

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
- Fonts (SIL OFL): Orbitron for headings, Rajdhani for UI.
- Feedback: 80 ms white flash on hit, 2 px shake, pooled damage numbers (pool of 64). Red artifacts get a subtle glow.
- HP bar: lime; amber below 50%; magenta below 25%.

## 13. Architecture

**Layers.**
1. **Core** (`src/core`): pure GDScript (`RefCounted`). No Nodes, no wall-clock time, no file I/O.
2. **Services** (autoloads): own state, the tick driver, saves, and timers. They call Core and publish events.
3. **Views** (`scenes`, `view`, `fx`, `ui`): draw state and send commands. Views never compute damage, gold, drops, or XP.

**Autoloads.** `Events` (signal hub), `Data` (loads definitions), `Game` (state, tick driver, stage and wipe logic), `SaveService` (versioned saves, offline catch-up), `EnvDirector` (environments, weather, timers), `Audio` (music crossfades and SFX).

**Data (`data/`).** Resources: `AbilityBlock`, `UnitDef` (20 entries), `EnemyDef` (with a boss flag), `GearDef` (slot and base stat), `RarityDef` (six tiers), `AffixDef` (later), `SkillDef` (`data/skills/`), `EnvironmentDef`, `BalanceConfig`. `data/catalog.tres` indexes every definition; `data/audio.tres` holds the track list and SFX.

**Runtime.** `Unit`, `Battle`, `Inventory`, `StageState`, `AscensionState`: RefCounted objects. Saves are plain Dictionaries.

**Folder layout.**
```
Idle SciFi RPG/
├─ project.godot
├─ export_presets.cfg
├─ src/
│  ├─ core/        (stats, progression, combat, loot, stages, rng)
│  ├─ autoload/    (Events, Data, Game, SaveService, EnvDirector, Audio)
│  ├─ scenes/      (boot, battle, recruit, gear, ascension)
│  ├─ view/        (scene scripts)
│  ├─ fx/          (weather, flashes, damage-number pool)
│  └─ ui/          (theme.tres, fonts, controls)
├─ data/           (units/, enemies/, gear/, rarities/, environments/, skills/,
│                   balance.tres, catalog.tres, audio.tres)
├─ assets/         (bg/, sprites/, ui/, audio/)
├─ tests/
├─ tools/comfy/    (workflow JSON, prompts, seeds)
├─ LICENSE  README.md  ARCHITECTURE.md  THIRD_PARTY.md  NEW_SESSION_PROMPT.md
├─ .gitignore  .gitattributes
```

## 14. Persistence and offline play

- File: `user://save.json`. Fields: `version`, `seed`, `last_seen_unix`, `stage`, `level`, `xp`, `gold`, `ascensions`, `ascension_bonus`, `roster`, `party`, `gear`, `env`, `settings`, `rng_states`.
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
3. Every image prompt starts with the style line: "high-detail digital painting, bright saturated neon palette, strong rim light, cyan magenta amber accents, hard sci-fi silhouettes, cinematic contrast." Negative: "muddy, desaturated, blurry, watermark, text."
4. Music: one prompt per environment family, plus the battle loop. Prompts, seeds, and workflow JSON are saved in `tools/comfy/`.
5. Third-party notices (model and font licenses) go in `THIRD_PARTY.md` when assets ship.

**Not installed, needs approval:** Flux.1 schnell, only if SDXL falls short. No background-removal model is used.

**Budgets (targets):** background 350 KB or less; sprite 80 KB or less; music about 0.7 MB per minute (96 kbps MP3); first load 25 MB or less compressed. Measure at M0 and adjust.

## 16. Performance rules

- No per-tick allocation beyond reused arrays.
- At most about 300 live nodes in the battle scene. Pool damage labels and hit sparks.
- CPUParticles2D only; cap particles per weather preset.
- Update bars on events, not every frame.
- One background plate in memory at a time.
- Targets: 60 FPS on a mid-range laptop in Chrome or Edge; one tick under 1 ms for a 4-vs-5 battle.

## 17. Testing

- Headless: `K:\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe --headless --path "K:\Idle SciFi RPG" -s res://tests/run_all.gd`
- Required tests: ability modifiers; linear growth; XP curve; ATB ticks; battle determinism (same seed, same event hash); boss on every tenth stage; wipe knock-back (-3, floor 1); ascension reset and bonus; gold formula; recruit costs; drop ramp (+25 per 20 stages, cap 100); item level scaling; offline determinism; save round-trip.
- Balance report: simulate 10,000 stages per configuration; print drop rates by tier, gold per hour, and time per stage.

## 18. Build, export, deploy

- **Web export preset:** Thread Support off; Compatibility renderer; output `build/web/index.html`. Standard 4.7.2 export templates are installed at `%APPDATA%\Godot\export_templates\4.7.2.stable\`.
- **Local check:** serve `build/web` with any static server and open it in a browser.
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

## 20. Assumptions to confirm

These are my defaults. Anything you don't correct stays as written.

1. Platforms: Windows desktop and web browsers, mouse first. No mobile in v0.1.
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
