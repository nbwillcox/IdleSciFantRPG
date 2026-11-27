extends "res://tests/test_case.gd"
## One game name everywhere (ARCHITECTURE.md section 21, change 36): the title logo, the web
## loader, the credits, the Windows exe, and the CI artifact all match application/config/name.
## The game icon and boot splash (change 38) replace Godot's on desktop, web, and the exe.

const OLD_NAME: String = "scifantasy"
const ICON: String = "res://assets/brand/game_icon.png"
const SPLASH: String = "res://assets/brand/splash_screen.png"
const ICON_MIN_PX: int = 256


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


func test_game_icon_replaces_the_godot_icon() -> void:
	check_eq(str(ProjectSettings.get_setting("application/config/icon", "")), ICON, "project icon (window, web favicon)")
	var icon := load(ICON) as Texture2D
	check(icon != null, "icon loads")
	if icon != null:
		check_eq(icon.get_width(), icon.get_height(), "icon is square")
		check(icon.get_width() >= ICON_MIN_PX, "icon is big enough for the 256 px exe size")
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	for section: String in presets.get_sections():
		if section.ends_with(".options") and presets.has_section_key(section, "application/icon"):
			check_eq(presets.get_value(section, "application/icon"), ICON, "Windows exe icon")
			check(bool(presets.get_value(section, "application/modify_resources")), "exe resources are written")
		if section.ends_with(".options") and presets.has_section_key(section, "html/export_icon") \
				and presets.get_value(section, "html/custom_html_shell", "") != "":
			check(bool(presets.get_value(section, "html/export_icon")), "web build writes the favicon")
	check(FileAccess.get_file_as_string("res://web/gallery/index.html").contains("index.icon.png"), "gallery favicon")


func test_boot_splash_shows_the_game_name() -> void:
	check_eq(str(ProjectSettings.get_setting("application/boot_splash/image", "")), SPLASH, "splash image")
	check(bool(ProjectSettings.get_setting("application/boot_splash/show_image", false)), "splash shown")
	check(int(ProjectSettings.get_setting("application/boot_splash/minimum_display_time", 0)) > 0, "splash stays long enough to read")
	var splash := load(SPLASH) as Texture2D
	check(splash != null and splash.get_width() == 1920 and splash.get_height() == 1080, "splash is 1920x1080")


## The Windows export sometimes crashes on the CI runner: it runs in its own job, after the tests
## and beside the deploy, and retries, so the site never waits on it.
func test_windows_build_never_blocks_the_site() -> void:
	var workflow := FileAccess.get_file_as_string("res://.github/workflows/pages.yml")
	var build_at := workflow.find("\n  build:\n")
	var deploy_at := workflow.find("\n  deploy:\n")
	var windows_at := workflow.find("\n  windows:\n")
	check(build_at >= 0 and deploy_at > build_at and windows_at > deploy_at, "build, deploy, and windows jobs")
	var build_job := workflow.substr(build_at, deploy_at - build_at)
	var deploy_job := workflow.substr(deploy_at, windows_at - deploy_at)
	var windows_job := workflow.substr(windows_at)
	check(not build_job.contains("Windows Desktop"), "the site build does not export Windows")
	check(deploy_job.contains("needs: build") and not deploy_job.contains("windows"), "the deploy waits only on the site build")
	check(windows_job.contains("needs: build"), "Windows builds only after the tests pass")
	check(windows_job.contains("WINDOWS_EXPORT_TRIES") and windows_job.contains("build/windows/IdleSciFiRPG.exe"),
		"Windows export retries")
