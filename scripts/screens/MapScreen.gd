extends Control

var main

func _ready() -> void:
	var root := UI.vbox(8)
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 14)
	mc.add_theme_constant_override("margin_right", 14)
	mc.add_theme_constant_override("margin_top", 12)
	mc.add_theme_constant_override("margin_bottom", 12)
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(mc)
	mc.add_child(root)

	root.add_child(main.build_hud())
	root.add_child(UI.label("锈铁层 · 第一章 — 自下而上爬塔", 22, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var col := UI.vbox(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	# render top (boss) -> bottom (start)
	for li in range(Game.map_layers.size() - 1, -1, -1):
		var layer: Array = Game.map_layers[li]
		var row := UI.hbox(12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for node in layer:
			row.add_child(_node_button(li, node))
		col.add_child(row)
		if li > 0:
			col.add_child(UI.label("·  ·  ·", 16, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))

func _node_button(li: int, node: Dictionary) -> Control:
	var state := "future"
	if li < Game.layer_index:
		state = "past"
	elif li == Game.layer_index:
		state = "current"

	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(170, 104)
	var border := Game.c("border")
	var bg := Game.c("panel")
	if state == "current":
		border = Game.c("gold")
		bg = Game.c("panel_lt")
	b.add_theme_stylebox_override("normal", UI._flat(bg, border, 3, 6, 6))
	b.add_theme_stylebox_override("hover", UI._flat(Game.c("panel_lt"), Game.c("gold"), 3, 6, 6))
	b.add_theme_stylebox_override("pressed", UI._flat(Game.c("panel_lt"), Game.c("gold"), 3, 6, 6))
	b.add_theme_stylebox_override("disabled", UI._flat(Game.c("bg"), Game.c("border"), 3, 6, 6))

	if state == "current":
		b.pressed.connect(func(): main.enter_node(node))
	else:
		b.disabled = true

	var v := UI.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(v)

	# icon: enemy sprite or emblem char
	var t: String = node.get("type", "")
	var iwrap := UI.hbox(0)
	iwrap.alignment = BoxContainer.ALIGNMENT_CENTER
	if t in ["combat", "elite", "boss"]:
		var spr_name := "enemy_rat"
		if t == "elite":
			spr_name = "enemy_twin"
		elif t == "boss":
			spr_name = "enemy_boss"
		elif node.get("enemy", "") != "":
			spr_name = GameData.enemy(node.enemy).sprite
		iwrap.add_child(UI.sprite_node(spr_name, 48))
	else:
		var emblem := "商"
		var ecol := Game.c("resource")
		if t == "rest":
			emblem = "憩"; ecol = Game.c("good")
		elif t == "event":
			emblem = "遇"; ecol = Game.c("warn")
		iwrap.add_child(UI.chip(emblem, ecol, Color("16121d"), 28))
	v.add_child(iwrap)
	v.add_child(UI.label(node.get("title", "?"), 15, UI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	if state == "past":
		v.add_child(UI.label("已通过" if node.get("done", false) else "未走", 12, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
		b.modulate = Color(1, 1, 1, 0.5)
	elif state == "future":
		b.modulate = Color(1, 1, 1, 0.6)
	return b
