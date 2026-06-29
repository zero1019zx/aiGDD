extends Control
# ============================================================
#  CombatScreen.gd  —  the core round loop.
#  Roll -> (lock / reroll) -> assign faces -> enemy intents.
#  Synergy: pip feeding + expose trigger-chain + passives.
# ============================================================

var main
var enemy_ids: Array = []
var kind: String = "normal"
var map_node: Dictionary = {}

var enemies: Array = []
var dice: Array = []
var content: VBoxContainer

# per-turn / combat state
var turn: int = 0
var pip: int = 0
var party_block: int = 0
var thorn_reflect: int = 0
var party_poison: int = 0
var rerolls_left: int = 0
var overload_count: int = 0
var double_attacks_active: bool = false
var nimble_stacks: int = 0
var pending_lock: bool = false
var phoenix_used: bool = false
var boss_extra: int = 0
var selected_die: int = -1
var awaiting_target: bool = false
var log_lines: Array = []
var combos_used: Array = []       # symbols whose 同符组合 已在本回合触发
var _just_rolled: bool = false    # 用于掷骰后的骰子弹跳动效
var _fx: Control                  # 不随 _render 重建的特效层（飘字/闪光）

func _ready() -> void:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	content = UI.vbox(8)
	m.add_child(content)
	# FX overlay sits ABOVE the (container-managed) UI and is never cleared,
	# so floating numbers / flashes survive the per-action _render() rebuild.
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)
	_init_combat()
	_start_turn()
	_render()

# ---------------- setup ----------------
func _init_combat() -> void:
	enemies = []
	for id in enemy_ids:
		enemies.append(GameData.enemy(id))
	turn = 0
	pip = 0
	party_poison = 0
	nimble_stacks = 0
	pending_lock = false
	phoenix_used = false
	boss_extra = 0
	log_lines = []
	_log("战斗开始：%s" % _enemy_names())

func _enemy_names() -> String:
	var a := []
	for e in enemies:
		a.append(e.name)
	return "、".join(a)

# ---------------- turn lifecycle ----------------
func _start_turn() -> void:
	turn += 1
	combos_used = []
	party_block = (_relic_val("start_block") if turn == 1 else 0)
	thorn_reflect = 0
	double_attacks_active = false
	overload_count = 0
	pip = _relic_val("start_pip")
	for e in enemies:
		if e.alive:
			e.statuses.erase("expose")
	_roll_dice()
	_just_rolled = true
	rerolls_left = 1 + _relic_val("reroll_plus")
	selected_die = -1
	awaiting_target = false
	_compute_intents()
	Game.play("roll")

func _roll_dice() -> void:
	dice = []
	for ci in range(Game.party.size()):
		var fi := Game.rng.randi_range(0, 5)
		dice.append({"ci": ci, "rolled": fi, "face": Game.party[ci].faces[fi],
			"locked": false, "used": false, "no_reroll": false})
	if pending_lock and dice.size() > 0:
		var k := Game.rng.randi_range(0, dice.size() - 1)
		dice[k].locked = true
		dice[k].no_reroll = true
		pending_lock = false
		_log("一颗骰被【锈蚀锁定】，本回合无法重投")

func _reroll() -> void:
	if rerolls_left <= 0 and Game.reroll_potions <= 0:
		return
	var any := false
	for d in dice:
		if not d.locked and not d.used and not d.no_reroll:
			d.rolled = Game.rng.randi_range(0, 5)
			d.face = Game.party[d.ci].faces[d.rolled]
			any = true
	if not any:
		return
	if rerolls_left > 0:
		rerolls_left -= 1
	else:
		Game.reroll_potions -= 1
		_log("使用 1 重投药水")
	if _has_char("trick"):
		nimble_stacks += 1
		if nimble_stacks >= 3:
			nimble_stacks -= 3
			pip += 2
			_log("狡环·灵巧满层 → +2 能量")
	_just_rolled = true
	Game.play("roll")
	_render_d()

func _toggle_lock(i: int) -> void:
	var d = dice[i]
	if d.used or d.no_reroll:
		return
	d.locked = not d.locked
	Game.play("click")
	_render_d()

# ---------------- assignment ----------------
func _needs_target(f: Dictionary) -> bool:
	return f.type == "attack" or (f.type == "skill" and f.get("skill", "") == "apply_expose")

func _tap_die(i: int) -> void:
	var d = dice[i]
	if d.used:
		return
	var f = d.face
	if _needs_target(f) and _alive_count() > 1:
		selected_die = i
		awaiting_target = true
		_render_d()
		return
	var tgt := -1
	if _needs_target(f):
		tgt = _first_alive_index()
	_resolve_die(i, tgt)

func _tap_enemy(j: int) -> void:
	if not awaiting_target or selected_die < 0:
		return
	if j < 0 or j >= enemies.size() or not enemies[j].alive:
		return
	_resolve_die(selected_die, j)

func _resolve_die(i: int, tgt: int) -> void:
	var d = dice[i]
	var f = d.face
	var e = null
	if tgt >= 0 and tgt < enemies.size():
		e = enemies[tgt]
	match f.type:
		"attack":
			if e == null or not e.alive:
				e = _first_alive_enemy()
			if e == null:
				return
			var base := int(f.value) + _relic_val("atk_plus")
			overload_count += 1
			if _has_char("spark") and overload_count == 3:
				base = int(round(base * 1.5))
				_log("火花·过载：本回合第3攻击 +50%")
			var dealt := _damage_enemy(e, base, f.get("trigger", "") == "ignore_block", f)
			if f.get("apply", "") == "burn":
				var st := int(f.apply_val) + _relic_val("burn_plus")
				e.statuses["burn"] = int(e.statuses.get("burn", 0)) + st
				_log("施加【燃烧 %d】" % st)
			_log("%s·%s → %d 伤害" % [Game.party[d.ci].name, f.name, dealt])
			Game.play("hit")
		"block":
			party_block += int(f.value)
			if int(f.get("reflect", 0)) > 0:
				thorn_reflect += int(f.reflect)
			_log("%s·%s → +%d 格挡" % [Game.party[d.ci].name, f.name, int(f.value)])
			_float(Vector2(180, 150), "+%d 格挡" % int(f.value), Game.c("block"), 22)
			Game.play("block")
		"pip":
			pip += int(f.value)
			_log("%s·%s → +%d 能量" % [Game.party[d.ci].name, f.name, int(f.value)])
			_float(Vector2(180, 150), "+%d 能量" % int(f.value), Game.c("pip"), 22)
			Game.play("pip")
		"resource":
			if f.get("resource", "") == "gold":
				Game.add_gold(int(f.amount))
				_log("+%d 金币" % int(f.amount))
			elif f.get("resource", "") == "potion":
				Game.add_potions(int(f.amount))
				_log("+%d 重投药水" % int(f.amount))
				Game.play("pip")
		"skill":
			if not _resolve_skill(f, e):
				return
		"curse":
			_log("锈蚀面：无任何效果")
	d.used = true
	selected_die = -1
	awaiting_target = false
	if _alive_count() == 0:
		_victory()
		return
	_render_d()

func _resolve_skill(f: Dictionary, e) -> bool:
	match f.get("skill", ""):
		"apply_expose":
			if e == null or not e.alive:
				e = _first_alive_enemy()
			if e == null:
				return false
			e.statuses["expose"] = 1
			_log("%s 被施加【暴露】(受伤+25%%)" % e.name)
			_float_on_enemy(e, "暴露", Game.c("expose"))
			Game.play("expose")
		"double_attacks":
			if pip < 3:
				_log("能量不足：超载斩需 3 能量")
				return false
			pip -= 3
			double_attacks_active = true
			_log("超载斩：本回合所有攻击 ×2")
			Game.play("combo")
		"gain_reroll":
			rerolls_left += 1
			_log("巧手：本回合 +1 重投")
			Game.play("click")
		"aoe2":
			if pip < 2:
				_log("能量不足：连环计需 2 能量")
				return false
			pip -= 2
			for en in enemies.duplicate():
				if en.alive:
					_damage_enemy(en, 2, false, f)
			_log("连环计：对所有敌人造成 2")
			Game.play("hit")
		"heal5":
			if pip < 2:
				_log("能量不足：应急包扎需 2 能量")
				return false
			pip -= 2
			Game.heal(5)
			_log("应急包扎：全队 +5 HP")
			_float(Vector2(180, 150), "+5 HP", Game.c("good"), 24)
			Game.play("pip")
		_:
			pass
	return true

func _damage_enemy(e, amount: int, ignore_block: bool = false, source_face = null) -> int:
	var dmg := amount
	var exposed := int(e.statuses.get("expose", 0)) > 0
	if source_face != null and source_face.get("trigger", "") == "expose_double" and exposed:
		dmg *= 2
		_log("【处决】暴露目标 → 双倍！")
	elif exposed:
		dmg = int(round(dmg * 1.25)) + _relic_val("expose_plus")
	if double_attacks_active and source_face != null and source_face.get("type", "") == "attack":
		dmg *= 2
	if not ignore_block and int(e.block) > 0:
		var ab: int = min(int(e.block), dmg)
		e.block = int(e.block) - ab
		dmg -= ab
	e.hp = int(e.hp) - dmg
	if e.hp <= 0:
		e.hp = 0
		e.alive = false
		_log("%s 被击败！" % e.name)
	else:
		_maybe_split(e)
	if dmg > 0:
		_float_on_enemy(e, "-%d" % dmg, Color.WHITE, 26)
	return dmg

func _maybe_split(e) -> void:
	if e.id == "slime" and not e.get("split_done", false) and e.alive and int(e.hp) < int(e.max_hp) / 2:
		e["split_done"] = true
		var s = GameData.enemy("slime_small")
		enemies.append(s)
		_log("分裂史莱姆裂开，多出一只小史莱姆！")

# ---------------- enemy phase ----------------
func _end_turn() -> void:
	awaiting_target = false
	selected_die = -1
	for e in enemies.duplicate():
		if not e.alive:
			continue
		if e.get("intent", null) == null:
			continue
		_apply_intent(e)
		if Game.hp <= 0:
			break
	_tick_enemy_dots()
	if party_poison > 0:
		Game.hp -= party_poison
		_log("中毒：-%d HP" % party_poison)
	if Game.hp <= 0:
		Game.hp = 0
		if _try_phoenix():
			pass
		else:
			_defeat()
			return
	if _alive_count() == 0:
		_victory()
		return
	_start_turn()
	_render_d()

func _apply_intent(e) -> void:
	var it = e.intent
	match it.type:
		"attack", "big", "charge":
			_party_take(e, int(it.val))
		"block":
			e.block = int(it.val)
		"attack_poison":
			_party_take(e, int(it.val))
			party_poison += 2
			_log("%s 施加【中毒 2】" % e.name)
		"attack_lock":
			_party_take(e, int(it.val))
			pending_lock = true
		"buff":
			var p = _twin_partner(e)
			if p != null and p.alive:
				p["atk_bonus"] = int(p.get("atk_bonus", 0)) + int(it.val)
				_log("%s 强化了同伴 (+%d 攻)" % [e.name, int(it.val)])
		"attack_steal":
			_party_take(e, int(it.val))
			_steal_face()

func _party_take(e, raw: int) -> void:
	var dmg := raw
	if int(e.statuses.get("weak", 0)) > 0:
		dmg = max(0, dmg - 2)
	if _has_char("anvil"):
		dmg = max(0, dmg - 1)
	var absorbed: int = min(party_block, dmg)
	party_block -= absorbed
	dmg -= absorbed
	if absorbed > 0 and thorn_reflect > 0:
		_damage_enemy(e, thorn_reflect, true)
		_log("荆棘反弹 %d" % thorn_reflect)
	Game.hp -= dmg
	if absorbed > 0:
		Game.play("block")
	if dmg > 0:
		_screen_flash(Game.c("hp"), 0.22)
		_float(Vector2(150, 95), "-%d" % dmg, Game.c("hp"), 30)
		Game.play("hurt")
	var tail := (" (格挡吸收%d)" % absorbed) if absorbed > 0 else ""
	_log("%s 命中全队 → -%d HP%s" % [e.name, dmg, tail])

func _steal_face() -> void:
	var candidates := []
	for ci in range(Game.party.size()):
		for fi in range(Game.party[ci].faces.size()):
			if Game.party[ci].faces[fi].type != "curse":
				candidates.append([ci, fi])
	if candidates.is_empty():
		return
	var pick = candidates[Game.rng.randi_range(0, candidates.size() - 1)]
	var nm: String = Game.party[pick[0]].faces[pick[1]].name
	Game.party[pick[0]].faces[pick[1]] = GameData.get_face("curse_blank")
	Game.disabled_faces += 1
	_log("锈王【夺面】：%s 的「%s」被锈蚀！" % [Game.party[pick[0]].name, nm])

func _tick_enemy_dots() -> void:
	for e in enemies.duplicate():
		if not e.alive:
			continue
		var burn := int(e.statuses.get("burn", 0))
		if burn > 0:
			_damage_enemy(e, burn, true)
			_log("%s 燃烧 -%d" % [e.name, burn])
			e.statuses["burn"] = burn - 1
			if int(e.statuses["burn"]) <= 0:
				e.statuses.erase("burn")

# ---------------- intents ----------------
func _mk(t: String, v: int, txt: String) -> Dictionary:
	return {"type": t, "val": v, "txt": txt}

func _compute_intents() -> void:
	for e in enemies:
		if e.alive:
			e["intent"] = _intent_for(e)
			e["counter"] = int(e.get("counter", 0)) + 1

func _intent_for(e) -> Dictionary:
	match e.id:
		"rat":
			return _mk("attack", 3, "攻 3")
		"shield":
			return _mk("block", 6, "格挡 6") if int(e.counter) % 2 == 0 else _mk("attack", 4, "攻 4")
		"spider":
			return _mk("attack_poison", 2, "攻 2 + 毒")
		"disruptor":
			return _mk("attack_lock", 2, "锈蚀锁骰 + 攻 2") if int(e.counter) % 2 == 0 else _mk("attack", 3, "攻 3")
		"charger":
			return _mk("charge", 2, "蓄力中… 攻 2") if int(e.counter) % 2 == 0 else _mk("big", 11, "巨击 11")
		"slime":
			return _mk("attack", 3, "攻 3")
		"slime_small":
			return _mk("attack", 2, "攻 2")
		"twin_a", "twin_b":
			var atk := 4 + int(e.get("atk_bonus", 0))
			if int(e.counter) % 2 == 0 and _twin_partner_alive(e):
				return _mk("buff", 2, "强化同伴 +2")
			return _mk("attack", atk, "攻 %d" % atk)
		"boss_rustking":
			return _boss_intent(e)
	return _mk("attack", 2, "攻 2")

func _boss_intent(e) -> Dictionary:
	var ratio := float(e.hp) / float(e.max_hp)
	if ratio > 0.5:
		var k := int(e.counter) % 3
		if k == 0:
			return _mk("attack", 5 + boss_extra, "攻 %d" % (5 + boss_extra))
		elif k == 1:
			return _mk("block", 6, "格挡 6")
		else:
			return _mk("attack", 6 + boss_extra, "攻 %d" % (6 + boss_extra))
	elif ratio > 0.25:
		if int(e.counter) % 2 == 0:
			return _mk("attack_steal", 6 + boss_extra, "夺面 + 攻 %d" % (6 + boss_extra))
		return _mk("attack", 6 + boss_extra, "攻 %d" % (6 + boss_extra))
	else:
		return _mk("attack", 8 + boss_extra, "狂暴 · 攻 %d" % (8 + boss_extra))

# ---------------- win / lose ----------------
func _victory() -> void:
	Game.play("win")
	var reward := 0
	if kind == "normal":
		reward = Game.rng.randi_range(8, 15)
	elif kind == "elite":
		reward = Game.rng.randi_range(25, 40)
	if Game.has_relic("r_luckycoin") and reward > 0:
		reward = int(round(reward * 1.5))
	if reward > 0:
		Game.add_gold(reward)
	main.combat_won(kind, map_node)

func _defeat() -> void:
	Game.play("lose")
	main.combat_lost(kind, map_node, self)

func _try_phoenix() -> bool:
	if kind != "boss" and Game.has_relic("r_phoenix") and not phoenix_used:
		phoenix_used = true
		Game.hp = 1
		_log("不死鸟羽：以 1 HP 起死回生！")
		return true
	return false

# Called by BargainScreen after a contract is signed.
func revive_from_bargain() -> void:
	boss_extra += 2
	for e in enemies:
		if e.id == "boss_rustking" and e.alive:
			e.hp = min(int(e.max_hp), int(e.hp) + 8)
	_log("【契约生效】锈王重新振作（攻击力提升）")
	_start_turn()
	_render()

# ---------------- helpers ----------------
func _relic_val(hook: String) -> int:
	var s := 0
	for r in Game.relics:
		if r.get("hook", "") == hook:
			s += int(r.get("val", 0))
	return s

func _has_char(id: String) -> bool:
	for c in Game.party:
		if c.id == id:
			return true
	return false

func _alive_count() -> int:
	var n := 0
	for e in enemies:
		if e.alive:
			n += 1
	return n

func _first_alive_enemy():
	for e in enemies:
		if e.alive:
			return e
	return null

func _first_alive_index() -> int:
	for i in range(enemies.size()):
		if enemies[i].alive:
			return i
	return -1

func _twin_partner(e):
	var want := "twin_b" if e.id == "twin_a" else "twin_a"
	for o in enemies:
		if o.id == want:
			return o
	return null

func _twin_partner_alive(e) -> bool:
	var p = _twin_partner(e)
	return p != null and p.alive

func _log(s: String) -> void:
	log_lines.append(s)
	if log_lines.size() > 4:
		log_lines = log_lines.slice(log_lines.size() - 4)

# ---------------- rendering ----------------
func _render_d() -> void:
	call_deferred("_render")

func _render() -> void:
	if not is_instance_valid(content):
		return
	for ch in content.get_children():
		content.remove_child(ch)
		ch.queue_free()

	content.add_child(_build_hud())
	content.add_child(_build_enemies())
	content.add_child(_build_midbar())
	content.add_child(UI.vfill())   # push dice toward bottom
	content.add_child(_build_dice())
	_just_rolled = false

func _build_hud() -> PanelContainer:
	var p := UI.panel(8)
	var v := UI.vbox(4)
	p.add_child(v)
	var row := UI.hbox(12)
	v.add_child(row)
	row.add_child(UI.label("HP", 16, Game.c("hp")))
	row.add_child(UI.label("%d/%d" % [Game.hp, Game.max_hp], 18))
	var bar := ProgressBar.new()
	bar.max_value = Game.max_hp
	bar.value = Game.hp
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(150, 16)
	row.add_child(bar)
	if party_block > 0:
		row.add_child(UI.chip("格挡 %d" % party_block, Game.c("block"), Color.WHITE))
	row.add_child(UI.hfill())
	row.add_child(UI.label("回合 %d" % turn, 16, Game.c("ink_dim")))

	var row2 := UI.hbox(12)
	v.add_child(row2)
	row2.add_child(UI.chip("能量 %d" % pip, Game.c("pip")))
	var rr := "重投 %d" % rerolls_left
	if Game.reroll_potions > 0:
		rr += " (+药水%d)" % Game.reroll_potions
	row2.add_child(UI.chip(rr, Game.c("resource")))
	if party_poison > 0:
		row2.add_child(UI.chip("中毒 %d" % party_poison, Game.c("poison")))
	row2.add_child(UI.hfill())
	row2.add_child(UI.label(_passive_line(), 13, Game.c("ink_dim")))
	return p

func _passive_line() -> String:
	var a := []
	for c in Game.party:
		a.append("%s·%s" % [c.name, c.passive_name])
	return "  ".join(a)

func _build_enemies() -> Control:
	var wrap := UI.hbox(10)
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	for j in range(enemies.size()):
		wrap.add_child(_enemy_widget(j))
	return wrap

func _enemy_widget(j: int) -> Control:
	var e = enemies[j]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 220)
	var border := Game.c("border")
	if awaiting_target and e.alive:
		border = Game.c("gold")
	b.add_theme_stylebox_override("normal", UI._flat(Game.c("panel"), border, 3, 6, 6))
	b.add_theme_stylebox_override("hover", UI._flat(Game.c("panel_lt"), Game.c("gold"), 3, 6, 6))
	b.add_theme_stylebox_override("pressed", UI._flat(Game.c("panel_lt"), Game.c("gold"), 3, 6, 6))
	b.pressed.connect(_tap_enemy.bind(j))
	enemies[j]["_node"] = b

	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(v)
	# intent
	var it_txt: String = e.intent.txt if e.get("intent", null) != null else "—"
	var icol := Game.c("bad")
	if e.get("intent", null) != null and e.intent.type == "block":
		icol = Game.c("block")
	elif e.get("intent", null) != null and e.intent.type == "buff":
		icol = Game.c("warn")
	if e.alive:
		var chip := UI.chip(it_txt, icol, Color.WHITE, 15)
		var cwrap := UI.hbox(0)
		cwrap.alignment = BoxContainer.ALIGNMENT_CENTER
		cwrap.add_child(chip)
		v.add_child(cwrap)
	# sprite
	var spr := UI.sprite_node(e.sprite, 80)
	if not e.alive:
		spr.modulate = Color(0.4, 0.4, 0.45, 0.6)
	var swrap := UI.hbox(0)
	swrap.alignment = BoxContainer.ALIGNMENT_CENTER
	swrap.add_child(spr)
	v.add_child(swrap)
	# name
	v.add_child(UI.label(e.name, 15, UI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	if e.alive:
		# hp
		v.add_child(UI.label("HP %d/%d" % [e.hp, e.max_hp], 14, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
		var bar := ProgressBar.new()
		bar.max_value = e.max_hp
		bar.value = e.hp
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(120, 12)
		var fill := UI._flat(Game.c("bad"), Game.c("bad"), 0, 0, 0)
		bar.add_theme_stylebox_override("fill", fill)
		v.add_child(bar)
		# status chips
		var st := UI.hbox(4)
		st.alignment = BoxContainer.ALIGNMENT_CENTER
		if int(e.block) > 0:
			st.add_child(UI.chip("盾%d" % int(e.block), Game.c("block"), Color.WHITE, 13))
		if int(e.statuses.get("expose", 0)) > 0:
			st.add_child(UI.chip("暴露", Game.c("expose"), Color("16121d"), 13))
		if int(e.statuses.get("burn", 0)) > 0:
			st.add_child(UI.chip("燃%d" % int(e.statuses.burn), Game.c("fire"), Color.WHITE, 13))
		v.add_child(st)
	else:
		v.add_child(UI.label("已击败", 14, Game.c("ink_dim"), HORIZONTAL_ALIGNMENT_CENTER))
	return b

func _build_midbar() -> Control:
	var v := UI.vbox(6)
	# log
	var lp := UI.panel(8)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lv := UI.vbox(2)
	lp.add_child(lv)
	for line in log_lines:
		lv.add_child(UI.wlabel(line, 14, UI.INK))
	v.add_child(lp)
	var cb := _build_combo_bar()
	if cb != null:
		v.add_child(cb)
	# hint + buttons
	var row := UI.hbox(10)
	var hint := "投掷完毕：点骰子分配 · 可锁定后重投"
	if awaiting_target:
		hint = "▶ 选择攻击目标（点击敌人）"
	row.add_child(UI.label(hint, 15, Game.c("gold")))
	row.add_child(UI.hfill())
	var rbtn := UI.button("重投(%d)" % rerolls_left, 20)
	if rerolls_left <= 0 and Game.reroll_potions <= 0:
		rbtn.disabled = true
	rbtn.pressed.connect(_reroll)
	row.add_child(rbtn)
	var ebtn := UI.button("结束回合", 20)
	ebtn.pressed.connect(_end_turn)
	row.add_child(ebtn)
	v.add_child(row)
	return v

func _build_dice() -> Control:
	var wrap := UI.hbox(10)
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in range(dice.size()):
		wrap.add_child(_die_column(i))
	return wrap

func _die_column(i: int) -> Control:
	var d = dice[i]
	var f = d.face
	var ch = Game.party[d.ci]
	var col := UI.vbox(3)
	# die button
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(104, 124)
	var base := UI.face_color(f)
	var bord := base.lightened(0.12)
	if selected_die == i:
		bord = Game.c("gold")
	elif d.locked:
		bord = Game.c("warn")
	b.add_theme_stylebox_override("normal", UI._flat(base.darkened(0.42), bord, 3, 4, 4))
	b.add_theme_stylebox_override("hover", UI._flat(base.darkened(0.3), Game.c("gold"), 3, 4, 4))
	b.add_theme_stylebox_override("pressed", UI._flat(base.darkened(0.5), Game.c("gold"), 3, 4, 4))
	b.pressed.connect(_tap_die.bind(i))
	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(v)
	v.add_child(UI.label(ch.name, 13, Game.c(ch.color), HORIZONTAL_ALIGNMENT_CENTER))
	var head := UI.face_type_char(f.type)
	var sym := UI.symbol_char(f.get("symbol", ""))
	if sym != "":
		head += " " + sym
	v.add_child(UI.label(head, 13, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER))
	var mid := str(f.value) if f.type in ["attack", "block", "pip"] else UI.face_type_char(f.type)
	v.add_child(UI.label(mid, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(f.name, 12, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER))
	if d.used:
		b.modulate = Color(1, 1, 1, 0.35)
	col.add_child(b)
	if _just_rolled:
		_punch(b)
	# lock toggle
	var lbtn := UI.button("已锁定" if d.locked else "锁定", 14)
	lbtn.custom_minimum_size = Vector2(104, 0)
	if d.used or d.no_reroll:
		lbtn.disabled = true
	lbtn.pressed.connect(_toggle_lock.bind(i))
	col.add_child(lbtn)
	return col


# ---------------- juice: floating text / flash / punch ----------------
func _float(pos: Vector2, text: String, color: Color, size: int = 24) -> void:
	if not is_instance_valid(_fx):
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(140, size + 8)
	l.position = pos - _fx.global_position - Vector2(70, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(l)
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y - 48, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.7)
	t.tween_callback(l.queue_free)

func _float_on_enemy(e, text: String, color: Color, size: int = 26) -> void:
	var pos := Vector2(360, 240)
	var node: Control = e.get("_node")
	if node != null and is_instance_valid(node):
		var r: Rect2 = node.get_global_rect()
		pos = Vector2(r.position.x + r.size.x / 2.0, r.position.y + 14)
	_float(pos, text, color, size)

func _screen_flash(color: Color, a: float = 0.2) -> void:
	if not is_instance_valid(_fx):
		return
	var r := ColorRect.new()
	r.color = Color(color.r, color.g, color.b, a)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(r)
	var t := create_tween()
	t.tween_property(r, "color:a", 0.0, 0.3)
	t.tween_callback(r.queue_free)

func _punch(node: Control, s: float = 1.16) -> void:
	if not is_instance_valid(node):
		return
	await get_tree().process_frame
	if not is_instance_valid(node):
		return
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(s, s)
	var t := create_tween()
	t.tween_property(node, "scale", Vector2.ONE, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---------------- synergy channel 3: 同符组合 (same-symbol combo) ----------------
func _symbol_counts() -> Dictionary:
	var counts := {}
	for d in dice:
		var s: String = d.face.get("symbol", "")
		if s != "":
			counts[s] = int(counts.get(s, 0)) + 1
	return counts

func _symbol_label(sym: String) -> String:
	match sym:
		"bolt": return "雷"
		"fire": return "火"
		"shield": return "盾"
		"target": return "标"
	return sym

func _combo_name(sym: String) -> String:
	match sym:
		"bolt": return "连锁闪电"
		"fire": return "烈焰风暴"
		"shield": return "铁壁阵"
		"target": return "精准链"
	return "组合"

func _combo_color(sym: String) -> Color:
	match sym:
		"bolt": return Game.c("pip")
		"fire": return Game.c("fire")
		"shield": return Game.c("block")
		"target": return Game.c("expose")
	return Game.c("gold")

func _combo_effect_text(sym: String, n: int) -> String:
	match sym:
		"bolt": return "全体 -%d" % (n * 2)
		"fire": return "全体【燃烧 %d】" % n
		"shield": return "+%d 格挡" % (n * 3)
		"target": return "全体【暴露】+1重投"
	return ""

func _build_combo_bar() -> Control:
	var counts := _symbol_counts()
	var avail := []
	for sym in counts:
		if int(counts[sym]) >= 2 and not combos_used.has(sym):
			avail.append(sym)
	if avail.is_empty():
		return null
	var p := UI.panel(8)
	var row := UI.hbox(8)
	p.add_child(row)
	row.add_child(UI.label("同符组合", 15, Game.c("gold")))
	for sym in avail:
		var n: int = int(counts[sym])
		var b := UI.button("%s符×%d → %s（%s）" % [_symbol_label(sym), n, _combo_name(sym), _combo_effect_text(sym, n)], 16)
		var col := _combo_color(sym)
		b.add_theme_stylebox_override("normal", UI._flat(col.darkened(0.5), col, 2, 8, 4))
		b.add_theme_stylebox_override("hover", UI._flat(col.darkened(0.3), Game.c("gold"), 2, 8, 4))
		b.add_theme_color_override("font_color", Color.WHITE)
		b.pressed.connect(_trigger_combo.bind(sym))
		row.add_child(b)
	return p

func _trigger_combo(sym: String) -> void:
	var counts := _symbol_counts()
	var n: int = int(counts.get(sym, 0))
	if n < 2 or combos_used.has(sym):
		return
	combos_used.append(sym)
	match sym:
		"bolt":
			for en in enemies.duplicate():
				if en.alive:
					_damage_enemy(en, n * 2, false, null)
			_log("同符·连锁闪电：全体 -%d" % (n * 2))
		"fire":
			for en in enemies.duplicate():
				if en.alive:
					en.statuses["burn"] = int(en.statuses.get("burn", 0)) + n + _relic_val("burn_plus")
			_log("同符·烈焰风暴：全体【燃烧 %d】" % n)
		"shield":
			party_block += n * 3
			_log("同符·铁壁阵：+%d 格挡" % (n * 3))
		"target":
			for en in enemies.duplicate():
				if en.alive:
					en.statuses["expose"] = 1
			rerolls_left += 1
			_log("同符·精准链：全体【暴露】，+1 重投")
	_screen_flash(_combo_color(sym), 0.24)
	Game.play("combo")
	if _alive_count() == 0:
		_victory()
		return
	_render_d()
