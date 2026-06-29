extends Control
# ============================================================
#  BargainScreen.gd  —  the signature "失败=资源置换" overlay.
#  Shown ONLY when the party wipes during the Boss fight and
#  the per-run contract cap (MVP = 1) has not been reached.
#  Accept a cost -> pay it -> revive & resume the SAME fight.
# ============================================================

var main
var combat
var map_node: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	Game.play("bargain")
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.04, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel(18)
	center.add_child(panel)
	var v := UI.vbox(12)
	panel.add_child(v)

	v.add_child(UI.label("献 祭 契 约", 40, Game.c("expose"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("The Bargain — 招牌机制", 16, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
	var line := UI.wlabel("锈王：「你的躯壳碎了……但我们还能再谈一笔。」\n全队 HP 归零。挑一剂最不痛的毒药，付出代价、续战；或拒绝，光荣战死。", 17, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	line.custom_minimum_size = Vector2(620, 0)
	v.add_child(line)

	var cards := UI.hbox(16)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_child(_cost_card(
		"血税",
		"永久 −15% 最大 HP",
		"以 40%% HP 复活",
		"最软的代价：容错变低，但 build 不变。",
		Game.c("hp"),
		_accept_blood))
	var can_cull := Game.party.size() > 1
	cards.add_child(_cost_card(
		"减员",
		"失去 1 个角色 → 降为 %d 骰" % maxi(1, Game.party.size() - 1),
		"以 30%% HP 复活",
		"少人精炼：每颗骰更关键、协同被稀释——验证 2 骰可玩性。",
		Game.c("warn"),
		_accept_cull if can_cull else Callable(),
		can_cull))
	v.add_child(cards)

	v.add_child(UI.label("每局仅可签约 1 次（竖切片设定）。签约后锈王会强化（防白嫖）。", 14, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))

	var reject := UI.button("拒绝 · 光荣战死（结束 run）", 18)
	reject.pressed.connect(func(): main.game_over())
	var rw := UI.hbox(0)
	rw.alignment = BoxContainer.ALIGNMENT_CENTER
	rw.add_child(reject)
	v.add_child(rw)

func _cost_card(title: String, cost: String, revive: String, hint: String, accent: Color, on_accept: Callable, enabled: bool = true) -> Control:
	var p := UI.panel(14)
	p.custom_minimum_size = Vector2(280, 0)
	var v := UI.vbox(8)
	p.add_child(v)
	v.add_child(UI.label(title, 26, accent, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(cost, 18, UI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(revive, 16, Game.c("good"), HORIZONTAL_ALIGNMENT_CENTER))
	var h := UI.wlabel(hint, 14, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER)
	h.custom_minimum_size = Vector2(250, 0)
	v.add_child(h)
	var b := UI.button("签下契约" if enabled else "不可用（已至下限）", 18)
	b.disabled = not enabled
	if enabled:
		b.pressed.connect(on_accept)
	v.add_child(b)
	return p

func _accept_blood() -> void:
	Game.max_hp = maxi(20, int(round(Game.max_hp * 0.85)))
	Game.hp = maxi(1, int(round(Game.max_hp * 0.40)))
	_sign_and_resume()

func _accept_cull() -> void:
	if Game.party.size() > 1:
		Game.party.pop_back()
	Game.hp = maxi(1, int(round(Game.max_hp * 0.30)))
	_sign_and_resume()

func _sign_and_resume() -> void:
	Game.bargain_signs += 1
	queue_free()
	if is_instance_valid(combat):
		combat.revive_from_bargain()
	else:
		main.show_map()
