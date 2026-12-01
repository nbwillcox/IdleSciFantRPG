# Power baseline

Measured with `tools/power_curve.gd` (the real factories and the real `Battle`), 3 seeds per cell.

    godot --headless --path . -s res://tools/power_curve.gd -- --runs=3

## E0: before the endgame pass (commit 11d183a)

**The party model.** Four units at level = stage, best-roll gear at item level = stage (Glowing artifacts with Keen Edge, Executioner, and Arc Conduit from the third ascension; Legendary before), the Precision doctrine from the first ascension, permanent upgrades at what the climb's gold buys (the `upg` column, levels per track), and 0, 3, or 6 mythic relics. Rift Perks change no fight and are left out. Level = stage is an assumption: `--level_pct=` moves it.

**Reading the table.** A round is one turn for the busiest fighter of a side; ticks are sim ticks (10 a second at 1x). `hits` is the blows that landed on the boss before it fell. "wiped by" is the same fight with the party unable to hurt the enemies: how long until the party is down, or `never` when the battle times out (6,000 ticks) first.

**What it shows.**

- The complaint is real. At stage 3000 a party with 10 ascensions kills a boss in 2 ticks with 5 hits (2 hits with six relics); at 25 ascensions in 1 to 2 ticks; at 50 ascensions the boss falls to 1.3 hits. A super boss lasts 1 to 8 ticks. A normal wave is gone in 1 to 2 ticks.
- From 5 ascensions on, nothing at any measured stage can kill the party: every "wiped by" cell reads `never`. Party defense passes the enemies' attack (4,882 against a boss's 5,404 raw at stage 3000 and 10 ascensions, 6,290 with relics), so hits fall to a few hundred points against 0.5 to 4.9 million HP.
- Why. Enemy HP, attack, and defense are `base + per_stage x stage`: one linear term (boss HP 72.1K at stage 3000). The party's level and item level are linear in stage too, but they are then multiplied: +10% to every score and to gear per ascension, +1% damage and HP per upgrade level, artifact effects (critical chance and damage, chains), the doctrine, and relics. The party column `raw/round` goes from 24.9K (0 ascensions) to 613.6K (50 ascensions, six relics) at the same stage while the boss stays at 72.1K.
- A turn is a tick at depth. The turn gauge fills by `fill` a tick and takes a turn at 1,000; past a fill of 1,000 every fighter acts every tick, so even a fight that lasts many rounds is over in a second or two, and speed bonuses past that point do nothing.
- With no ascensions and no relics the game is in its intended shape: a boss takes 12 to 16 rounds and a super boss 34 to 51.

**Mythic bosses** (`tools/mythic/mythic_sim.gd -- --level=300 --asc=10 --runs=200`), wins out of 200:

| relics | Varkhul | Pyrathrax |
|---|---|---|
| 0 | 100 (50%) | 72 (36%) |
| 3 | 193 (96%) | 98 (49%) |
| 6 | 179 (89%) | 57 (28%) |

level = stage x 100%; 3 seeds per cell; rounds/ticks are averages
### 0 ascensions
| stage | level | upg | relics | party raw/round | party HP | DEF | fill | enemy HP/ATK/DEF | boss HP/ATK/DEF | super HP | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wiped by wave | wiped by boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 0 | 0 | 55 | 450 | 1 | 46 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (23) | 2.0 (46) 4.0 | 7.0 (149) 19.3 | never | never |
| 1 | 1 | 0 | 3 | 120 | 845 | 2 | 78 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (16) | 1.0 (13) 1.7 | 3.0 (39) 4.7 | never | never |
| 1 | 1 | 0 | 6 | 187 | 1152 | 2 | 78 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (8) | 1.0 (9) 1.0 | 2.0 (24) 4.0 | never | never |
| 50 | 50 | 1 | 0 | 372 | 3041 | 36 | 161 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 11.3 (69) | 15.3 (96) 24.3 | 50.3 (318) 82.0 | 56.0 (502) [1/3 never] | never |
| 50 | 50 | 1 | 3 | 967 | 6743 | 42 | 432 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 5.0 (15) | 4.7 (14) 4.0 | 10.7 (32) 10.7 | never | never |
| 50 | 50 | 1 | 6 | 1561 | 9762 | 54 | 432 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 2.3 (7) | 3.0 (8) 2.7 | 4.7 (13) 7.0 | never | never |
| 100 | 100 | 2 | 0 | 698 | 5789 | 72 | 283 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 12.3 (48) | 16.3 (64) 26.0 | 51.3 (205) 89.7 | 93.5 (466) [1/3 never] | never |
| 100 | 100 | 2 | 3 | 1832 | 13.0K | 85 | 816 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 4.7 (9) | 5.0 (10) 4.7 | 10.7 (21) 11.0 | 597.0 (4773) [2/3 never] | never |
| 100 | 100 | 2 | 6 | 2947 | 18.9K | 110 | 816 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 2.3 (4) | 3.0 (6) 3.0 | 5.0 (9) 7.3 | never | never |
| 250 | 250 | 7 | 0 | 1745 | 14.4K | 179 | 641 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 10.7 (21) | 14.3 (28) 26.3 | 48.0 (95) 87.7 | 110.5 (331) [1/3 never] | never |
| 250 | 250 | 7 | 3 | 4516 | 32.6K | 211 | 1907 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 4.7 (4) | 4.3 (4) 5.3 | 10.7 (10) 10.7 | 1029.0 (4114) [2/3 never] | never |
| 250 | 250 | 7 | 6 | 7241 | 47.6K | 270 | 1907 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 2.7 (2) | 3.0 (3) 3.0 | 5.3 (5) 8.0 | never | never |
| 500 | 500 | 13 | 0 | 3623 | 30.0K | 360 | 1243 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 9.3 (9) | 15.0 (15) 25.0 | 45.0 (45) 81.0 | 132.0 (264) [2/3 never] | never |
| 500 | 500 | 13 | 3 | 9169 | 67.8K | 423 | 3760 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 3.7 (3) | 4.0 (4) 7.0 | 10.7 (10) 16.0 | 2457.0 (4914) [2/3 never] | never |
| 500 | 500 | 13 | 6 | 14.6K | 99.3K | 541 | 3760 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 3.0 (3) | 3.3 (3) 4.0 | 4.3 (4) 9.7 | never | never |
| 1000 | 1000 | 20 | 0 | 7619 | 62.9K | 719 | 2443 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 7.7 (7) | 14.0 (14) 22.7 | 38.7 (38) 73.0 | 65.0 (65) [1/3 never] | never |
| 1000 | 1000 | 20 | 3 | 18.8K | 142.3K | 844 | 7436 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 4.0 (4) | 4.0 (4) 5.3 | 7.3 (7) 15.0 | 156.0 (156) [1/3 never] | never |
| 1000 | 1000 | 20 | 6 | 29.8K | 208.8K | 1079 | 7436 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 2.7 (2) | 4.0 (4) 5.7 | 4.3 (4) 9.0 | 453.5 (453) [1/3 never] | never |
| 2000 | 2000 | 27 | 0 | 16.0K | 132.2K | 1438 | 4843 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 7.3 (7) | 13.0 (13) 21.0 | 35.7 (35) 67.0 | 70.5 (70) [1/3 never] | never |
| 2000 | 2000 | 27 | 3 | 38.7K | 298.7K | 1688 | 14793 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 4.0 (4) | 4.0 (4) 5.3 | 7.3 (7) 15.0 | 169.5 (169) [1/3 never] | never |
| 2000 | 2000 | 27 | 6 | 60.8K | 439.1K | 2157 | 14793 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 2.7 (2) | 4.0 (4) 5.3 | 4.3 (4) 9.3 | 630.0 (630) [1/3 never] | never |
| 3000 | 3000 | 32 | 0 | 24.9K | 205.4K | 2156 | 7243 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 7.0 (7) | 12.0 (12) 19.7 | 34.0 (34) 63.3 | 75.5 (75) [1/3 never] | never |
| 3000 | 3000 | 32 | 3 | 59.2K | 463.8K | 2532 | 22156 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 4.0 (4) | 4.3 (4) 5.0 | 7.3 (7) 15.0 | 186.5 (186) [1/3 never] | never |
| 3000 | 3000 | 32 | 6 | 92.7K | 682.5K | 3236 | 22156 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 2.7 (2) | 4.0 (4) 5.0 | 4.3 (4) 8.7 | 656.5 (656) [1/3 never] | never |
### 5 ascensions
| stage | level | upg | relics | party raw/round | party HP | DEF | fill | enemy HP/ATK/DEF | boss HP/ATK/DEF | super HP | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wiped by wave | wiped by boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 1 | 0 | 99 | 664 | 4 | 59 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (12) | 1.3 (26) 2.0 | 2.3 (41) 6.0 | never | never |
| 1 | 1 | 1 | 3 | 199 | 1240 | 5 | 99 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (9) | 1.0 (14) 1.7 | 1.0 (14) 2.3 | never | never |
| 1 | 1 | 1 | 6 | 302 | 1691 | 5 | 99 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (6) | 1.0 (7) 1.0 | 1.3 (11) 1.7 | never | never |
| 50 | 50 | 5 | 0 | 671 | 5121 | 64 | 264 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 3.0 (11) | 4.0 (15) 9.0 | 14.3 (57) 23.0 | never | never |
| 50 | 50 | 5 | 3 | 1562 | 10.8K | 68 | 632 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 2.3 (5) | 2.3 (4) 2.3 | 6.0 (12) 6.7 | never | never |
| 50 | 50 | 5 | 6 | 2442 | 15.4K | 81 | 632 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 1.7 (3) | 1.7 (3) 1.7 | 4.0 (7) 5.3 | never | never |
| 100 | 100 | 8 | 0 | 1283 | 10.0K | 126 | 475 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 2.0 (6) | 3.3 (9) 8.3 | 13.7 (40) 24.3 | never | never |
| 100 | 100 | 8 | 3 | 2982 | 21.2K | 135 | 1204 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 2.7 (2) | 3.3 (3) 2.7 | 7.0 (7) 5.3 | never | never |
| 100 | 100 | 8 | 6 | 4638 | 30.6K | 162 | 1204 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 2.0 (2) | 2.3 (2) 1.7 | 5.3 (5) 5.3 | never | never |
| 250 | 250 | 16 | 0 | 3272 | 25.6K | 308 | 1102 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 3.0 (3) | 4.0 (4) 9.0 | 15.7 (15) 24.0 | never | never |
| 250 | 250 | 16 | 3 | 7444 | 54.4K | 331 | 2838 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 2.0 (2) | 2.0 (2) 2.7 | 6.0 (6) 8.0 | never | never |
| 250 | 250 | 16 | 6 | 11.5K | 78.8K | 396 | 2838 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.7 (1) | 1.7 (1) 1.7 | 4.0 (4) 5.7 | never | never |
| 500 | 500 | 22 | 0 | 6760 | 53.2K | 613 | 2155 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 2.7 (2) | 3.0 (3) 7.7 | 12.7 (12) 22.0 | never | never |
| 500 | 500 | 22 | 3 | 15.1K | 112.9K | 660 | 5619 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 2.3 (2) | 1.7 (1) 2.3 | 5.3 (5) 8.3 | never | never |
| 500 | 500 | 22 | 6 | 23.2K | 163.8K | 790 | 5619 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.7 (1) | 1.7 (1) 2.3 | 4.0 (4) 6.3 | never | never |
| 1000 | 1000 | 30 | 0 | 14.3K | 112.2K | 1222 | 4257 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 2.0 (2) | 3.3 (3) 7.3 | 11.7 (11) 21.0 | never | never |
| 1000 | 1000 | 30 | 3 | 31.1K | 237.9K | 1316 | 11132 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 2.0 (2) | 2.0 (2) 3.7 | 4.0 (4) 6.0 | never | never |
| 1000 | 1000 | 30 | 6 | 47.4K | 345.9K | 1575 | 11132 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 2.0 (2) | 1.7 (1) 2.3 | 4.0 (4) 6.0 | never | never |
| 2000 | 2000 | 37 | 0 | 29.9K | 234.9K | 2441 | 8456 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 2.0 (2) | 2.7 (2) 6.7 | 11.3 (11) 20.7 | never | never |
| 2000 | 2000 | 37 | 3 | 63.9K | 497.8K | 2629 | 22171 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 2.0 (2) | 2.0 (2) 3.7 | 4.0 (4) 6.0 | never | never |
| 2000 | 2000 | 37 | 6 | 96.7K | 724.8K | 3145 | 22171 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 2.0 (2) | 1.7 (1) 2.3 | 4.0 (4) 6.0 | never | never |
| 3000 | 3000 | 41 | 0 | 46.0K | 361.7K | 3660 | 12657 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 2.0 (2) | 2.7 (2) 6.3 | 11.3 (11) 19.7 | never | never |
| 3000 | 3000 | 41 | 3 | 97.4K | 766.0K | 3941 | 33216 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 2.0 (2) | 2.0 (2) 3.3 | 4.0 (4) 6.0 | never | never |
| 3000 | 3000 | 41 | 6 | 146.9K | 1116.4K | 4715 | 33216 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 2.0 (2) | 1.7 (1) 2.0 | 4.0 (4) 6.0 | never | never |
### 10 ascensions
| stage | level | upg | relics | party raw/round | party HP | DEF | fill | enemy HP/ATK/DEF | boss HP/ATK/DEF | super HP | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wiped by wave | wiped by boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 1 | 0 | 146 | 864 | 8 | 72 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (10) | 1.0 (10) 1.3 | 1.7 (23) 4.0 | never | never |
| 1 | 1 | 1 | 3 | 284 | 1616 | 8 | 120 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (7) | 1.0 (7) 1.0 | 1.0 (9) 1.7 | never | never |
| 1 | 1 | 1 | 6 | 431 | 2206 | 9 | 120 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (5) | 1.0 (6) 1.0 | 1.0 (6) 1.0 | never | never |
| 50 | 50 | 8 | 0 | 934 | 6991 | 87 | 344 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 2.0 (6) | 3.0 (9) 5.3 | 9.7 (29) 16.3 | never | never |
| 50 | 50 | 8 | 3 | 2135 | 14.7K | 93 | 832 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 2.0 (4) | 1.7 (3) 2.3 | 4.7 (9) 5.3 | never | never |
| 50 | 50 | 8 | 6 | 3321 | 21.1K | 111 | 832 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 2.0 (3) | 1.3 (2) 1.0 | 3.3 (5) 5.0 | never | never |
| 100 | 100 | 12 | 0 | 1783 | 13.8K | 170 | 628 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 2.0 (3) | 2.7 (5) 5.3 | 10.0 (19) 17.7 | never | never |
| 100 | 100 | 12 | 3 | 4071 | 29.1K | 183 | 1593 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 2.0 (2) | 2.0 (2) 2.0 | 5.3 (5) 6.7 | never | never |
| 100 | 100 | 12 | 6 | 6301 | 42.1K | 218 | 1593 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 1.7 (1) | 1.7 (1) 1.3 | 3.3 (3) 5.3 | never | never |
| 250 | 250 | 20 | 0 | 4523 | 35.3K | 412 | 1464 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 2.3 (2) | 2.7 (2) 5.0 | 9.0 (9) 16.0 | never | never |
| 250 | 250 | 20 | 3 | 10.1K | 74.8K | 443 | 3776 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 2.0 (2) | 2.0 (2) 2.3 | 4.3 (4) 5.7 | never | never |
| 250 | 250 | 20 | 6 | 15.6K | 108.4K | 530 | 3776 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.7 (1) | 2.0 (2) 2.0 | 3.3 (3) 5.7 | never | never |
| 500 | 500 | 26 | 0 | 9313 | 73.1K | 820 | 2868 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 2.0 (2) | 2.3 (2) 5.0 | 9.3 (9) 15.0 | never | never |
| 500 | 500 | 26 | 3 | 20.5K | 155.0K | 883 | 7481 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 2.0 (2) | 2.0 (2) 2.3 | 4.3 (4) 6.0 | never | never |
| 500 | 500 | 26 | 6 | 31.4K | 225.1K | 1056 | 7481 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.7 (1) | 2.0 (2) 2.0 | 3.7 (3) 5.3 | never | never |
| 1000 | 1000 | 33 | 0 | 19.5K | 152.8K | 1632 | 5668 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 2.0 (2) | 2.3 (2) 5.0 | 8.3 (8) 14.7 | never | never |
| 1000 | 1000 | 33 | 3 | 42.0K | 323.9K | 1757 | 14835 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 2.0 (2) | 2.0 (2) 3.7 | 4.0 (4) 5.3 | never | never |
| 1000 | 1000 | 33 | 6 | 63.9K | 471.2K | 2102 | 14835 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 2.0 (2) | 2.3 (2) 2.3 | 3.7 (3) 5.0 | never | never |
| 2000 | 2000 | 40 | 0 | 40.7K | 319.7K | 3257 | 11268 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 2.0 (2) | 2.3 (2) 5.0 | 8.0 (8) 14.0 | never | never |
| 2000 | 2000 | 40 | 3 | 86.3K | 677.0K | 3507 | 29555 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 2.0 (2) | 2.0 (2) 3.3 | 4.0 (4) 5.3 | never | never |
| 2000 | 2000 | 40 | 6 | 130.3K | 986.5K | 4196 | 29555 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 2.0 (2) | 2.3 (2) 2.3 | 3.7 (3) 5.0 | never | never |
| 3000 | 3000 | 45 | 0 | 63.1K | 495.2K | 4882 | 16868 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 2.0 (2) | 2.3 (2) 5.0 | 8.0 (8) 13.3 | never | never |
| 3000 | 3000 | 45 | 3 | 132.1K | 1048.2K | 5257 | 44275 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 2.0 (2) | 2.0 (2) 3.0 | 4.0 (4) 5.7 | never | never |
| 3000 | 3000 | 45 | 6 | 198.6K | 1528.5K | 6290 | 44275 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 2.0 (2) | 2.3 (2) 2.3 | 3.7 (3) 5.3 | never | never |
### 25 ascensions
| stage | level | upg | relics | party raw/round | party HP | DEF | fill | enemy HP/ATK/DEF | boss HP/ATK/DEF | super HP | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wiped by wave | wiped by boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 1 | 0 | 267 | 1444 | 18 | 107 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (5) | 1.0 (7) 1.0 | 1.0 (11) 2.3 | never | never |
| 1 | 1 | 1 | 3 | 516 | 2735 | 18 | 180 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (5) | 1.0 (5) 1.0 | 1.0 (6) 1.7 | never | never |
| 1 | 1 | 1 | 6 | 779 | 3747 | 20 | 180 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (4) | 1.0 (4) 1.0 | 1.0 (4) 1.0 | never | never |
| 50 | 50 | 14 | 0 | 1735 | 12.8K | 156 | 584 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 1.3 (2) | 2.7 (4) 3.0 | 5.0 (10) 7.7 | never | never |
| 50 | 50 | 14 | 3 | 3867 | 26.9K | 167 | 1425 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 1.7 (1) | 1.7 (1) 1.7 | 3.0 (3) 3.3 | never | never |
| 50 | 50 | 14 | 6 | 5971 | 38.7K | 198 | 1425 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 1.7 (1) | 1.3 (1) 1.0 | 2.0 (2) 2.0 | never | never |
| 100 | 100 | 19 | 0 | 3327 | 25.5K | 301 | 1080 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 1.3 (2) | 3.0 (3) 2.7 | 5.3 (5) 8.0 | never | never |
| 100 | 100 | 19 | 3 | 7393 | 53.8K | 323 | 2761 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 1.3 (1) | 1.7 (1) 2.0 | 2.7 (2) 3.7 | never | never |
| 100 | 100 | 19 | 6 | 11.4K | 77.8K | 386 | 2761 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 1.3 (1) | 1.3 (1) 1.3 | 2.0 (2) 2.3 | never | never |
| 250 | 250 | 26 | 0 | 8318 | 64.5K | 725 | 2542 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.0 (1) | 2.3 (2) 2.7 | 4.7 (4) 8.0 | never | never |
| 250 | 250 | 26 | 3 | 18.3K | 136.8K | 780 | 6576 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.0 (1) | 2.0 (2) 2.0 | 2.3 (2) 3.7 | never | never |
| 250 | 250 | 26 | 6 | 27.9K | 198.5K | 931 | 6576 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.0 (1) | 1.7 (1) 1.7 | 2.0 (2) 2.7 | never | never |
| 500 | 500 | 32 | 0 | 17.1K | 133.5K | 1438 | 5000 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.0 (1) | 2.3 (2) 2.7 | 5.0 (5) 7.7 | never | never |
| 500 | 500 | 32 | 3 | 36.9K | 282.9K | 1548 | 13062 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.0 (1) | 2.0 (2) 2.0 | 2.7 (2) 4.3 | never | never |
| 500 | 500 | 32 | 6 | 56.1K | 411.5K | 1852 | 13062 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.0 (1) | 1.7 (1) 1.7 | 2.0 (2) 2.7 | never | never |
| 1000 | 1000 | 38 | 0 | 35.3K | 276.8K | 2860 | 9902 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 1.0 (1) | 2.3 (2) 2.7 | 4.3 (4) 7.3 | never | never |
| 1000 | 1000 | 38 | 3 | 75.2K | 586.3K | 3079 | 25929 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 1.0 (1) | 2.0 (2) 2.0 | 2.3 (2) 4.0 | never | never |
| 1000 | 1000 | 38 | 6 | 113.7K | 853.7K | 3682 | 25929 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 1.0 (1) | 1.7 (1) 1.7 | 2.3 (2) 3.0 | never | never |
| 2000 | 2000 | 45 | 0 | 73.8K | 578.3K | 5704 | 19700 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 1.0 (1) | 1.7 (1) 2.0 | 4.0 (4) 7.0 | never | never |
| 2000 | 2000 | 45 | 3 | 154.3K | 1223.8K | 6141 | 51688 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 1.0 (1) | 1.3 (1) 1.7 | 2.3 (2) 4.0 | never | never |
| 2000 | 2000 | 45 | 6 | 232.0K | 1784.6K | 7346 | 51688 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 1.0 (1) | 1.0 (1) 1.3 | 2.3 (2) 3.0 | never | never |
| 3000 | 3000 | 50 | 0 | 114.2K | 895.0K | 8547 | 29502 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 1.0 (1) | 2.0 (2) 2.0 | 4.0 (4) 7.0 | never | never |
| 3000 | 3000 | 50 | 3 | 236.0K | 1892.8K | 9204 | 77452 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 1.0 (1) | 1.7 (1) 1.7 | 2.3 (2) 4.0 | never | never |
| 3000 | 3000 | 50 | 6 | 353.3K | 2762.3K | 11.0K | 77452 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 1.0 (1) | 1.3 (1) 1.3 | 2.3 (2) 3.0 | never | never |
### 50 ascensions
| stage | level | upg | relics | party raw/round | party HP | DEF | fill | enemy HP/ATK/DEF | boss HP/ATK/DEF | super HP | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wiped by wave | wiped by boss |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 3 | 0 | 492 | 2469 | 35 | 168 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (3) | 1.0 (4) 1.0 | 1.0 (4) 1.3 | never | never |
| 1 | 1 | 3 | 3 | 928 | 4693 | 36 | 283 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (3) | 1.0 (3) 1.0 | 1.0 (3) 1.0 | never | never |
| 1 | 1 | 3 | 6 | 1396 | 6436 | 39 | 283 | 11 / 4 / 0 | 48 / 7 / 1 | 150 | 1.0 (2) | 1.0 (2) 1.0 | 1.0 (2) 1.0 | never | never |
| 50 | 50 | 21 | 0 | 3182 | 23.1K | 272 | 984 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 1.0 (1) | 1.3 (2) 1.3 | 2.7 (5) 4.7 | never | never |
| 50 | 50 | 21 | 3 | 6895 | 48.5K | 291 | 2419 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 1.7 (1) | 1.7 (1) 1.3 | 2.0 (2) 2.0 | never | never |
| 50 | 50 | 21 | 6 | 10.6K | 70.1K | 343 | 2419 | 299 / 74 / 28 | 1260 / 94 / 32 | 3937 | 1.7 (1) | 1.3 (1) 1.0 | 1.3 (1) 1.0 | never | never |
| 100 | 100 | 25 | 0 | 6008 | 45.6K | 520 | 1838 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 1.0 (1) | 1.7 (1) 1.7 | 3.0 (3) 5.0 | never | never |
| 100 | 100 | 25 | 3 | 13.1K | 96.3K | 559 | 4707 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 1.0 (1) | 1.7 (1) 1.7 | 1.7 (1) 2.3 | never | never |
| 100 | 100 | 25 | 6 | 19.9K | 139.6K | 666 | 4707 | 579 / 144 / 58 | 2460 / 184 / 65 | 7687 | 1.0 (1) | 1.3 (1) 1.3 | 1.3 (1) 2.0 | never | never |
| 250 | 250 | 31 | 0 | 14.8K | 114.7K | 1247 | 4344 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.0 (1) | 1.7 (1) 1.7 | 3.0 (3) 5.0 | never | never |
| 250 | 250 | 31 | 3 | 32.0K | 242.9K | 1341 | 11251 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.0 (1) | 1.7 (1) 1.7 | 1.7 (1) 2.3 | never | never |
| 250 | 250 | 31 | 6 | 48.7K | 352.8K | 1600 | 11251 | 1419 / 354 / 148 | 6060 / 454 / 162 | 18.9K | 1.0 (1) | 1.3 (1) 1.3 | 1.3 (1) 2.0 | never | never |
| 500 | 500 | 37 | 0 | 30.4K | 237.0K | 2470 | 8558 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.0 (1) | 1.7 (1) 1.7 | 2.7 (2) 4.3 | never | never |
| 500 | 500 | 37 | 3 | 64.7K | 501.8K | 2659 | 22371 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.0 (1) | 1.7 (1) 1.7 | 1.7 (1) 2.3 | never | never |
| 500 | 500 | 37 | 6 | 97.9K | 730.5K | 3178 | 22371 | 2819 / 704 / 298 | 12.1K / 904 / 325 | 37.7K | 1.0 (1) | 1.3 (1) 1.3 | 1.3 (1) 2.0 | never | never |
| 1000 | 1000 | 43 | 0 | 62.7K | 490.7K | 4907 | 16958 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 1.0 (1) | 1.3 (1) 1.3 | 2.3 (2) 4.3 | never | never |
| 1000 | 1000 | 43 | 3 | 131.8K | 1038.5K | 5283 | 44428 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 1.0 (1) | 1.3 (1) 1.3 | 1.7 (1) 2.3 | never | never |
| 1000 | 1000 | 43 | 6 | 198.3K | 1513.6K | 6317 | 44428 | 5619 / 1404 / 598 | 24.1K / 1804 / 650 | 75.2K | 1.0 (1) | 1.3 (1) 1.3 | 1.3 (1) 2.0 | never | never |
| 2000 | 2000 | 50 | 0 | 130.7K | 1023.8K | 9782 | 33758 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 1.0 (1) | 1.3 (1) 1.3 | 2.3 (2) 4.3 | never | never |
| 2000 | 2000 | 50 | 3 | 270.2K | 2165.0K | 10.5K | 88588 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 1.0 (1) | 1.3 (1) 1.3 | 1.7 (1) 2.3 | never | never |
| 2000 | 2000 | 50 | 6 | 404.3K | 3159.4K | 12.6K | 88588 | 11.2K / 2804 / 1198 | 48.1K / 3604 / 1300 | 150.2K | 1.0 (1) | 1.3 (1) 1.3 | 1.3 (1) 2.0 | never | never |
| 3000 | 3000 | 54 | 0 | 200.9K | 1573.1K | 14.7K | 50558 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 1.0 (1) | 1.3 (1) 1.3 | 2.3 (2) 4.0 | never | never |
| 3000 | 3000 | 54 | 3 | 411.3K | 3325.2K | 15.8K | 132748 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 1.0 (1) | 1.3 (1) 1.3 | 1.7 (1) 2.3 | never | never |
| 3000 | 3000 | 54 | 6 | 613.6K | 4855.5K | 18.9K | 132748 | 16.8K / 4204 / 1798 | 72.1K / 5404 / 1950 | 225.2K | 1.0 (1) | 1.3 (1) 1.3 | 1.3 (1) 2.0 | never | never |

## E1: after the enemy power curve (change 67)

    godot --headless --path . -s res://tools/power_curve.gd -- --walls --asc=0,5,10,25,50 --levels=300,1000,3000 --relics=0,6 --runs=3

**What changed.** Past stage 250 enemy HP grows 5% and attack 7% for every 50 stages, compounding (defense stays linear). Rift Pressure adds 4% to enemy HP and attack per ascension up to 25, then 2%. One hit takes at most 20% of a boss's max HP, 8% of a super boss's, 5% of a mythic's. When the fastest fighter fills its turn gauge faster than 500 a tick, every fill in the battle is scaled so a round takes two ticks.

**Reading the table.** `wall stage` is the deepest stage whose wave a party of that level clears three times running (`Rebalance.fit`, the rule a save from before the curve is settled by; waves are one to five enemies, so the figure is noisy by a band or two). The fights are measured there, and the wave again 300 stages past it. `[1/3 lost]` means one of the three seeds was lost and the averages are of the wins.

**What it shows.**

- Strong level-3000 parties (10 to 50 ascensions, with or without relics) stand at stage 2255 to 3440 instead of running through stage 3000 untouched.
- Where a party stands, a normal wave takes 4 to 7 rounds (8 to 13 ticks), and a boss it can beat takes 8 to 13 rounds and 17 to 24 hits (15 to 26 ticks). No boss fell in fewer than 8 rounds. A super boss at the wall is usually lost: it is the gate.
- 300 stages past the wall the wave is lost in most or all seeds.
- A fresh run is hardly touched: ten idle hours at 1x without ascending reach level 250 at 8h 08m (7h 53m before) and stage 433 (600 before); the reference totals for the first hours (`REF_OFFLINE`, `REF_RAW` in `tests/test_speed.gd`) did not move.

**Mythic bosses** (level 300, 10 ascensions, wins out of 200; Pyrathrax's `fight_turns` went from 15 to 14 to stay in its band): Varkhul 80 (40%) / 192 (96%) / 162 (81%) and Pyrathrax 90 (45%) / 96 (48%) / 90 (45%) with 0 / 3 / 6 relics. A mythic fight now lasts 50 to 68 ticks (25 to 34 before).
gear item level = level; 3 seeds per cell
| asc | level | relics | wall stage | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wave 300 past |
|---|---|---|---|---|---|---|---|
| 0 | 300 | 0 | 363 | 23.7 (48) | 29.7 (59) 41.7 | 99.5 (199) [1/3 lost] 140.0 | lost |
| 0 | 300 | 6 | 1254 | 4.0 (8) [2/3 lost] | lost  | lost  | 5.0 (10) [2/3 lost] |
| 0 | 1000 | 0 | 811 | 11.0 (22) | 18.3 (36) 28.3 | 50.0 (100) [2/3 lost] 90.0 | 5.0 (10) [2/3 lost] |
| 0 | 1000 | 6 | 1770 | 6.0 (11) [1/3 lost] | 11.0 (21) 20.0 | lost  | lost |
| 0 | 3000 | 0 | 1565 | 2.0 (4) [2/3 lost] | 17.0 (33) [2/3 lost] 30.0 | lost  | 4.0 (8) [2/3 lost] |
| 0 | 3000 | 6 | 2656 | 5.5 (10) [1/3 lost] | 10.7 (20) 20.0 | lost  | 4.0 (7) [2/3 lost] |
| 5 | 300 | 0 | 668 | 6.5 (13) [1/3 lost] | 15.0 (30) [2/3 lost] 42.0 | lost  | 10.0 (19) [2/3 lost] |
| 5 | 300 | 6 | 1562 | 4.0 (7) [2/3 lost] | lost  | lost  | 4.0 (8) [2/3 lost] |
| 5 | 1000 | 0 | 1562 | 3.0 (5) [2/3 lost] | lost  | lost  | 5.0 (10) [2/3 lost] |
| 5 | 1000 | 6 | 2110 | 5.5 (10) [1/3 lost] | 8.0 (16) [2/3 lost] 18.0 | lost  | lost |
| 5 | 3000 | 0 | 2011 | 5.0 (9) [1/3 lost] | 12.0 (24) [2/3 lost] 31.0 | lost  | 2.0 (4) [2/3 lost] |
| 5 | 3000 | 6 | 2890 | 5.0 (9) [1/3 lost] | 9.7 (18) 20.0 | lost  | lost |
| 10 | 300 | 0 | 765 | 6.0 (12) [1/3 lost] | 23.0 (46) [2/3 lost] 47.0 | lost  | 7.0 (14) [2/3 lost] |
| 10 | 300 | 6 | 1562 | 6.0 (11) [1/3 lost] | lost  | lost  | 4.0 (7) [2/3 lost] |
| 10 | 1000 | 0 | 1565 | 2.0 (4) [2/3 lost] | lost  | lost  | 4.0 (8) [2/3 lost] |
| 10 | 1000 | 6 | 2177 | 5.0 (9) [1/3 lost] | 8.0 (16) [2/3 lost] 20.0 | lost  | 4.0 (7) [2/3 lost] |
| 10 | 3000 | 0 | 2255 | 2.0 (4) [2/3 lost] | lost  | lost  | 3.0 (5) [2/3 lost] |
| 10 | 3000 | 6 | 2901 | 5.7 (10) | 8.0 (15) [1/3 lost] 17.5 | lost  | 3.0 (5) [2/3 lost] |
| 25 | 300 | 0 | 933 | 6.0 (11) [1/3 lost] | 14.0 (28) [2/3 lost] 39.0 | lost  | 5.0 (9) [2/3 lost] |
| 25 | 300 | 6 | 1587 | 7.0 (13) | 10.0 (20) [2/3 lost] 22.0 | lost  | 4.0 (7) [2/3 lost] |
| 25 | 1000 | 0 | 1621 | 5.0 (10) [1/3 lost] | lost  | lost  | 3.0 (5) [2/3 lost] |
| 25 | 1000 | 6 | 2656 | 4.0 (7) [2/3 lost] | lost  | lost  | 9.0 (18) [2/3 lost] |
| 25 | 3000 | 0 | 2308 | 4.5 (8) [1/3 lost] | 10.5 (20) [1/3 lost] 24.0 | lost  | 2.0 (4) [2/3 lost] |
| 25 | 3000 | 6 | 3010 | 5.0 (9) | 8.7 (16) 17.3 | lost  | 12.0 (23) [2/3 lost] |
| 50 | 300 | 0 | 1135 | 7.0 (13) | 13.0 (26) [2/3 lost] 37.0 | lost  | 4.0 (8) [2/3 lost] |
| 50 | 300 | 6 | 1715 | 6.0 (11) | 10.7 (20) 21.3 | lost  | 4.0 (7) [2/3 lost] |
| 50 | 1000 | 0 | 1716 | 6.0 (11) | 9.3 (18) 22.7 | lost  | 2.0 (4) [2/3 lost] |
| 50 | 1000 | 6 | 2656 | 5.5 (10) [1/3 lost] | 10.0 (19) [1/3 lost] 20.0 | lost  | 4.0 (7) [2/3 lost] |
| 50 | 3000 | 0 | 2587 | 4.5 (9) [1/3 lost] | 11.0 (21) [1/3 lost] 24.0 | lost  | 3.0 (5) [2/3 lost] |
| 50 | 3000 | 6 | 3440 | 5.0 (9) [1/3 lost] | lost  | lost  | lost |

## After E7: transcendence and the Constellation

`--walls --levels=1000,3000 --relics=3 --runs=3`, with `--transcends=N --stars=all` (every star but the Fifth Seat: four fight, as in every other row). Each transcendence counts as 10 ascensions of Rift Pressure (the first 5 of them).

| case | asc | level | relics | wall stage | wave rounds (ticks) | boss rounds (ticks) hits | super rounds (ticks) hits | wave 300 past |
|---|---|---|---|---|---|---|---|---|
| never transcended | 25 | 1000 | 3 | 2115 | 6.7 (13) | lost  | lost  | 7.0 (14) [2/3 lost] |
| never transcended | 25 | 3000 | 3 | 2930 | 4.0 (8) [2/3 lost] | lost  | lost  | lost |
| 1 transcend, all stars | 0 | 1000 | 3 | 1708 | 6.0 (12) [1/3 lost] | 14.0 (28) [2/3 lost] 25.0 | lost  | 4.0 (8) [2/3 lost] |
| 1 transcend, all stars | 0 | 3000 | 3 | 2656 | 4.0 (8) [2/3 lost] | lost  | lost  | 8.0 (16) [2/3 lost] |
| 1 transcend, all stars | 25 | 1000 | 3 | 2656 | 7.0 (14) [2/3 lost] | lost  | lost  | lost |
| 1 transcend, all stars | 25 | 3000 | 3 | 3056 | 5.0 (10) [1/3 lost] | lost  | lost  | 7.0 (14) [2/3 lost] |
| 3 transcends, all stars | 25 | 1000 | 3 | 2182 | 5.5 (11) [1/3 lost] | 12.0 (24) [1/3 lost] 25.0 | lost  | 7.0 (14) [2/3 lost] |
| 3 transcends, all stars | 25 | 3000 | 3 | 2986 | 5.0 (11) [1/3 lost] | 12.0 (24) [2/3 lost] 27.0 | lost  | 7.0 (14) [2/3 lost] |

Reading: a save fresh from its first transcendence (0 ascensions, level 1000) stands about 400 stages short of where it stood (1708 against 2115), and is back past it once it has ascended again (2656 at 25). After three transcendences with the whole Constellation the wall is within 3% of a save that never transcended (2182 and 2986 against 2115 and 2930): the stars and the pressure cancel, waves still take 4 to 7 rounds and a boss at the wall 12 or more. Nothing one-shots.

## After E8 (relic awakening)

`mythic_sim.gd -- --level=300 --runs=100 --relics=N --awaken=T` (wins of 100, Varkhul / Pyrathrax). Vengeance counts the first 6 relics, and every awakening tier among them adds 8% HP and 1% damage to a mythic.

| relics | tier 0 | tier 1 | tier 2 | tier 3 | tier 4 | tier 5 |
|---|---|---|---|---|---|---|
| 6 | 83 / 43 | 84 / 51 | 87 / 62 | 96 / 81 | 98 / 87 | 96 / 99 |
| 1 | 40 / 33 | | | | | 38 / 28 |

`power_curve.gd -- --walls --asc=25 --levels=1000,3000 --relics=6 --runs=3 --awaken=T`: the wall is stage 2656 / 3010 at tier 0 and 2656 / 3440 at tier 5 (level 1000 / 3000). A full set at tier 5 costs 2,400 Void Cores and 42 Mythic Echoes.

With the four later mythics (roster order Varkhul / Pyrathrax / Thalassor / Horolyth / Myxara / Syzygy; vengeance counts 7 relics and every awakening tier owned):

| relics | tier 0 | tier 3 | tier 5 |
|---|---|---|---|
| 0 | 35 / 48 / 42 / 58 / 38 / 47 | | |
| 10 | 81 / 52 / 66 / 22 / 57 / 69 | 76 / 56 / 65 / 23 / 55 / 69 | 91 / 100 / 98 / 65 / 100 / 94 |

At level 1000 with no relics: 33 / 47 / 40 / 57 / 32 / 47.

## After E9 (unit mastery)

`power_curve.gd -- --walls --asc=25 --levels=300,1000,3000 --relics=0 --runs=3 --mastery=N` (wall stage at level 300 / 1000 / 3000; the search is coarse):

| mastery | wall |
|---|---|
| 0 | 933 / 1621 / 2308 |
| 5 | 936 / 1708 / 2587 |
| 9 | 936 / 1715 / 2587 |
| 10 | 1135 / 1708 / 2587 |

`mythic_sim.gd -- --level=300 --runs=100 --relics=R --mastery=N` (wins of 100, Varkhul / Pyrathrax / Thalassor / Horolyth / Myxara / Syzygy). A mythic counts what each second skill deals and gains 16% HP per squad member who fights with one; before that rule mastery 5 won 99 to 100 of 100.

| relics | mastery 0 | mastery 5 | mastery 10 |
|---|---|---|---|
| 0 | 35 / 48 / 42 / 58 / 38 / 47 | 53 / 48 / 64 / 66 / 95 / 72 | 58 / 74 / 85 / 71 / 97 / 74 |
| 0, Kael / Juno / Lyra / Mara | | 59 / 45 / 45 / 71 / 98 / 47 | 57 / 64 / 63 / 75 / 97 / 57 |
| 0, Iso / Pell / Quill / Wick | 41 / 46 / 47 / 54 / 40 / 58 | 45 / 33 / 63 / 50 / 85 / 57 | 62 / 45 / 72 / 63 / 84 / 65 |
| 10 | 81 / 52 / 66 / 22 / 57 / 69 | 83 / 61 / 75 / 23 / 86 / 64 | 80 / 61 / 69 / 15 / 71 / 52 |
| 10 at tier 5 | 91 / 100 / 98 / 65 / 100 / 94 | | 90 / 100 / 100 / 64 / 100 / 92 |

At level 1000, mastery 10, no relics: 60 / 70 / 86 / 72 / 97 / 75.

## Final table (E14, the whole system)

`power_curve.gd -- --stages=500,1000,3000,10000 --asc=25 --runs=3`, the party at level = stage. Rounds to win (ticks in brackets).

| stage | build | party raw / HP | wave | boss | super boss |
|---|---|---|---|---|---|
| 500 | no relics | 17.1K / 133.5K | 2.7 (5) | 3.3 (6) | 11.3 (22) |
| 500 | 6 relics | 56.1K / 411.5K | 2.0 (3) | 3.7 (6) | 7.3 (14) |
| 500 | 6 relics at tier 5, mastery 10, every star, 5 transcendences | 76.6K / 870.9K | 1.3 (1) | 2.3 (4) | 5.7 (11) |
| 1000 | no relics | 35.3K / 276.8K | 2.7 (5) | 4.0 (8) | 15.0 (29) |
| 1000 | 6 relics | 113.7K / 853.7K | 2.7 (5) | 3.7 (7) | 7.7 (14) |
| 1000 | whole system | 154.4K / 1788.7K | 2.0 (3) | 3.7 (6) | 7.3 (13) |
| 3000 | no relics | 114.2K / 895.0K | 4.0 (8), 2 of 3 lost | lost | lost |
| 3000 | 6 relics | 353.3K / 2762.3K | 5.0 (9) | 8.3 (15) | lost |
| 3000 | whole system | 474.6K / 5683.5K | 4.0 (7) | 6.7 (12) | 19.0 (37), 2 of 3 lost |
| 10000 | any | up to 1629K / 20.1M | lost | lost | lost |

The whole-system rows fight harder enemies than the others: five transcendences add 50 ascensions of Rift Pressure (wave HP 10.8K against 7.2K at stage 500). Read with that, the system does what E1 set out: through stage 1000 a fully built squad wins in a few rounds and a super boss is a real fight (6 to 7 rounds); at stage 3000 the wave is 4 rounds, the boss 7, and the super boss is the wall (lost 2 of 3); nothing built in this pass clears stage 10 000 at level 10 000, where a wave has 2.3 billion HP. No number was changed for this table.

## Pacing (E14)

`balance_report.gd -- --hours=10 --seed=N --ascend=50` (idle at 1x, ascending the moment a unit reaches level 50): 55, 24 and 78 ascensions in ten hours on seeds 1, 2 and 3, each run ending near stage 100. So 25 ascensions alone could be had in 3 to 10 hours of idling, and the first transcendence was not the multi-day goal the brief asks for. `transcend_min_stage` (500) now also asks that the deepest stage since the last transcendence has reached 500: the tool's own never-ascending run needs about eight hours to reach level 250, and stage 500 lies well past that. The tool does not print when each ascension landed, so ascension 1, 5, 10 and 25 are not timed separately here.
