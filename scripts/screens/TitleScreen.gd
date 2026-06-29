extends Control

var main

func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	v.add_child(UI.label("骰 子 尖 塔", 56, Game.c("gold"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("DiceSpire · MVP 竖切片", 22, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))

	var heroes := UI.hbox(16)
	heroes.alignment = BoxContainer.ALIGNMENT_CENTER
	for n in ["hero_anvil", "hero_spark", "hero_trick"]:
		heroes.add_child(UI.sprite_node(n, 104))
	v.add_child(heroes)

	v.add_child(UI.label("换面构筑  ·  三角色协同  ·  失败=资源置换", 18, UI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.spacer(10))

	var btn := UI.button("开始爬塔", 30)
	btn.custom_minimum_size = Vector2(300, 70)
	btn.pressed.connect(func(): main.start_run())
	var bwrap := UI.hbox(0)
	bwrap.alignment = BoxContainer.ALIGNMENT_CENTER
	bwrap.add_child(btn)
	v.add_child(bwrap)

	v.add_child(UI.spacer(6))
	if Game.slice_cleared:
		v.add_child(UI.label("【已通关竖切片 · 解锁新面投放】", 16, Game.c("good"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("已游玩 %d 局" % Game.runs_played, 14, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
