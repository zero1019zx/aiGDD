extends Control
# ============================================================
#  Main.gd  —  screen manager / run flow controller.
#  Screens are plain Control scripts; Main swaps them and
#  hosts transient overlays (equip / bargain).
# ============================================================

const S_Title   := preload("res://scripts/screens/TitleScreen.gd")
const S_Map     := preload("res://scripts/screens/MapScreen.gd")
const S_Combat  := preload("res://scripts/screens/CombatScreen.gd")
const S_Loot    := preload("res://scripts/screens/LootScreen.gd")
const S_Shop    := preload("res://scripts/screens/ShopScreen.gd")
const S_Rest    := preload("res://scripts/screens/RestScreen.gd")
const S_Event   := preload("res://scripts/screens/EventScreen.gd")
const S_Bargain := preload("res://scripts/screens/BargainScreen.gd")
const S_End     := preload("res://scripts/screens/EndScreen.gd")
const S_Equip   := preload("res://scripts/screens/EquipOverlay.gd")

var current: Control = null

var host: MarginContainer        # screens live here, inset by the device safe area

func _ready() -> void:
	theme = Game.ui_theme
	var bg := ColorRect.new()
	bg.color = Game.c("bg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	host = MarginContainer.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	show_title()

func _swap(node: Control) -> void:
	if current and is_instance_valid(current):
		current.queue_free()
	current = node
	host.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# Inset screens by the device safe area (notch / home indicator). No-op on
# desktop (safe area == full window). Uses keep_width uniform scale (720/win.x).
func _apply_safe_area() -> void:
	if host == null:
		return
	var top := 0
	var bottom := 0
	var left := 0
	var right := 0
	var win := DisplayServer.window_get_size()
	if win.x > 0 and win.y > 0:
		var safe := DisplayServer.get_display_safe_area()
		var inset := (safe.position.x > 0 or safe.position.y > 0
			or safe.size.x < win.x or safe.size.y < win.y)
		if inset:
			var sx := 720.0 / float(win.x)   # logical units per pixel
			top = int(round(safe.position.y * sx))
			bottom = int(round((win.y - safe.position.y - safe.size.y) * sx))
			left = int(round(safe.position.x * sx))
			right = int(round((win.x - safe.position.x - safe.size.x) * sx))
	host.add_theme_constant_override("margin_top", maxi(top, 0))
	host.add_theme_constant_override("margin_bottom", maxi(bottom, 0))
	host.add_theme_constant_override("margin_left", maxi(left, 0))
	host.add_theme_constant_override("margin_right", maxi(right, 0))

# ---------------- top-level screens ----------------
func show_title() -> void:
	var s := S_Title.new()
	s.main = self
	_swap(s)

func start_run() -> void:
	Game.new_run()
	show_map()

func show_map() -> void:
	var s := S_Map.new()
	s.main = self
	_swap(s)

func enter_node(node: Dictionary) -> void:
	Game.play("click")
	var t: String = node.get("type", "")
	if t == "combat":
		start_combat([node.enemy], "normal", node)
	elif t == "elite":
		start_combat(["twin_a", "twin_b"], "elite", node)
	elif t == "boss":
		start_combat([node.enemy], "boss", node)
	elif t == "shop":
		var s := S_Shop.new(); s.main = self; s.map_node = node; _swap(s)
	elif t == "rest":
		var s := S_Rest.new(); s.main = self; s.map_node = node; _swap(s)
	elif t == "event":
		var s := S_Event.new(); s.main = self; s.map_node = node; _swap(s)

func start_combat(enemy_ids: Array, kind: String, node: Dictionary) -> void:
	var s := S_Combat.new()
	s.main = self
	s.enemy_ids = enemy_ids
	s.kind = kind
	s.map_node = node
	_swap(s)

# ---------------- node completion / progression ----------------
func node_layer(node: Dictionary) -> int:
	# id like "L4_0"  -> 4
	var id: String = node.get("id", "L0_0")
	return int(id.substr(1).split("_")[0])

func finish_node(node: Dictionary) -> void:
	node["done"] = true
	Game.chosen_path.append(node.get("id", ""))
	Game.layer_index = node_layer(node) + 1

func combat_won(kind: String, node: Dictionary) -> void:
	if kind == "boss":
		win()
		return
	finish_node(node)
	show_loot(kind)

func combat_lost(kind: String, node: Dictionary, combat) -> void:
	# Only a Boss fight offers The Bargain, and only if cap not reached.
	if kind == "boss" and Game.bargain_signs < 1:
		show_bargain_overlay(combat, node)
	else:
		game_over()

func show_loot(kind: String) -> void:
	var s := S_Loot.new()
	s.main = self
	s.kind = kind
	_swap(s)

func after_loot() -> void:
	show_map()

# ---------------- overlays ----------------
func show_equip(face: Dictionary, on_done: Callable) -> void:
	var ov := S_Equip.new()
	ov.main = self
	ov.new_face = face
	ov.on_done = on_done
	add_child(ov)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func show_bargain_overlay(combat, node: Dictionary) -> void:
	var ov := S_Bargain.new()
	ov.main = self
	ov.combat = combat
	ov.map_node = node
	add_child(ov)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ---------------- end states ----------------
func win() -> void:
	Game.mark_cleared()
	var s := S_End.new()
	s.main = self
	s.victory = true
	_swap(s)

func game_over() -> void:
	var s := S_End.new()
	s.main = self
	s.victory = false
	_swap(s)

# ---------------- shared run HUD ----------------
func build_hud() -> PanelContainer:
	var p := UI.panel(8)
	var row := UI.hbox(14)
	p.add_child(row)
	# HP
	var hpbox := UI.hbox(4)
	hpbox.add_child(UI.label("HP", 16, Game.c("hp")))
	hpbox.add_child(UI.label("%d/%d" % [Game.hp, Game.max_hp], 18, UI.INK))
	row.add_child(hpbox)
	# gold
	var gbox := UI.hbox(4)
	gbox.add_child(UI.label("金", 16, Game.c("gold")))
	gbox.add_child(UI.label(str(Game.gold), 18, UI.INK))
	row.add_child(gbox)
	# potions
	var pbox := UI.hbox(4)
	pbox.add_child(UI.label("重投药水", 16, Game.c("resource")))
	pbox.add_child(UI.label(str(Game.reroll_potions), 18, UI.INK))
	row.add_child(pbox)
	row.add_child(UI.hfill())
	# dice count
	row.add_child(UI.label("骰 x%d" % Game.active_dice(), 16, Game.c("ink_dim")))
	# relics line
	if Game.relics.size() > 0:
		var names := []
		for r in Game.relics:
			names.append(r.get("name", "?"))
		var rel := UI.wlabel("遗物：" + ", ".join(names), 14, Game.c("gold"))
		p.remove_child(row)
		var v := UI.vbox(4)
		v.add_child(row)
		v.add_child(rel)
		p.add_child(v)
	return p
