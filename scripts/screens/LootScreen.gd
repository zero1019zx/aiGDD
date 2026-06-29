extends Control

var main
var kind: String = "normal"
var options: Array = []

func _ready() -> void:
	_roll_options()
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 16)
	mc.add_theme_constant_override("margin_right", 16)
	mc.add_theme_constant_override("margin_top", 14)
	mc.add_theme_constant_override("margin_bottom", 14)
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(mc)
	var v := UI.vbox(12)
	mc.add_child(v)

	v.add_child(main.build_hud())
	v.add_child(UI.label("战利品 · 三选一", 26, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("强化你的 build —— 这就是“换面构筑”的投放口。", 15, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))

	var row := UI.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for opt in options:
		row.add_child(_opt_card(opt))
	v.add_child(row)

	var skip := UI.button("跳过（什么都不拿）", 18)
	skip.pressed.connect(func(): main.after_loot())
	var sw := UI.hbox(0)
	sw.alignment = BoxContainer.ALIGNMENT_CENTER
	sw.add_child(skip)
	v.add_child(sw)

func _roll_options() -> void:
	var rng = Game.rng
	options = []
	if kind == "elite":
		options.append({"kind": "relic", "relic": _fresh_relic()})
		options.append({"kind": "face", "face": GameData.random_face(rng)})
		options.append({"kind": "gold", "amount": rng.randi_range(20, 35)})
	else:
		options.append({"kind": "face", "face": GameData.random_face(rng)})
		options.append({"kind": "face", "face": GameData.random_face(rng)})
		options.append({"kind": "gold", "amount": rng.randi_range(10, 16)})

func _fresh_relic() -> Dictionary:
	for i in range(12):
		var r = GameData.random_relic(Game.rng)
		if not Game.has_relic(r.id):
			return r
	return GameData.random_relic(Game.rng)

func _opt_card(opt: Dictionary) -> Control:
	var panel := UI.panel(12)
	panel.custom_minimum_size = Vector2(190, 0)
	var v := UI.vbox(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)

	if opt.kind == "face":
		var f: Dictionary = opt.face
		var cw := UI.hbox(0)
		cw.alignment = BoxContainer.ALIGNMENT_CENTER
		cw.add_child(UI.face_card(f))
		v.add_child(cw)
		v.add_child(UI.wlabel(UI.face_desc_line(f), 14, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
		var btn := UI.button("装备此面", 18)
		btn.pressed.connect(func(): main.show_equip(f, func(): main.after_loot()))
		v.add_child(btn)
	elif opt.kind == "relic":
		var r: Dictionary = opt.relic
		v.add_child(UI.label("遗物", 16, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label(r.name, 20, UI.INK, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.wlabel(r.desc, 14, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
		var btn := UI.button("拿走遗物", 18)
		btn.pressed.connect(func():
			Game.add_relic(r)
			main.after_loot())
		v.add_child(btn)
	else:
		v.add_child(UI.label("金币", 16, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label("+%d" % int(opt.amount), 34, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
		var btn := UI.button("收下金币", 18)
		btn.pressed.connect(func():
			Game.add_gold(int(opt.amount))
			main.after_loot())
		v.add_child(btn)
	return panel
