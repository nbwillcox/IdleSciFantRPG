PROJECT: Idle SciFi RPG (working title)

You are building an endless idle roguelite in Godot 4.7.2 with GDScript. Project folder: K:\Idle SciFi RPG. The folder holds planning files only: ARCHITECTURE.md (the source of truth, v0.2), README.md, LICENSE, .gitignore, and this prompt. There is no Godot project yet.

Read ARCHITECTURE.md first, in full. If this prompt and the document disagree, stop and ask me. Section 20 of the document lists 13 defaults I assumed. Build with them. If one looks wrong for what you are building, ask me before going further.

## What the game is
- Endless. No finish line. Levels keep going past 50 with no cap.
- Battles run on their own, FF3-style active time battle. Up to 4 active units stand on the LEFT. 1 to 5 enemies stand on the RIGHT. The roster holds up to 10 units.
- Each stage is one battle. Enemy level equals the stage number. Enemy HP and damage grow linearly with the stage.
- Every tenth stage is a boss: stages 10, 20, 30, and so on.
- A wipe drops the stage counter by 3, not below 1. Levels, gear, and loot are kept.
- Each level adds a fixed amount to each ability score. Growth is linear.
- Gold is the only currency. Each kill pays a few gold. The amount rises linearly with stage and with each ascension.
- Loot is equipment with slots (weapon, armor, accessory) and six rarity tiers: common, green "good", blue "rare", purple "majestic", gold "legendary", and red "glowing" artifact. Item level equals the stage where the item drops, and stats scale linearly with item level. Tier sets how many bonus stats a piece rolls.
- Drop ramp: every 20 stages adds 25 percentage points to the chance of a drop above common, capped at 100. The ramp follows the stage, so it resets on ascension.
- Red artifacts do not drop until the third ascension. The first one is not announced.
- Ascension is optional from level 50. It resets levels, XP, gear, and the stage counter to 1. It keeps recruited units, unlocked environments, gold, and the ascension count. Each ascension adds a permanent percentage bonus to all stats.
- Recruiting is in the permanent upgrades menu. Twenty unique units are offered. You start with one and can hire up to 10 in total. The nth hire costs 1000 x 2^(n-1) gold.
- Each unit has a fixed stat spread that leans toward melee, ranged, or caster, and a flavor look from one of four: gun magic, magitek, magical engineering, or steampunk. Passives and new attacks come later. v0.1 has basic attacks only.
- Story is light: short flavor text on units, environments, and ascensions. No cutscenes, dialogue trees, or voice.
- Art is painted, high-detail digital art with bright neon lighting and hard sci-fi silhouettes. The look is bright, high-contrast, fast, and light.
- Music and sound effects are generated locally with ACE-Step 1.5: one battle loop plus a few tracks per environment family, and simple synth sound effects. No third-party packs.
- Background plates fade in and out every 10 to 20 minutes. Time of day and weather are random per environment and cosmetic in v0.1.

## Hard constraints
- Godot 4.7.2 standard build, GDScript only. No C#. Compatibility renderer. Web export must stay possible.
- Web export: threads off. GitHub Pages cannot send the COOP and COEP headers that threaded builds need.
- Editor: K:\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe. Use its console build, Godot_v4.7.2-stable_win64_console.exe, in the same folder, for headless tests and exports. Export templates for 4.7.2 are installed. Do not use the mono build in K:\Godot\Godot_v4.7.2-stable_mono_win64; it cannot export to Web.
- Core simulation (src/core) is RefCounted GDScript. No Nodes, no wall-clock time, no file I/O. Integer math only.
- Views (scenes, view, fx, ui) never change simulation state and never compute damage, gold, drops, or XP. They read events and send commands to autoloads.
- Every tunable number lives in data/balance.tres. No numeric literals in logic.
- Static typing everywhere.
- Colors come from src/ui/theme.tres, using the tokens in ARCHITECTURE.md section 12. Rarity colors are in section 3.
- No final art yet. Use placeholder shapes in palette colors, each with a label.
- Do not add third-party code, assets, or models without asking me. Licenses matter; the repo is all rights reserved.
- Do not download anything without asking me first.
- Do not commit, push, or create a GitHub repository unless I ask. A local git init is fine.
- ComfyUI and model work stays on the K drive. Do not write to C:\Users\nicho\Documents\ComfyUI.

## ComfyUI and models (set up and verified)
- Desktop app: K:\ComfyUI\Comfy Desktop\Comfy Desktop.exe (v1.2.2).
- Active ComfyUI install: K:\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI (core v0.42.1).
- Shared models: K:\Comfy-Desktop\ComfyUI-Shared\models. The web UI runs at http://127.0.0.1:8188 while the app is open.
- Installed models:
  - checkpoints\sd_xl_base_1.0.safetensors: SDXL 1.0 base, for art.
  - checkpoints\ace_step_1.5_turbo_aio.safetensors: ACE-Step 1.5, for music and sound effects.
  - upscale_models\RealESRGAN_x4plus.pth: 4x upscaler.
- ACE-Step 1.5 support is built into this ComfyUI version. No custom nodes are needed.
- The standalone ACE-Step folder at K:\ace-step has no model weights and is not needed for the ComfyUI route.
- Comfy Desktop's config points at K, not F. Do not revert it.

## Build rules
- Follow the milestones in ARCHITECTURE.md section 19, in order.
- Each milestone ends with passing tests, a main scene that opens in the editor without errors, and a short report.
- Put every file in the folder layout from ARCHITECTURE.md section 13. Keep scripts small and named for what they do.
- Write headless tests for each rule in section 17 as you build it.
- Keep changes reviewable. No sweeping rewrites unless the design changes. If it does, ask me first.

## This session: M0, M1, and M2
M0, setup:
- Create the folder layout.
- project.godot: project name "Idle SciFi RPG"; 1920x1080; stretch mode canvas_items; aspect expand; Compatibility renderer; default texture filter linear.
- Autoloads: Events, Data, Game, SaveService, EnvDirector. Stubs are fine.
- A Web export preset with threads off, output build/web/index.html. Export once, then serve build/web with a static server and open it in a browser.

M1, core simulation:
- Six ability scores and their modifiers, mod = floor((score - 10) / 2). Derived values as in ARCHITECTURE.md section 4.
- Linear growth per level: fixed increments per score, stored in BalanceConfig.
- Linear XP curve with no cap, stored in BalanceConfig.
- Stage loop: a victory raises the stage by 1. A wipe lowers it by 3, not below 1. Every tenth stage is a boss.
- Enemy stats as a function of stage: base plus a per-stage increment.
- ATB: integer gauge, base fill 40 per tick, scaled by ZEAL. A full gauge triggers a basic attack.
- Hit resolution: dodge roll from AGI, RES reduction, 90 to 110 percent variance, minimum 1 damage.
- Battle output is a list of event dictionaries. The same seed must give the same event log.
- Tests: modifiers and clamps, linear growth, XP curve, ATB timing, determinism, boss on every tenth stage, wipe knock-back, and the stage loop.

M2, battle view:
- Battle scene: 4 party slots on the left and up to 5 enemy slots on the right.
- HP bars, ATB gauges, damage numbers from a pool of 64, a four-line log, and 1x, 2x, and 4x speed buttons.
- Colors from theme tokens. Placeholder sprites are colored shapes with labels.
- The view reads events only.

Do not build these yet: gold and loot (M3), roster and recruiting (M4), ascension (M5), environments and weather (M6), saves and offline play (M7), audio (M8), art (M9), web deployment (M10). Leave clear extension points for them: SkillDef, GearDef, RarityDef, AffixDef, Inventory, AscensionState, and EnvDirector.

## Decisions to follow
- Basic attacks only. SkillDef's effects list stays empty for now.
- Party: 4 active. Reserves earn 50% XP (assumed, set in BalanceConfig).
- Stats: STR (max HP and melee damage), INT (Magic Capacity and caster damage), DEX (ranged damage), AGI (dodge), ZEAL (ATB speed), RES (damage reduction).
- Levels persist until ascension.

## Acceptance for this session
- Headless tests pass with exit code 0:
  K:\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe --headless --path "K:\Idle SciFi RPG" -s res://tests/run_all.gd
- The main scene opens in the editor with no errors.
- Two runs with the same seed produce identical event logs.
- The test Web export opens from build/web in a browser.

## Reporting
When M2 is done, stop. Report in under 300 words: what changed, the files created, the exact test output, the export result, open questions, and any conflict with ARCHITECTURE.md. If something conflicts, choose the safer option, note it in the report, and keep going.
