extends Control
# Overlay for 换面: replace one of a character's 6 face-slots
# with new_face, or bench it. Calls on_done() when finished.

var main
var new_face: Dictionary
var on_done: Callable

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel(16)
	center.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)

	v.add_child(UI.label("换面 · 选择要替换的面", 26, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
	var nf := UI.hbox(12)
	nf.alignment = BoxContainer.ALIGNMENT_CENTER
	nf.add_child(UI.face_card(new_face))
	var dv := UI.vbox(2)
	dv.add_child(UI.label("新面：%s" % new_face.get("name", "?"), 18, UI.INK))
	var dl := UI.wlabel(UI.face_desc_line(new_face), 15, Game.c("ink_dim"))
	dl.custom_minimum_size = Vector2(300, 0)
	dv.add_child(dl)
	nf.add_child(dv)
	v.add_child(nf)

	v.add_child(UI.label("点击任意角色的一个面进行替换：", 15, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))

	var cols := UI.hbox(12)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	for ci in range(Game.party.size()):
		cols.add_child(_char_col(ci))
	v.add_child(cols)

	var bench := UI.button("放入备库（暂不装备）", 18)
	bench.pressed.connect(_to_bench)
	var bw := UI.hbox(0)
	bw.alignment = BoxContainer.ALIGNMENT_CENTER
	bw.add_child(bench)
	v.add_child(bw)

func _char_col(ci: int) -> Control:
	var ch = Game.party[ci]
	var col := UI.vbox(4)
	var head := UI.hbox(6)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(UI.sprite_node(ch.sprite, 36))
	head.add_child(UI.label(ch.name, 16, Game.c(ch.color)))
	col.add_child(head)
	for fi in range(ch.faces.size()):
		col.add_child(_slot_button(ci, fi))
	return col

func _slot_button(ci: int, fi: int) -> Button:
	var f = Game.party[ci].faces[fi]
	var b := UI.button("", 14)
	var head := UI.face_type_char(f.type)
	if f.type in ["attack", "block", "pip"]:
		head += "·" + str(f.value)
	b.text = "%s  %s" % [head, f.name]
	b.custom_minimum_size = Vector2(168, 38)
	var base := UI.face_color(f)
	b.add_theme_stylebox_override("normal", UI._flat(base.darkened(0.40), base.lightened(0.1), 2, 6, 4))
	b.add_theme_stylebox_override("hover", UI._flat(base.darkened(0.25), Game.c("gold"), 2, 6, 4))
	b.add_theme_stylebox_override("pressed", UI._flat(base.darkened(0.5), Game.c("gold"), 2, 6, 4))
	b.pressed.connect(_replace.bind(ci, fi))
	return b

func _replace(ci: int, fi: int) -> void:
	var old = Game.party[ci].faces[fi]
	Game.party[ci].faces[fi] = new_face
	if old.type != "curse":
		Game.bench_faces.append(old)
	_close()

func _to_bench() -> void:
	Game.bench_faces.append(new_face)
	_close()

func _close() -> void:
	var cb := on_done
	queue_free()
	if cb.is_valid():
		cb.call()
