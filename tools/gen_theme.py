# Generates src/ui/theme.tres from the ARCHITECTURE.md palette. Usage: python tools/gen_theme.py src/ui/theme.tres
import sys
P = {"INK":"0B0F1E","PANEL":"141B33","TEXT":"FFFFFF","TEXT_2":"C9D6FF","CYAN":"00F0FF","MAGENTA":"FF2E9A","AMBER":"FFB000","LIME":"7DFF5A"}
R = {"COMMON":"B8C2D6","GOOD":"7DFF5A","RARE":"3DA9FF","MAJESTIC":"B26BFF","LEGENDARY":"FFE14D","GLOWING":"FF2E3A"}
def c(h, a=1):
    r,g,b = (int(h[i:i+2],16)/255 for i in (0,2,4))
    f = lambda v: ("%.6g" % v)
    return "Color(%s, %s, %s, %s)" % (f(r),f(g),f(b),f(a))
def box(id, bg, border=None, bw=0, radius=4, margin=None, draw_center=True):
    s = ['[sub_resource type="StyleBoxFlat" id="%s"]' % id]
    if margin:
        for side in ("left","top","right","bottom"): s.append("content_margin_%s = %s" % (side, float(margin[side[0]] if isinstance(margin, dict) else margin)))
    s.append("bg_color = " + c(bg))
    if not draw_center: s.append("draw_center = false")
    if border:
        for side in ("left","top","right","bottom"): s.append("border_width_%s = %d" % (side, bw))
        s.append("border_color = " + c(border))
    for corner in ("top_left","top_right","bottom_right","bottom_left"): s.append("corner_radius_%s = %d" % (corner, radius))
    return "\n".join(s) + "\n"
out = ['[gd_resource type="Theme" format=3]\n',
 '[ext_resource type="FontFile" path="res://src/ui/fonts/orbitron/Orbitron-Variable.ttf" id="f_orbitron"]',
 '[ext_resource type="FontFile" path="res://src/ui/fonts/rajdhani/Rajdhani-Medium.ttf" id="f_medium"]',
 '[ext_resource type="FontFile" path="res://src/ui/fonts/rajdhani/Rajdhani-SemiBold.ttf" id="f_semibold"]',
 '[ext_resource type="FontFile" path="res://src/ui/fonts/rajdhani/Rajdhani-Bold.ttf" id="f_bold"]\n',
 '[sub_resource type="FontVariation" id="FontVariation_orbitron_bold"]\nbase_font = ExtResource("f_orbitron")\nvariation_opentype = {\n2003265652: 700\n}\n']
out.append(box("StyleBoxFlat_bg", P["INK"], radius=0))
out.append(box("StyleBoxFlat_panel", P["PANEL"], P["CYAN"], 0, radius=0))
out.append(box("StyleBoxFlat_btn_normal", P["PANEL"], P["CYAN"], 2, margin=12))
out.append(box("StyleBoxFlat_btn_hover", P["INK"], P["CYAN"], 3, margin=12))
out.append(box("StyleBoxFlat_btn_pressed", P["CYAN"], P["TEXT"], 2, margin=12))
out.append(box("StyleBoxFlat_btn_focus", P["INK"], P["TEXT"], 2, margin=12, draw_center=False))
out.append(box("StyleBoxFlat_btn_disabled", P["INK"], P["PANEL"], 2, margin=12))
out.append(box("StyleBoxFlat_frame", P["PANEL"], P["CYAN"], 2, radius=6, margin=24))
out.append(box("StyleBoxFlat_card", P["INK"], P["PANEL"], 2, radius=4, margin=12))
out.append(box("StyleBoxFlat_item_normal", P["INK"], P["PANEL"], 2, margin=8))
out.append(box("StyleBoxFlat_item_hover", P["PANEL"], P["CYAN"], 2, margin=8))
out.append(box("StyleBoxFlat_tooltip", P["INK"], P["CYAN"], 2, radius=4, margin=14))
dim = box("StyleBoxFlat_dim", P["INK"], radius=0).replace("bg_color = " + c(P["INK"]), "bg_color = " + c(P["INK"], 0.78))
out.append(dim)
res = ["[resource]", 'default_font = ExtResource("f_medium")', "default_font_size = 28"]
res += [
 'BackgroundPanel/base_type = &"Panel"',
 'BackgroundPanel/styles/panel = SubResource("StyleBoxFlat_bg")',
 'BossLabel/base_type = &"Label"',
 "BossLabel/colors/font_color = " + c(P["MAGENTA"]),
 "BossLabel/colors/font_outline_color = " + c(P["INK"]),
 "BossLabel/constants/outline_size = 6",
 "BossLabel/font_sizes/font_size = 36",
 'BossLabel/fonts/font = SubResource("FontVariation_orbitron_bold")',
 "Button/colors/font_color = " + c(P["TEXT"]),
 "Button/colors/font_focus_color = " + c(P["TEXT"]),
 "Button/colors/font_hover_color = " + c(P["CYAN"]),
 "Button/colors/font_hover_pressed_color = " + c(P["INK"]),
 "Button/colors/font_pressed_color = " + c(P["INK"]),
 'Button/fonts/font = ExtResource("f_bold")',
 "Button/colors/font_disabled_color = " + c(P["TEXT_2"], 0.5),
 'Button/styles/disabled = SubResource("StyleBoxFlat_btn_disabled")',
 'CardPanel/base_type = &"PanelContainer"',
 'CardPanel/styles/panel = SubResource("StyleBoxFlat_card")',
 'DimPanel/base_type = &"Panel"',
 'DimPanel/styles/panel = SubResource("StyleBoxFlat_dim")',
 'FramePanel/base_type = &"PanelContainer"',
 'FramePanel/styles/panel = SubResource("StyleBoxFlat_frame")',
 'GoldLabel/base_type = &"Label"',
 "GoldLabel/colors/font_color = " + c(P["AMBER"]),
 "GoldLabel/colors/font_outline_color = " + c(P["INK"]),
 "GoldLabel/constants/outline_size = 6",
 "GoldLabel/font_sizes/font_size = 36",
 'GoldLabel/fonts/font = ExtResource("f_bold")',
 'ItemButton/base_type = &"Button"',
 'ItemButton/constants/h_separation = 8',
 'ItemButton/font_sizes/font_size = 24',
 'ItemButton/fonts/font = ExtResource("f_semibold")',
 'ItemButton/styles/hover = SubResource("StyleBoxFlat_item_hover")',
 'ItemButton/styles/normal = SubResource("StyleBoxFlat_item_normal")',
 'ItemButton/styles/pressed = SubResource("StyleBoxFlat_item_hover")',
 'LogText/base_type = &"RichTextLabel"',
 "LogText/colors/default_color = " + c(P["TEXT_2"]),
 'LogText/fonts/bold_font = ExtResource("f_bold")',
 'LogText/fonts/normal_font = ExtResource("f_medium")',
 'LogText/font_sizes/bold_font_size = 28',
 'LogText/font_sizes/normal_font_size = 28',
 'SubHeader/base_type = &"Label"',
 "SubHeader/colors/font_color = " + c(P["TEXT_2"]),
 'SubHeader/font_sizes/font_size = 26',
 'SubHeader/fonts/font = ExtResource("f_bold")',
 'Small/base_type = &"Label"',
 "Small/colors/font_color = " + c(P["TEXT_2"]),
 'Small/font_sizes/font_size = 22',
 'Button/styles/focus = SubResource("StyleBoxFlat_btn_focus")',
 'Button/styles/hover = SubResource("StyleBoxFlat_btn_hover")',
 'Button/styles/hover_pressed = SubResource("StyleBoxFlat_btn_pressed")',
 'Button/styles/normal = SubResource("StyleBoxFlat_btn_normal")',
 'Button/styles/pressed = SubResource("StyleBoxFlat_btn_pressed")',
 'DamageLabel/base_type = &"Label"',
 "DamageLabel/colors/font_color = " + c(P["MAGENTA"]),
 "DamageLabel/colors/font_outline_color = " + c(P["INK"]),
 "DamageLabel/constants/outline_size = 10",
 "DamageLabel/font_sizes/font_size = 48",
 'DamageLabel/fonts/font = ExtResource("f_bold")',
 'TooltipPanel/styles/panel = SubResource("StyleBoxFlat_tooltip")',
 "TooltipLabel/colors/font_color = " + c(P["TEXT"]),
 'TooltipLabel/fonts/font = ExtResource("f_medium")',
 "TooltipLabel/font_sizes/font_size = 24",
 'HintLabel/base_type = &"Label"',
 "HintLabel/colors/font_color = " + c(P["CYAN"]),
 "HintLabel/colors/font_outline_color = " + c(P["INK"]),
 "HintLabel/constants/outline_size = 6",
 "HintLabel/font_sizes/font_size = 24",
 'HintLabel/fonts/font = ExtResource("f_bold")',
 'HeaderLabel/base_type = &"Label"',
 "HeaderLabel/colors/font_color = " + c(P["CYAN"]),
 "HeaderLabel/colors/font_outline_color = " + c(P["INK"]),
 "HeaderLabel/constants/outline_size = 6",
 "HeaderLabel/font_sizes/font_size = 44",
 'HeaderLabel/fonts/font = SubResource("FontVariation_orbitron_bold")',
 "Label/colors/font_color = " + c(P["TEXT"]),
 "Label/colors/font_outline_color = " + c(P["INK"]),
 'LogLabel/base_type = &"Label"',
 "LogLabel/colors/font_color = " + c(P["TEXT_2"]),
 "LogLabel/font_sizes/font_size = 26",
 'NameLabel/base_type = &"Label"',
 "NameLabel/colors/font_color = " + c(P["TEXT"]),
 "NameLabel/colors/font_outline_color = " + c(P["INK"]),
 "NameLabel/constants/outline_size = 6",
 "NameLabel/font_sizes/font_size = 26",
 'NameLabel/fonts/font = ExtResource("f_semibold")',
 'Panel/styles/panel = SubResource("StyleBoxFlat_panel")',
 "CheckButton/colors/font_color = " + c(P["TEXT"]),
 "CheckButton/colors/font_hover_color = " + c(P["CYAN"]),
 "CheckButton/colors/font_pressed_color = " + c(P["TEXT"]),
 'CheckButton/fonts/font = ExtResource("f_semibold")',
 "CheckButton/colors/font_hover_pressed_color = " + c(P["CYAN"]),
 'CheckButton/styles/hover = SubResource("StyleBoxFlat_item_hover")',
 'CheckButton/styles/hover_pressed = SubResource("StyleBoxFlat_item_hover")',
 'CheckButton/styles/normal = SubResource("StyleBoxFlat_item_normal")',
 'CheckButton/styles/pressed = SubResource("StyleBoxFlat_item_normal")',
]
res += ["Palette/colors/%s = %s" % (k, c(v)) for k, v in P.items()]
res += ["Rarity/colors/%s = %s" % (k, c(v)) for k, v in R.items()]
out.append("\n".join(res) + "\n")
open(sys.argv[1], "w", newline="\n").write("\n".join(out))
