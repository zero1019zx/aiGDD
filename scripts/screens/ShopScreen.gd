extends Control

var main
var map_node: Dictionary = {}
var stock: Array = []
var decurse_price: int = 25
var content: VBoxContainer

func _ready() -> void:
	_roll_stock()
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
	content = UI.vbox(10)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	_render()

func _roll_stock() -> void:
	var ids: Array = GameData.loot_face_pool().duplicate()
	ids.shuffle()
	stock = []
	for k in range(3):
		var f := GameData.get_face(ids[k])
		stock.append({"kind": "face", "face": f, "price": int(f.cost), "sold": false})
	stock.append({"kind": "relic", "relic": _fresh_relic(), "price": 75, "sold": false})

func _fresh_relic() -> Dictionary:
	for i in range(12):
		var r := GameData.random_relic(Game.rng)
		if not Game.has_relic(r.id):
			return r
	return GameData.random_relic(Game.rng)

func _render() -> void:
	for ch in content.get_children():
		content.remove_child(ch)
		ch.queue_free()

	content.add_child(main.build_hud())
	content.add_child(UI.label("商店 · 锈铁集市", 26, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
	content.add_child(UI.label("买面=直接改造骰子；也可补给与修面。", 15, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))

	for idx in range(stock.size()):
		content.add_child(_stock_row(idx))

	# potion (repeatable)
	content.add_child(_service_row("重投药水 ×1", "运气调控硬通货（上限 %d）" % Game.MAX_POTIONS, 30,
		func(): return Game.gold >= 30 and Game.reroll_potions < Game.MAX_POTIONS,
		func():
			Game.add_gold(-30)
			Game.add_potions(1)
			_render()))

	# decurse
	content.add_child(_service_row("修复一个【锈蚀】面", "把空面换回基础【轻击】", decurse_price,
		func(): return Game.gold >= decurse_price and _has_curse(),
		func():
			if _decurse():
				Game.add_gold(-decurse_price)
				decurse_price += 10
			_render()))

	var leave := UI.button("离开商店", 20)
	leave.pressed.connect(func():
		main.finish_node(map_node)
		main.show_map())
	content.add_child(leave)

func _stock_row(idx: int) -> Control:
	var item: Dictionary = stock[idx]
	var p := UI.panel(10)
	var row := UI.hbox(12)
	p.add_child(row)
	var price := int(item.price)
	if item.kind == "face":
		var f: Dictionary = item.face
		row.add_child(UI.face_card(f, 76, 96))
		var info := UI.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UI.label(f.name, 18, UI.INK))
		info.add_child(UI.wlabel(UI.face_desc_line(f), 14, Game.c("ink_dim")))
		row.add_child(info)
	else:
		var r: Dictionary = item.relic
		var info := UI.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UI.label("遗物 · " + r.name, 18, Game.c("gold")))
		info.add_child(UI.wlabel(r.desc, 14, Game.c("ink_dim")))
		row.add_child(info)

	var btn := UI.button(("已售出" if item.sold else "%d 金" % price), 18)
	btn.custom_minimum_size = Vector2(120, 0)
	if item.sold or Game.gold < price:
		btn.disabled = true
	btn.pressed.connect(_buy.bind(idx))
	row.add_child(btn)
	return p

func _buy(idx: int) -> void:
	var item: Dictionary = stock[idx]
	if item.sold or Game.gold < int(item.price):
		return
	if item.kind == "face":
		var f: Dictionary = item.face
		Game.add_gold(-int(item.price))
		item.sold = true
		main.show_equip(f, func(): _render())
	else:
		Game.add_gold(-int(item.price))
		Game.add_relic(item.relic)
		item.sold = true
		_render()

func _service_row(title: String, sub: String, price: int, can: Callable, act: Callable) -> Control:
	var p := UI.panel(10)
	var row := UI.hbox(12)
	p.add_child(row)
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(title, 18, UI.INK))
	info.add_child(UI.label(sub, 14, Game.c("ink_dim")))
	row.add_child(info)
	var btn := UI.button("%d 金" % price, 18)
	btn.custom_minimum_size = Vector2(120, 0)
	if not can.call():
		btn.disabled = true
	btn.pressed.connect(func(): act.call())
	row.add_child(btn)
	return p

func _has_curse() -> bool:
	for c in Game.party:
		for f in c.faces:
			if f.type == "curse":
				return true
	return false

func _decurse() -> bool:
	for c in Game.party:
		for fi in range(c.faces.size()):
			if c.faces[fi].type == "curse":
				c.faces[fi] = GameData.get_face("atk_light")
				return true
	return false
