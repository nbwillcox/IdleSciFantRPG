extends OverlayPanel
## Credits and notices (ARCHITECTURE.md section 18): who made what, the models behind the
## generated art and music, the fonts, and the Godot Engine license text that every exported
## build must carry. Reads Engine for the license so it always matches the build.

const FRAME: Vector2 = Vector2(1240, 820)
const CREDITS: String = """[b]IDLE SCIFI RPG[/b]  ·  version %s
Design and direction: nbwillcox. Built with Claude Code.
All rights reserved.

[b]ART AND AUDIO[/b]
Environment plates and sprites: generated locally with Stability AI SDXL 1.0 base (CreativeML Open RAIL++-M), upscaled with xinntao Real-ESRGAN x4plus (BSD-3-Clause).
Music: generated locally with ACE-Step 1.5 (see the ACE-Step 1.5 model card). Sound effects: synthesized in code.
UI icons, game icon, and splash screen: drawn for this game.

[b]FONTS[/b]
Orbitron, Copyright 2018 The Orbitron Project Authors. Rajdhani, Copyright (c) 2014 Indian Type Foundry. Both under the SIL Open Font License 1.1.

[b]ENGINE[/b]
Made with the Godot Engine.
"""

var _text: RichTextLabel


func title() -> String:
	return "CREDITS"


func frame_size() -> Vector2:
	return FRAME


func build() -> void:
	_text = RichTextLabel.new()
	_text.theme_type_variation = &"LogText"
	_text.bbcode_enabled = true
	_text.fit_content = false
	_text.scroll_active = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Focusable so arrows and the d-pad scroll it.
	_text.focus_mode = Control.FOCUS_ALL
	body.add_child(_text)


## The mobile layout shows the whole text and lets the page scroll under the thumb (a text box
## with its own scrollbar cannot be dragged).
func apply_layout() -> void:
	var mobile := Layout.mobile
	_text.fit_content = mobile
	_text.scroll_active = not mobile
	_text.size_flags_vertical = Control.SIZE_FILL if mobile else Control.SIZE_EXPAND_FILL
	_text.focus_mode = Control.FOCUS_NONE if mobile else Control.FOCUS_ALL


func refresh() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	_text.text = CREDITS % version + "\n" + Engine.get_license_text().strip_edges()
