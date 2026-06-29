extends Control

var main
var map_node: Dictionary = {}
var content: VBoxContainer
var mode: String = "choose"   # choose | upgrade

func _ready() -> void:
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 16)
	mc.add_theme_constant_override("margin_right", 16)
	mc.add_theme_constant_override("margin_top", 14)
	mc.add_theme_constant_override("margin_bottom", 14)
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(mc)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mc.add_child(scroll)
	content = UI.vbox(12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	_render()

func _render() -> void:
	for ch in content.get_children():
		content.remove_child(ch)
		ch.queue_free()
	content.add_child(main.build_hud())
	content.add_child(UI.label("休息处 · 篝火", 26, Game.c("good"), HORIZONTAL_ALIGNMENT_CENTER))

	if mode == "choose":
		content.add_child(UI.label("二选一：", 18, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
		var heal := UI.button("治疗 · 回复 18 HP", 22)
		heal.custom_minimum_size = Vector2(360, 56)
		heal.pressed.connect(func():
			Game.heal(18)
			_done())
		var hw := UI.hbox(0); hw.alignment = BoxContainer.ALIGNMENT_CENTER; hw.add_child(heal)
		content.add_child(hw)

		var reforge := UI.button("重铸 · 强化一个面", 22)
		reforge.custom_minimum_size = Vector2(360, 56)
		reforge.pressed.connect(func():
			mode = "upgrade"
			_render())
		var rw := UI.hbox(0); rw.alignment = BoxContainer.ALIGNMENT_CENTER; rw.add_child(reforge)
		content.add_child(rw)
	else:
		content.add_child(UI.label("选择要强化的面（攻/防/能 +2，技能 -1 耗能，产出 +2）：", 16, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
		var cols := UI.hbox(12)
		cols.alignment = BoxContainer.ALIGNMENT_CENTER
		for ci in range(Game.party.size()):
			cols.add_child(_char_col(ci))
		content.add_child(cols)

func _char_col(ci: int) -> Control:
	var ch = Game.party[ci]
	var col := UI.vbox(4)
	var head := UI.hbox(6)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(UI.sprite_node(ch.sprite, 36))
	head.add_child(UI.label(ch.name, 16, Game.c(ch.color)))
	col.add_child(head)
	for fi in range(ch.faces.size()):
		var f = ch.faces[fi]
		var b := UI.button("", 14)
		var htxt := UI.face_type_char(f.type)
		if f.type in ["attack", "block", "pip"]:
			htxt += "·" + str(f.value)
		b.text = "%s %s" % [htxt, f.name]
		b.custom_minimum_size = Vector2(168, 38)
		var base := UI.face_color(f)
		b.add_theme_stylebox_override("normal", UI._flat(base.darkened(0.40), base.lightened(0.1), 2, 6, 4))
		b.add_theme_stylebox_override("hover", UI._flat(base.darkened(0.25), Game.c("gold"), 2, 6, 4))
		if f.type == "curse":
			b.disabled = true
		b.pressed.connect(_upgrade.bind(ci, fi))
		col.add_child(b)
	return col

func _upgrade(ci: int, fi: int) -> void:
	var f = Game.party[ci].faces[fi]
	match f.type:
		"attack", "block", "pip":
			f.value = int(f.value) + 2
		"resource":
			f.amount = int(f.amount) + 2
		"skill":
			if int(f.get("skill_cost", 0)) > 0:
				f.skill_cost = int(f.skill_cost) - 1
			else:
				f.value = int(f.value) + 2
	if not str(f.name).begins_with("强·"):
		f.name = "强·" + str(f.name)
	_done()

func _done() -> void:
	main.finish_node(map_node)
	main.show_map()
