"""The lore log (E12): forty short entries and what unlocks each. This file is where they are
written; never edit the generated files by hand.

  python tools/gen_lore.py           write data/lore/NN_<id>.tres and list them in data/catalog.tres
  python tools/gen_lore.py --check   exit 1 if any of those files would change
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# LoreDef.Trigger
STAGE, SUPER_BOSSES, MYTHIC, MYTHICS, RIFT_TIER, TRANSCENDS, AWAKENED = range(7)

# (id, title, trigger, amount, key, text)
ENTRIES = [
    ("first_watch", "The First Watch", STAGE, 10, "",
     "Nobody chose the squad. They were the ones still standing when the harbor lights went out, and they have not sat down since."),
    ("the_tear", "The Tear", STAGE, 25, "",
     "The rift is not a door. A door has two sides that agree. It is a wound in the agreement, and things fall out of it the way blood does."),
    ("brass_and_spell", "Brass and Spell", STAGE, 50, "",
     "The old world ran on steam and the new one on sigils. The rift does not care which, so the squad carries both, and the argument about it is the only peace they get."),
    ("what_the_drones_guard", "What the Drones Guard", STAGE, 100, "",
     "Every machine out here was built to keep something safe. The makers are gone and the orders are not. The squad is not fighting monsters so much as loyalty with nothing left to be loyal to."),
    ("pressure", "Pressure", STAGE, 150, "",
     "The deeper they go, the harder the air pushes back. Orin calls it Rift Pressure and measures it. Mara calls it being unwelcome and does not."),
    ("the_ascent", "The Ascent", STAGE, 200, "",
     "To ascend is to walk back to the first street and begin again, lighter and stranger. The rift forgets them each time. They do not forget it."),
    ("the_long_road", "The Long Road", STAGE, 300, "",
     "There is no map past the third hundred. Tamsin draws one anyway, on the inside of her coat, and corrects it every night."),
    ("echoes_in_the_glass", "Echoes in the Glass", STAGE, 400, "",
     "In the Riftglass Sea the squad saw themselves walking the other way, older, carrying things they do not own yet. Nobody waved. It seemed rude."),
    ("the_makers", "The Makers", STAGE, 500, "",
     "The makers did not flee the rift. They opened it, on purpose, to ask it one question. Whatever answered is still on its way."),
    ("the_question", "The Question", STAGE, 750, "",
     "Ozric has worked out what the makers asked. He will not say. He has started keeping his proofs in a locked box, and the box hums."),
    ("a_thousand_stages", "A Thousand Stages", STAGE, 1000, "",
     "A thousand fights, and the harbor is still there behind them, lit. That is the whole point. The squad does not win the war. It keeps the lights on."),
    ("the_far_shore", "The Far Shore", STAGE, 1500, "",
     "Past here the enemies stop being left behind and start being sent. Something on the other side has noticed how far the squad has come, and has begun to answer."),
    ("the_answer_walks", "The Answer Walks", STAGE, 2000, "",
     "The answer the makers asked for has a shape now, and a pace. It is not hurrying. It has never needed to."),
    ("the_last_street", "The Last Street", STAGE, 3000, "",
     "Three thousand stages down there is a street exactly like the first one, lamps and all. The squad stood in it a long time. Then they kept going, because someone has to."),
    ("the_wardens", "The Wardens", SUPER_BOSSES, 1, "",
     "Every hundred stages something far too large stands in the road. The wardens are not angry. They are doing the one job they were left, and doing it well."),
    ("locks_on_a_door", "Locks on a Door", SUPER_BOSSES, 2, "",
     "Two wardens down, and the pattern shows: they are locks, set in a row. The squad has been breaking into something, one lock at a time."),
    ("what_is_locked", "What Is Locked", SUPER_BOSSES, 3, "",
     "A lock keeps things out, or keeps things in. Kael asked which. Nobody answered, and they broke the third one anyway."),
    ("the_wardens_remember", "The Wardens Remember", SUPER_BOSSES, 5, "",
     "The fifth warden spoke before it fell. One word, in the makers' tongue. Quill thinks it was 'finally.'"),
    ("seven_seals", "Seven Seals", SUPER_BOSSES, 7, "",
     "Seven of nine. The air on the far side of each broken lock is a little warmer, like a house where someone has just come home."),
    ("the_ninth_lock", "The Ninth Lock", SUPER_BOSSES, 9, "",
     "All nine wardens have fallen. The road beyond is open and nothing is standing in it. That is not the comfort it should be."),
    ("the_uninvited", "The Uninvited", MYTHICS, 1, "",
     "The mythics do not hold a stage. They break into other fights, sized to whoever they find, as if the rift keeps a few things only to test what comes through."),
    ("varkhul", "Varkhul's Crown", MYTHIC, 1, "varkhul",
     "Varkhul wore a crown of things it had ended. When it fell the crown stayed whole and warm, and the squad understood it had been keeping them, not wearing them."),
    ("pyrathrax", "Pyrathrax Burning", MYTHIC, 1, "pyrathrax",
     "Pyrathrax burned without fuel. Imogen bottled a little of the flame. It has not gone out, and the bottle is never warm."),
    ("thalassor", "The Drowned Armada", MYTHIC, 1, "thalassor",
     "A fleet went into the rift to close it and came back as one hull with a hundred engines. Its distress call still goes out. The squad answered it the only way left."),
    ("horolyth", "The Clockwork Seraph", MYTHIC, 1, "horolyth",
     "Horolyth kept the hours of a dead world and decided the hours were wrong. It was trying to wind time back to before the question. It nearly had the spring tight enough."),
    ("myxara", "The Lantern Rot", MYTHIC, 1, "myxara",
     "Myxara's lanterns lit a station nobody lives in. She grew through its walls to keep the dark out, and forgot there was no one inside to keep safe."),
    ("syzygy", "The Eclipse Warden", MYTHIC, 1, "syzygy",
     "Syzygy stood between a sun and its moon and let nothing through, not even light. It was the first lock, older than the nine, and it had been failing for a long time."),
    ("what_the_mythics_guard", "What the Mythics Guard", MYTHICS, 6, "",
     "Six mythics, six relics, and one thing in common: each was guarding the squad's world from the rift's side. They were not the invasion. They were the last of the garrison."),
    ("incursion", "Incursion", RIFT_TIER, 1, "",
     "A rift incursion is the tear coughing. For a few minutes the other side is close enough to walk into, and the squad does, because Void Cores do not mine themselves."),
    ("void_cores", "Void Cores", RIFT_TIER, 3, "",
     "A Void Core is a piece of the other side that has not noticed it left. Handle it kindly. Pell hammers them anyway."),
    ("the_shape_of_the_other_side", "The Shape of the Other Side", RIFT_TIER, 5, "",
     "Five tiers in, the far side has streets, lamps, a harbor. It is not a copy of home. Home is a copy of it."),
    ("who_walks_there", "Who Walks There", RIFT_TIER, 8, "",
     "There are footprints at tier eight, squad-sized, a few hours old. Sable matched her boot to one. Then she put her boot away and did not mention it again."),
    ("the_tenth_tier", "The Tenth Tier", RIFT_TIER, 10, "",
     "At the tenth tier the rift stops throwing things at the squad and starts showing them. It has been trying to say something the whole time, and fighting was the only word they shared."),
    ("transcendence", "Transcendence", TRANSCENDS, 1, "",
     "To transcend is to let the whole climb go and keep only what the stars took note of. It feels like dying politely. Lyra says the stars are worth it."),
    ("the_constellation", "The Constellation", TRANSCENDS, 2, "",
     "The Constellation is not in the sky. It is a diagram of the squad, drawn by something that has watched them fall and climb often enough to learn their names."),
    ("the_watcher", "The Watcher", TRANSCENDS, 5, "",
     "Five times through, and the watcher behind the stars is plain at last. It is the answer the makers asked for, and it has been taking the squad's measure to decide what to say."),
    ("mastery", "Mastery", AWAKENED, 1, "",
     "Awakening is not power arriving. It is a soldier finally fitting their own hands. The gold light is only what that looks like from outside."),
    ("four_awake", "Four Awake", AWAKENED, 4, "",
     "A whole squad awake at once is a quiet thing. They stopped needing to call targets. Barnaby misses the shouting."),
    ("the_company", "The Company", AWAKENED, 10, "",
     "Ten awakened, and the reserve is no longer the reserve. They rotate through the line like a tide, and the rift has stopped being able to tell them apart."),
    ("all_twenty", "All Twenty", AWAKENED, 20, "",
     "Twenty lights on the road at once. Whatever the answer turns out to be, it will be given to people who can bear to hear it. That was the makers' real question: is anyone left who can?"),
]


def lore_tres(ident, title, trigger, amount, key, text):
    return "\n".join([
        '[gd_resource type="Resource" script_class="LoreDef" format=3]', "",
        '[ext_resource type="Script" path="res://src/core/defs/lore_def.gd" id="1_lore"]', "",
        "[resource]", 'script = ExtResource("1_lore")', 'id = &"%s"' % ident, 'title = "%s"' % title, "trigger = %d" % trigger,
        "amount = %d" % amount, 'key = &"%s"' % key, 'text = "%s"' % text.replace('"', '\\"'), ""])


def catalog_tres(text, names):
    lines = [l for l in text.split("\n") if 'id="lr_' not in l]
    last = max(i for i, l in enumerate(lines) if l.startswith("[ext_resource"))
    lines[last + 1:last + 1] = ['[ext_resource type="Script" path="res://src/core/defs/lore_def.gd" id="lr_script"]'] + [
        '[ext_resource type="Resource" path="res://data/lore/%s.tres" id="lr_%s"]' % (n, n) for n in names]
    line = 'lore = Array[ExtResource("lr_script")]([%s])' % ", ".join('ExtResource("lr_%s")' % n for n in names)
    for i, old in enumerate(lines):
        if old.startswith("lore = "):
            lines[i] = line
            return "\n".join(lines)
    while lines and lines[-1] == "":
        lines.pop()
    return "\n".join(lines + [line, ""])


def build():
    files = {}
    names = []
    assert len(ENTRIES) == 40 and len({e[0] for e in ENTRIES}) == 40
    for i, entry in enumerate(ENTRIES):
        name = "%02d_%s" % (i + 1, entry[0])
        files["data/lore/%s.tres" % name] = lore_tres(*entry)
        names.append(name)
    files["data/catalog.tres"] = catalog_tres(open(os.path.join(ROOT, "data/catalog.tres"), encoding="utf-8").read(), names)
    return files


def main():
    check = "--check" in sys.argv
    stale = []
    files = build()
    for path, text in files.items():
        full = os.path.join(ROOT, path)
        old = open(full, encoding="utf-8").read() if os.path.exists(full) else None
        if old == text:
            continue
        stale.append(path)
        if not check:
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
    if check and stale:
        print("stale (run tools/gen_lore.py):", ", ".join(stale))
        sys.exit(1)
    print("%d files, %d %s" % (len(files), len(stale), "stale" if check else "written"))


if __name__ == "__main__":
    main()
