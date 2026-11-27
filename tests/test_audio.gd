extends "res://tests/test_case.gd"
## Music follows the environment family, switches to the boss theme on boss stages, and
## every sim sound effect exists.

const SFX_NAMES: Array[StringName] = [&"hit", &"dodge", &"ko_enemy", &"ko_party", &"victory", &"wipe", &"drop", &"drop_rare",
	&"artifact", &"gold", &"level_up", &"click", &"recruit", &"ascend", &"boss"]


func _battle_start(boss: bool) -> void:
	Events.sim_event.emit(BattleEvent.make(BattleEvent.BATTLE_START, 0, BattleEvent.NONE, BattleEvent.NONE, 10 if boss else 11,
		BattleEvent.FLAG_BOSS if boss else 0))


func test_every_family_has_music() -> void:
	var families := {&"boss": true}
	for def: EnvironmentDef in catalog.environments:
		families[def.music_family] = true
	for family: StringName in families:
		var tracks := Audio.catalog.tracks_for(family)
		check(tracks.size() >= 1, "family %s has music" % family)
		for track: MusicTrackDef in tracks:
			check(track.is_available(), "%s file exists" % track.id)
			var stream := track.load_stream()
			check(stream != null and stream.get_length() > 30.0, "%s is a real track" % track.id)


func test_music_follows_environment_and_boss() -> void:
	Events.env_changed.emit(&"neon_harbor", DefEnums.TimeOfDay.DAY, DefEnums.Weather.CLEAR)
	check_eq(Audio.current_family, &"city", "city plate plays city music")
	Events.env_changed.emit(&"orbital_foundry", DefEnums.TimeOfDay.DAY, DefEnums.Weather.CLEAR)
	check_eq(Audio.current_family, &"forge", "music changes with the family")
	_battle_start(true)
	check_eq(Audio.current_family, &"boss", "boss stage plays the battle theme")
	_battle_start(false)
	check_eq(Audio.current_family, &"forge", "back to the environment after the boss")


func test_sound_effects_present() -> void:
	for sfx_name: StringName in SFX_NAMES:
		check(Audio.catalog.sfx.get(sfx_name) != null, "sfx %s" % sfx_name)


func test_volume_settings_follow_settings() -> void:
	Settings.set_value(Settings.MUSIC_PCT, 40)
	Settings.set_value(Settings.SFX_PCT, 0)
	check_eq(Audio.music_volume_pct, 40, "music volume follows Settings")
	check_eq(Audio.sfx_volume_pct, 0, "sfx volume follows Settings")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "0% mutes the bus")
	Settings.set_value(Settings.MUSIC_PCT, balance.music_volume_pct)
	Settings.set_value(Settings.SFX_PCT, balance.sfx_volume_pct)
	check_eq(Audio.sfx_volume_pct, balance.sfx_volume_pct, "restored")


func test_missing_track_is_skipped_quietly() -> void:
	var missing := MusicTrackDef.new()
	missing.id = &"not_downloaded"
	missing.family = &"nowhere"
	missing.stream_path = "res://assets/audio/music/not_downloaded.mp3"
	check(not missing.is_available(), "absent file reports unavailable")
	check(missing.load_stream() == null, "no stream until the pack mounts")
	check(Audio.music_available(), "desktop and tests have every track")
	Audio.call("_crossfade_to", missing)
	check_eq(Audio.current_track, &"", "a missing track leaves music silent, not broken")
