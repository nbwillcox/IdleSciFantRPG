extends "res://tests/test_case.gd"
## One game name everywhere (ARCHITECTURE.md section 21, change 36): the title logo, the web
## loader, the credits, the Windows exe, and the CI artifact all match application/config/name.

const OLD_NAME: String = "scifantasy"


func _name() -> String:
	return str(ProjectSettings.get_setting("application/config/name", ""))


func test_title_logo_spells_the_project_name() -> void:
	check_eq(_name(), "Idle SciFi RPG", "project name")
	var constants: Dictionary = (load("res://src/view/title_view.gd") as GDScript).get_script_constant_map()
	check_eq("%s %s" % [constants["GAME_KICKER"], constants["GAME_TITLE"]], _name().to_upper(), "title logo")


func test_credits_name_the_game() -> void:
	var constants: Dictionary = (load("res://src/view/credits_view.gd") as GDScript).get_script_constant_map()
	var credits := str(constants["CREDITS"])
	check(credits.begins_with("[b]%s[/b]" % _name().to_upper()), "credits open with the game name")


func test_web_loader_spells_the_project_name() -> void:
	var html := FileAccess.get_file_as_string("res://web/shell.html")
	var words := _name().to_upper().split(" ", false, 1)
	check(html.contains('<div class="kicker">%s</div>' % words[0]), "loader kicker")
	check(html.contains('<div class="title">%s</div>' % words[1]), "loader title")


func test_builds_and_docs_drop_the_old_name() -> void:
	var presets := ConfigFile.new()
	check_eq(presets.load("res://export_presets.cfg"), OK, "export presets load")
	for section: String in presets.get_sections():
		if section.ends_with(".options") and presets.has_section_key(section, "application/product_name"):
			check_eq(presets.get_value(section, "application/product_name"), _name(), "Windows product name")
			check_eq(presets.get_value(section, "application/file_description"), _name(), "Windows file description")
	for path: String in ["res://export_presets.cfg", "res://.github/workflows/pages.yml", "res://web/shell.html",
			"res://README.md", "res://src/view/title_view.gd", "res://src/view/credits_view.gd"]:
		check(not FileAccess.get_file_as_string(path).to_lower().contains(OLD_NAME), "%s has no old name" % path)
