# Generates src/ui/theme.tres: the "holo glass" UI (ARCHITECTURE.md section 12).
# Usage: python tools/gen_theme.py src/ui/theme.tres
#
# Every accent-colored style uses P["CYAN"]. UiTheme recolors that accent at runtime to the
# player's chosen scheme (Scheme/colors/*), so the default theme stays the source of truth.
import sys

P = {"INK": "0B0F1E", "PANEL": "141B33", "TEXT": "FFFFFF", "TEXT_2": "C9D6FF",
     "CYAN": "00F0FF", "MAGENTA": "FF2E9A", "AMBER": "FFB000", "LIME": "7DFF5A"}
R = {"COMMON": "B8C2D6", "GOOD": "7DFF5A", "RARE": "3DA9FF", "MAJESTIC": "B26BFF",
     "LEGENDARY": "FFE14D", "GLOWING": "FF2E3A"}
# Accent schemes the player can pick. None collides with enemy magenta, gold amber, or heal lime.
# The Ascension chamber's own palette (fixed, never recolored by the accent scheme).
RIFT = {"BG": "070D17", "PANEL": "101827", "BORDER": "284351", "TEAL": "35E7C0", "VIOLET": "B46BFF",
        "AMBER": "E7B65A", "TEXT": "F3F6FF", "TEXT_2": "B4C2D6"}
S = {"CYAN": "00F0FF", "AZURE": "4DA6FF", "VIOLET": "A78BFF", "EMERALD": "2BF5B0", "ICE": "DDEFFF",
     "VOID": "6E7BFF", "EMBER": "FF8A5C", "ABYSS": "7FA6C9",  # Unlocked on the rift reward track.
     "AURORA": "9BE8D8", "DUSK": "C9A0DC", "TIDE": "5BC0EB"}  # Unlocked by a season's top threshold.
A = P["CYAN"]


def c(h, a=1.0):
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    f = lambda v: "%.6g" % v
    return "Color(%s, %s, %s, %s)" % (f(r), f(g), f(b), f(a))


def box(id, bg, bg_a=1.0, border=None, border_a=1.0, bw=1, radius=3, margin=None,
        draw_center=True, skew=None, sides=None):
    s = ['[sub_resource type="StyleBoxFlat" id="%s"]' % id]
    if margin is not None:
        m = margin if isinstance(margin, dict) else {"l": margin, "t": margin, "r": margin, "b": margin}
        for side in ("left", "top", "right", "bottom"):
            s.append("content_margin_%s = %s" % (side, float(m[side[0]])))
    s.append("bg_color = " + c(bg, bg_a))
    if not draw_center:
        s.append("draw_center = false")
    if skew:
        s.append("skew = Vector2(%s, 0)" % skew)
    if border:
        widths = sides or {"left": bw, "top": bw, "right": bw, "bottom": bw}
        for side in ("left", "top", "right", "bottom"):
            s.append("border_width_%s = %d" % (side, widths.get(side, 0)))
        s.append("border_color = " + c(border, border_a))
    for corner in ("top_left", "top_right", "bottom_right", "bottom_left"):
        s.append("corner_radius_%s = %d" % (corner, radius))
    s.append("anti_aliasing_size = 0.6")
    return "\n".join(s) + "\n"


def empty(id, margin):
    s = ['[sub_resource type="StyleBoxEmpty" id="%s"]' % id]
    for side in ("left", "top", "right", "bottom"):
        s.append("content_margin_%s = %s" % (side, float(margin)))
    return "\n".join(s) + "\n"


out = ['[gd_resource type="Theme" format=3]\n',
       '[ext_resource type="FontFile" path="res://src/ui/fonts/orbitron/Orbitron-Variable.ttf" id="f_orbitron"]',
       '[ext_resource type="FontFile" path="res://src/ui/fonts/rajdhani/Rajdhani-Medium.ttf" id="f_medium"]',
       '[ext_resource type="FontFile" path="res://src/ui/fonts/rajdhani/Rajdhani-SemiBold.ttf" id="f_semibold"]',
       '[ext_resource type="FontFile" path="res://src/ui/fonts/rajdhani/Rajdhani-Bold.ttf" id="f_bold"]\n',
       # Orbitron weights and tracked Rajdhani for small caps labels.
       '[sub_resource type="FontVariation" id="FontVariation_orbitron_bold"]\nbase_font = ExtResource("f_orbitron")\nvariation_opentype = {\n2003265652: 700\n}\nspacing_glyph = 2\n',
       '[sub_resource type="FontVariation" id="FontVariation_orbitron_medium"]\nbase_font = ExtResource("f_orbitron")\nvariation_opentype = {\n2003265652: 500\n}\nspacing_glyph = 4\n',
       '[sub_resource type="FontVariation" id="FontVariation_caps"]\nbase_font = ExtResource("f_bold")\nspacing_glyph = 3\n',
       '[sub_resource type="FontVariation" id="FontVariation_button"]\nbase_font = ExtResource("f_bold")\nspacing_glyph = 2\n']

# Panels: glass is drawn by GlassPanel (shader); these boxes only hold margins or light tints.
out.append(box("StyleBoxFlat_bg", P["INK"], radius=0))
out.append(empty("StyleBoxEmpty_glass_host", 0))
out.append(empty("StyleBoxEmpty_frame", 30))
out.append(empty("StyleBoxEmpty_glass_pad", 22))
out.append(box("StyleBoxFlat_dim", P["INK"], 0.55, radius=0))
out.append(box("StyleBoxFlat_card", P["INK"], 0.42, A, 0.16, 1, radius=3, margin=14))
HOT_GLOW = "shadow_color = %s\nshadow_size = 22\nanti_aliasing_size" % c(A, 0.28)
out.append(box("StyleBoxFlat_card_hot", P["INK"], 0.55, A, 0.85, 1, radius=3, margin=14).replace("anti_aliasing_size", HOT_GLOW))
# Buttons: thin outline, accent fill on hover and press.
bm = {"l": 18, "t": 8, "r": 18, "b": 8}
out.append(box("StyleBoxFlat_btn_normal", P["INK"], 0.35, A, 0.42, 1, margin=bm))
out.append(box("StyleBoxFlat_btn_hover", A, 0.12, A, 1.0, 1, margin=bm))
out.append(box("StyleBoxFlat_btn_pressed", A, 0.26, A, 1.0, 1, margin=bm))
out.append(box("StyleBoxFlat_btn_disabled", P["INK"], 0.2, P["TEXT_2"], 0.12, 1, margin=bm))
out.append(empty("StyleBoxEmpty_focus", 0))
# Key-mode focus ring (drawn by FocusRing around any focused control, only after keys or a pad).
RING_GLOW = "\n".join(["expand_margin_%s = 5.0" % side for side in ("left", "top", "right", "bottom")]
                      + ["shadow_color = %s" % c(A, 0.4), "shadow_size = 10", "anti_aliasing_size"])
out.append(box("StyleBoxFlat_focus_ring", A, 0.05, A, 1.0, 2, radius=4).replace("anti_aliasing_size", RING_GLOW))
# Nav buttons (top bar, title menu): no box until hovered; an accent bar marks hover/press.
nm = {"l": 16, "t": 6, "r": 16, "b": 6}
out.append(box("StyleBoxFlat_nav_normal", P["INK"], 0.0, margin=nm))
out.append(box("StyleBoxFlat_nav_hover", A, 0.1, A, 1.0, 2, radius=2, margin=nm, sides={"bottom": 2}))
out.append(box("StyleBoxFlat_nav_pressed", A, 0.2, A, 1.0, 2, radius=2, margin=nm, sides={"bottom": 2}))
# Dock buttons (the mobile layout's action bar): the nav look with tight sides, so six fit a phone.
dm = {"l": 6, "t": 6, "r": 6, "b": 6}
out.append(box("StyleBoxFlat_dock_normal", P["INK"], 0.0, margin=dm))
out.append(box("StyleBoxFlat_dock_hover", A, 0.1, A, 1.0, 2, radius=2, margin=dm, sides={"bottom": 2}))
out.append(box("StyleBoxFlat_dock_pressed", A, 0.2, A, 1.0, 2, radius=2, margin=dm, sides={"bottom": 2}))
mm = {"l": 28, "t": 14, "r": 28, "b": 14}
out.append(box("StyleBoxFlat_menu_normal", P["INK"], 0.0, A, 0.0, 3, radius=0, margin=mm, sides={"left": 3}))
out.append(box("StyleBoxFlat_menu_hover", A, 0.12, A, 1.0, 3, radius=0, margin=mm, sides={"left": 3}))
out.append(box("StyleBoxFlat_menu_pressed", A, 0.22, A, 1.0, 3, radius=0, margin=mm, sides={"left": 3}))
out.append(box("StyleBoxFlat_menu_disabled", P["INK"], 0.0, P["TEXT_2"], 0.0, 3, radius=0, margin=mm, sides={"left": 3}))
# List rows and toggles.
out.append(box("StyleBoxFlat_item_normal", P["INK"], 0.3, A, 0.1, 1, margin=10))
out.append(box("StyleBoxFlat_item_hover", A, 0.08, A, 0.6, 1, margin=10))
out.append(box("StyleBoxFlat_tooltip", P["INK"], 0.94, A, 0.55, 1, radius=3, margin=14))
# Sliders and scrollbars: hairline tracks.
out.append(box("StyleBoxFlat_track", P["TEXT_2"], 0.16, radius=2, margin={"l": 0, "t": 2, "r": 0, "b": 2}))
out.append(box("StyleBoxFlat_track_fill", A, 0.9, radius=2, margin={"l": 0, "t": 2, "r": 0, "b": 2}))
out.append(box("StyleBoxFlat_scroll", P["TEXT_2"], 0.06, radius=3, margin=2))
out.append(box("StyleBoxFlat_grabber", A, 0.45, radius=3, margin=2))
out.append(box("StyleBoxFlat_grabber_hl", A, 0.85, radius=3, margin=2))
out.append(box("StyleBoxFlat_chip", A, 0.14, A, 0.5, 1, radius=2, margin={"l": 10, "t": 2, "r": 10, "b": 2}))
out.append(box("StyleBoxFlat_boss_chip", P["MAGENTA"], 0.16, P["MAGENTA"], 0.8, 1, radius=2, margin={"l": 12, "t": 2, "r": 12, "b": 2}))


def label(name, color, size, font, outline=0, base="Label"):
    lines = ['%s/base_type = &"%s"' % (name, base), "%s/colors/font_color = %s" % (name, color),
             "%s/font_sizes/font_size = %d" % (name, size), "%s/fonts/font = %s" % (name, font)]
    if outline:
        lines += ["%s/colors/font_outline_color = %s" % (name, c(P["INK"], 0.85)),
                  "%s/constants/outline_size = %d" % (name, outline)]
    return lines


def button_styles(name, prefix, base=None):
    lines = []
    if base:
        lines.append('%s/base_type = &"%s"' % (name, base))
    for state, sb in (("normal", "normal"), ("hover", "hover"), ("pressed", "pressed"),
                      ("hover_pressed", "pressed"), ("disabled", "disabled" if prefix != "nav" else "normal")):
        lines.append('%s/styles/%s = SubResource("StyleBoxFlat_%s_%s")' % (name, state, prefix, sb))
    lines.append('%s/styles/focus = SubResource("StyleBoxEmpty_focus")' % name)
    return lines


ORB_B = 'SubResource("FontVariation_orbitron_bold")'
ORB_M = 'SubResource("FontVariation_orbitron_medium")'
CAPS = 'SubResource("FontVariation_caps")'
BTN = 'SubResource("FontVariation_button")'
res = ["[resource]", 'default_font = ExtResource("f_medium")', "default_font_size = 26"]
res += [
    'BackgroundPanel/base_type = &"Panel"',
    'BackgroundPanel/styles/panel = SubResource("StyleBoxFlat_bg")',
    'Panel/styles/panel = SubResource("StyleBoxEmpty_glass_host")',
    'DimPanel/base_type = &"Panel"',
    'DimPanel/styles/panel = SubResource("StyleBoxFlat_dim")',
    'FramePanel/base_type = &"PanelContainer"',
    'FramePanel/styles/panel = SubResource("StyleBoxEmpty_frame")',
    'GlassPad/base_type = &"PanelContainer"',
    'GlassPad/styles/panel = SubResource("StyleBoxEmpty_glass_pad")',
    'CardPanel/base_type = &"PanelContainer"',
    'CardPanel/styles/panel = SubResource("StyleBoxFlat_card")',
    'HotCardPanel/base_type = &"PanelContainer"',
    'HotCardPanel/styles/panel = SubResource("StyleBoxFlat_card_hot")',
    'ChipPanel/base_type = &"PanelContainer"',
    'ChipPanel/styles/panel = SubResource("StyleBoxFlat_chip")',
    'BossChip/base_type = &"PanelContainer"',
    'BossChip/styles/panel = SubResource("StyleBoxFlat_boss_chip")',
    # Buttons.
    "Button/colors/font_color = " + c(P["TEXT"]),
    "Button/colors/font_focus_color = " + c(P["TEXT"]),
    "Button/colors/font_hover_color = " + c(A),
    "Button/colors/font_hover_pressed_color = " + c(P["TEXT"]),
    "Button/colors/font_pressed_color = " + c(P["TEXT"]),
    "Button/colors/font_disabled_color = " + c(P["TEXT_2"], 0.35),
    "Button/colors/icon_normal_color = " + c(P["TEXT_2"]),
    "Button/colors/icon_hover_color = " + c(A),
    "Button/colors/icon_pressed_color = " + c(P["TEXT"]),
    "Button/colors/icon_hover_pressed_color = " + c(P["TEXT"]),
    "Button/colors/icon_focus_color = " + c(P["TEXT"]),
    "Button/colors/icon_disabled_color = " + c(P["TEXT_2"], 0.3),
    "Button/constants/h_separation = 10",
    "Button/fonts/font = " + BTN,
    "Button/font_sizes/font_size = 22",
] + button_styles("Button", "btn") + [
    'NavButton/base_type = &"Button"',
    "NavButton/colors/font_color = " + c(P["TEXT_2"]),
    "NavButton/colors/font_pressed_color = " + c(A),
    "NavButton/colors/font_hover_pressed_color = " + c(A),
    "NavButton/font_sizes/font_size = 20",
    "NavButton/fonts/font = " + CAPS,
] + button_styles("NavButton", "nav") + [
    'DockButton/base_type = &"NavButton"',
    "DockButton/constants/h_separation = 4",
    "DockButton/constants/icon_max_width = 40",
    "DockButton/font_sizes/font_size = 22",
    'DockButton/fonts/font = ExtResource("f_semibold")',
] + [line.replace("StyleBoxFlat_nav_", "StyleBoxFlat_dock_") for line in button_styles("DockButton", "nav")] + [
    'TitleButton/base_type = &"Button"',
    "TitleButton/colors/font_color = " + c(P["TEXT"]),
    "TitleButton/colors/font_hover_color = " + c(P["TEXT"]),
    "TitleButton/colors/font_disabled_color = " + c(P["TEXT_2"], 0.3),
    "TitleButton/font_sizes/font_size = 30",
    "TitleButton/fonts/font = " + ORB_M,
] + button_styles("TitleButton", "menu") + [
    'ItemButton/base_type = &"Button"',
    "ItemButton/constants/h_separation = 8",
    "ItemButton/font_sizes/font_size = 22",
    'ItemButton/fonts/font = ExtResource("f_semibold")',
    'ItemButton/styles/hover = SubResource("StyleBoxFlat_item_hover")',
    'ItemButton/styles/normal = SubResource("StyleBoxFlat_item_normal")',
    'ItemButton/styles/pressed = SubResource("StyleBoxFlat_item_hover")',
    # Check buttons, sliders, scrollbars (icons are drawn by UiTheme in the accent color).
    "CheckButton/colors/font_color = " + c(P["TEXT"]),
    "CheckButton/colors/font_hover_color = " + c(P["TEXT"]),
    "CheckButton/colors/font_pressed_color = " + c(P["TEXT"]),
    "CheckButton/colors/font_hover_pressed_color = " + c(P["TEXT"]),
    "CheckButton/colors/font_focus_color = " + c(P["TEXT"]),
    'CheckButton/fonts/font = ExtResource("f_semibold")',
    "CheckButton/font_sizes/font_size = 24",
    'CheckButton/styles/hover = SubResource("StyleBoxFlat_item_hover")',
    'CheckButton/styles/hover_pressed = SubResource("StyleBoxFlat_item_hover")',
    'CheckButton/styles/normal = SubResource("StyleBoxFlat_item_normal")',
    'CheckButton/styles/pressed = SubResource("StyleBoxFlat_item_normal")',
    'CheckButton/styles/focus = SubResource("StyleBoxEmpty_focus")',
    'HSlider/styles/slider = SubResource("StyleBoxFlat_track")',
    'HSlider/styles/grabber_area = SubResource("StyleBoxFlat_track_fill")',
    'HSlider/styles/grabber_area_highlight = SubResource("StyleBoxFlat_track_fill")',
    'HSlider/styles/focus = SubResource("StyleBoxEmpty_focus")',
    'VScrollBar/styles/scroll = SubResource("StyleBoxFlat_scroll")',
    'VScrollBar/styles/grabber = SubResource("StyleBoxFlat_grabber")',
    'VScrollBar/styles/grabber_highlight = SubResource("StyleBoxFlat_grabber_hl")',
    'VScrollBar/styles/grabber_pressed = SubResource("StyleBoxFlat_grabber_hl")',
    'TextEdit/styles/normal = SubResource("StyleBoxFlat_item_normal")',
    'TextEdit/styles/focus = SubResource("StyleBoxFlat_item_hover")',
    'TextEdit/styles/read_only = SubResource("StyleBoxFlat_item_normal")',
    "TextEdit/colors/font_color = " + c(P["TEXT_2"]),
    "TextEdit/colors/font_readonly_color = " + c(P["TEXT_2"], 0.8),
    "TextEdit/colors/selection_color = " + c(A, 0.35),
    "TextEdit/colors/caret_color = " + c(A),
    "TextEdit/font_sizes/font_size = 18",
    'TooltipPanel/styles/panel = SubResource("StyleBoxFlat_tooltip")',
    'FocusRing/styles/panel = SubResource("StyleBoxFlat_focus_ring")',
    "TooltipLabel/colors/font_color = " + c(P["TEXT"]),
    'TooltipLabel/fonts/font = ExtResource("f_medium")',
    "TooltipLabel/font_sizes/font_size = 22",
    "Label/colors/font_color = " + c(P["TEXT"]),
    "Label/colors/font_outline_color = " + c(P["INK"]),
]
res += label("HeaderLabel", c(A), 34, ORB_B)
res += label("TitleLabel", c(P["TEXT"]), 92, ORB_B)
res += label("StageLabel", c(P["TEXT"]), 34, ORB_B, outline=4)
res += label("BossLabel", c(P["MAGENTA"]), 18, CAPS)
res += ['BossLabel/styles/normal = SubResource("StyleBoxFlat_boss_chip")']
res += label("GoldLabel", c(P["AMBER"]), 30, 'ExtResource("f_bold")', outline=4)
res += label("SubHeader", c(P["TEXT_2"], 0.8), 18, CAPS)
res += label("CapsLabel", c(A), 18, CAPS)
res += label("NameLabel", c(P["TEXT"]), 24, 'ExtResource("f_semibold")', outline=5)
res += label("Small", c(P["TEXT_2"]), 21, 'ExtResource("f_medium")')
res += label("LogLabel", c(P["TEXT_2"]), 24, 'ExtResource("f_medium")')
res += label("HintLabel", c(A), 20, CAPS, outline=4)
res += label("DamageLabel", c(P["MAGENTA"]), 44, 'ExtResource("f_bold")', outline=9)
res += [
    'LogText/base_type = &"RichTextLabel"',
    "LogText/colors/default_color = " + c(P["TEXT_2"]),
    'LogText/fonts/bold_font = ExtResource("f_bold")',
    'LogText/fonts/normal_font = ExtResource("f_medium")',
    "LogText/font_sizes/bold_font_size = 23",
    "LogText/font_sizes/normal_font_size = 23",
]
# Mobile layout tokens (ARCHITECTURE.md section 12), in logical pixels of the phone canvas, read by
# the Layout autoload. A phone's short side is compact_base logical px wide (a tablet's
# regular_base), so on the narrowest phone (360 CSS px) touch_min is 48 CSS px and font_min 14.7.
# Under narrow_max logical px of safe width, side-by-side panel columns stack.
M = {"compact_base": 540, "regular_base": 720, "touch_min": 72, "touch_primary": 84, "font_min": 22,
     "margin": 16, "narrow_max": 900}
res += ["Mobile/constants/%s = %d" % (k, v) for k, v in M.items()]
res += ["Palette/colors/%s = %s" % (k, c(v)) for k, v in P.items()]
res += ["Rarity/colors/%s = %s" % (k, c(v)) for k, v in R.items()]
res += ["Rift/colors/%s = %s" % (k, c(v)) for k, v in RIFT.items()]
res += ["Scheme/colors/%s = %s" % (k, c(v)) for k, v in S.items()]
out.append("\n".join(res) + "\n")
open(sys.argv[1], "w", newline="\n").write("\n".join(out))
