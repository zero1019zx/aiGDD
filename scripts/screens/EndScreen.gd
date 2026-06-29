extends Control

var main
var victory: bool = false

func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	if victory:
		v.add_child(UI.label("竖 切 片 通 关 ！", 48, Game.c("good"), HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.sprite_node("enemy_boss", 96))
		v.add_child(UI.label("你登顶锈铁层，击败了锈王。", 22, UI.INK, HORIZONTAL_ALIGNMENT_CENTER))
		var w := UI.wlabel("验证目标达成：换面构筑 / 三角色协同 / 失败=资源置换。\n这正是 GDD §13 立项假设要回答的三件事。", 16, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER)
		w.custom_minimum_size = Vector2(560, 0)
		v.add_child(w)
	else:
		v.add_child(UI.label("Run 结 束", 48, Game.c("bad"), HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label("全队 HP 归零，且无契约可签。", 22, UI.INK, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label("每次失败都会推进解锁与理解——再来一局。", 16, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))

	v.add_child(UI.spacer(8))
	var btn := UI.button("回到标题", 26)
	btn.custom_minimum_size = Vector2(260, 60)
	btn.pressed.connect(func(): main.show_title())
	var bw := UI.hbox(0)
	bw.alignment = BoxContainer.ALIGNMENT_CENTER
	bw.add_child(btn)
	v.add_child(bw)
