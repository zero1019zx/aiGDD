extends Control

var main
var map_node: Dictionary = {}
var content: VBoxContainer
var ev: Dictionary = {}
var mode: String = "choose"     # choose | sacrifice | result
var result_text: String = ""

func _ready() -> void:
	ev = GameData.event(map_node.get("id", ""))
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 18)
	mc.add_theme_constant_override("margin_right", 18)
	mc.add_theme_constant_override("margin_top", 16)
	mc.add_theme_constant_override("margin_bottom", 16)
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(mc)
	content = UI.vbox(12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mc.add_child(content)
	_render()

func _render() -> void:
	for ch in content.get_children():
		content.remove_child(ch)
		ch.queue_free()
	content.add_child(main.build_hud())
	content.add_child(UI.label(ev.get("title", "事件"), 26, Game.c("warn"), HORIZONTAL_ALIGNMENT_CENTER))
	var body := UI.wlabel(ev.get("text", ""), 17, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	body.custom_minimum_size = Vector2(560, 0)
	content.add_child(body)
	content.add_child(UI.spacer(6))

	if mode == "choose":
		for choice in ev.get("choices", []):
			var b := UI.button(choice.label, 19)
			b.custom_minimum_size = Vector2(520, 52)
			b.pressed.connect(_pick.bind(choice.effect))
			var w := UI.hbox(0); w.alignment = BoxContainer.ALIGNMENT_CENTER; w.add_child(b)
			content.add_child(w)
	elif mode == "sacrifice":
		content.add_child(UI.label("选择要献祭的面（将变为【锈蚀】空面，换 35 金币）：", 16, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
		var cols := UI.hbox(12)
		cols.alignment = BoxContainer.ALIGNMENT_CENTER
		for ci in range(Game.party.size()):
			cols.add_child(_char_col(ci))
		content.add_child(cols)
	else:
		content.add_child(UI.label(result_text, 18, Game.c("good"), HORIZONTAL_ALIGNMENT_CENTER))
		var cont := UI.button("继续前进", 20)
		cont.custom_minimum_size = Vector2(280, 52)
		cont.pressed.connect(func():
			main.finish_node(map_node)
			main.show_map())
		var w := UI.hbox(0); w.alignment = BoxContainer.ALIGNMENT_CENTER; w.add_child(cont)
		content.add_child(w)

func _pick(effect: String) -> void:
	match effect:
		"leave":
			result_text = "你安然离开，毫发无伤。"
			mode = "result"
		"sacrifice_face_gold":
			mode = "sacrifice"
		"gamble_relic":
			if Game.rng.randf() < 0.5:
				var r := GameData.random_relic(Game.rng)
				Game.add_relic(r)
				result_text = "祭坛裂开，掉出遗物：%s！" % r.name
			else:
				Game.hp = max(1, Game.hp - 8)
				result_text = "锈水喷溅，全队受到 8 伤害。"
			mode = "result"
		"hp_for_relic":
			Game.hp = max(1, Game.hp - 8)
			var r2 := GameData.random_relic(Game.rng)
			Game.add_relic(r2)
			result_text = "你付出 8 HP，换得遗物：%s。" % r2.name
			mode = "result"
		"buy_potions":
			if Game.gold >= 20:
				Game.add_gold(-20)
				Game.add_potions(2)
				result_text = "成交：获得重投药水（携带上限 %d）。" % Game.MAX_POTIONS
			else:
				result_text = "金币不足（需 20），商人摇摇头。"
			mode = "result"
	_render()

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
		b.pressed.connect(_sacrifice.bind(ci, fi))
		col.add_child(b)
	return col

func _sacrifice(ci: int, fi: int) -> void:
	Game.party[ci].faces[fi] = GameData.get_face("curse_blank")
	Game.add_gold(35)
	result_text = "你献祭了一个面，换得 35 金币。"
	mode = "result"
	_render()
