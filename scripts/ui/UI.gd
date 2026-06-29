class_name UI
extends RefCounted
# ============================================================
#  UI.gd  —  static widget builders shared by all screens.
#  Keeps the pixel / Q版 look consistent.
# ============================================================

const INK := Color(0.937, 0.902, 0.847)

static func label(text: String, size: int = 22, color: Color = INK, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l

static func wlabel(text: String, size: int = 18, color: Color = INK, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	return b

static func sprite_node(name: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Game.sprite(name)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func spacer(h: int = 8) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

static func hfill() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func vfill() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func panel(pad: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(Game.c("panel"), Game.c("border"), 3, pad, pad))
	return p

static func _flat(bg: Color, border: Color, bw: int, mx: int, my: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.corner_radius_top_left = 0
	s.corner_radius_top_right = 0
	s.corner_radius_bottom_left = 0
	s.corner_radius_bottom_right = 0
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s

# ----- status / info chips -----
static func chip(text: String, bg: Color, fg: Color = Color("16121d"), size: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(bg, bg.darkened(0.3), 2, 6, 2))
	p.add_child(label(text, size, fg, HORIZONTAL_ALIGNMENT_CENTER))
	return p

# ----- face visuals -----
static func face_type_char(t: String) -> String:
	match t:
		"attack": return "攻"
		"block": return "防"
		"pip": return "能"
		"skill": return "术"
		"resource": return "产"
		"curse": return "诅"
	return "?"

static func face_color(face: Dictionary) -> Color:
	match face.get("type", ""):
		"attack": return Game.c("attack")
		"block": return Game.c("block")
		"pip": return Game.c("pip")
		"skill": return Game.c("skill")
		"resource": return Game.c("resource")
		"curse": return Game.c("curse")
	return Game.c("panel")

static func symbol_char(s: String) -> String:
	match s:
		"bolt": return "雷"
		"fire": return "火"
		"shield": return "盾"
		"target": return "标"
	return ""

static func face_box(base: Color) -> StyleBoxFlat:
	return _flat(base.darkened(0.42), base.lightened(0.12), 3, 4, 4)

# A non-interactive face card (used in shop / loot / equip / dice visuals)
static func face_card(face: Dictionary, w: int = 88, h: int = 112) -> PanelContainer:
	var base := face_color(face)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", face_box(base))
	var v := vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)

	var top := hbox(4)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(label(face_type_char(face.get("type", "")), 15, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER))
	var sc := symbol_char(face.get("symbol", ""))
	if sc != "":
		top.add_child(label(sc, 15, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(top)

	var big := ""
	if face.get("type", "") in ["attack", "block", "pip"]:
		big = str(face.get("value", 0))
	else:
		big = face_type_char(face.get("type", ""))
	v.add_child(label(big, 38, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))

	var nm := wlabel(face.get("name", "?"), 14, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(nm)
	return p

# Tooltip-ish one-line description for a face
static func face_desc_line(face: Dictionary) -> String:
	var s: String = face.get("desc", "")
	if int(face.get("skill_cost", 0)) > 0:
		s = "[耗能 %d] %s" % [int(face.skill_cost), s]
	return s
