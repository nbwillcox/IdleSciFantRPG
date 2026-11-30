class_name DevRun
extends RefCounted
## What a launch's user arguments (after `--` on the command line; README, "Run") mean for the
## player's save and settings file. Pure: it reads only the argument list it is given.
##
## A launch with any user argument that starts with `--` is a dev run, and a dev run never
## reads or writes the player's save, the copies beside it, or the settings file:
##  - Without --save=, saving is off for the whole launch (SaveService): nothing is loaded,
##    copied, backed up, or written, and the run is a fresh one.
##  - --save=user://probe_<name>/save.json keeps saving on, in that file. Only a .json path
##    under user://probe_ is taken; anything else is refused, and the game quits before any
##    save is read. Run-setup arguments (Game.DEV_ARGS) then shape only a new run: the first
##    one on that path, or one started over with --new.
##  - --save-from=res://<file>.json (only with --save=) is copied to that path first when no
##    save is there yet, so a fixture goes through the real load, migration, and backup.
##  - Settings are read from the settings file as usual; nothing is written back (Settings).
##
## Every `--` argument counts, known or not. The rule used to be a list of names, and the
## arguments added after it (--open=, --offline=, --layout=, ...) loaded and re-saved the
## player's save. A bare word (the test runner's file names) is not a dev argument.

const ARG_PREFIX: String = "--"
const SAVE_ARG: String = "--save="
const SAVE_FROM_ARG: String = "--save-from="
## What both save arguments start with: anything else that starts so is a mistyped one.
const SAVE_WORD: String = "--save"
## A dev run's save goes under a folder (or file) of this name in the user folder.
const PROBE_ROOT: String = "user://probe_"
## What a dev run's save may start from: a file of the project.
const SOURCE_ROOT: String = "res://"
const SAVE_SUFFIX: String = ".json"
const PARENT_DIR: String = ".."
const BACKSLASH: String = "\\"
const REFUSED_SAVE: String = "--save=%s is refused: a dev run's save must be a .json file under user://probe_ (for example --save=user://probe_e1/save.json)."
const REFUSED_FROM: String = "--save-from=%s is refused: it must be a .json file under res:// (for example --save-from=res://tests/fixtures/save_v1_rich.json)."
const REFUSED_FROM_ALONE: String = "--save-from= is refused without --save=user://probe_<name>/save.json to copy to."
const REFUSED_WORD: String = "%s is refused: write --save=user://probe_<name>/save.json or --save-from=res://<file>.json."

## True when the launch carries any dev argument.
var dev: bool = false
## The save file the dev run named for itself ("" when it named none).
var save_path: String = ""
## The file that save starts from when it does not exist yet ("" for none).
var save_from: String = ""
## Why the launch must not go on ("" when it may).
var refusal: String = ""


## Reads a launch's user arguments (OS.get_cmdline_user_args()).
static func from_args(args: PackedStringArray) -> DevRun:
	var run := DevRun.new()
	run.dev = is_dev(args)
	for arg: String in args:
		if arg.begins_with(SAVE_ARG):
			var path := arg.trim_prefix(SAVE_ARG)
			if not is_probe_path(path):
				run.refusal = REFUSED_SAVE % path
			elif run.save_path.is_empty():
				run.save_path = path
		elif arg.begins_with(SAVE_FROM_ARG):
			var from := arg.trim_prefix(SAVE_FROM_ARG)
			if not is_source_path(from):
				run.refusal = REFUSED_FROM % from
			elif run.save_from.is_empty():
				run.save_from = from
		elif arg.begins_with(SAVE_WORD):
			run.refusal = REFUSED_WORD % arg
	if run.refusal.is_empty() and run.save_path.is_empty() and not run.save_from.is_empty():
		run.refusal = REFUSED_FROM_ALONE
	if not run.refusal.is_empty():
		run.save_path = ""
		run.save_from = ""
	return run


## True when the launch carries a dev argument: any user argument that starts with `--`.
static func is_dev(args: PackedStringArray) -> bool:
	for arg: String in args:
		if arg.begins_with(ARG_PREFIX):
			return true
	return false


## Whether `path` may be a dev run's save: a .json file under user://probe_, with no way up
## and out of there.
static func is_probe_path(path: String) -> bool:
	return path.begins_with(PROBE_ROOT) and _is_plain_json(path)


## Whether `path` may be what a dev run's save starts from: a .json file of the project. Never
## a user:// path, so the player's save cannot be the source either.
static func is_source_path(path: String) -> bool:
	return path.begins_with(SOURCE_ROOT) and _is_plain_json(path)


static func _is_plain_json(path: String) -> bool:
	return path.ends_with(SAVE_SUFFIX) and not path.contains(PARENT_DIR) and not path.contains(BACKSLASH)


## Whether this launch reads and writes a save at all: an ordinary launch, or a dev run with a
## save of its own.
func saves() -> bool:
	return refusal.is_empty() and (not dev or not save_path.is_empty())


## Whether this launch may write the settings file: only an ordinary one.
func keeps_settings() -> bool:
	return not dev
