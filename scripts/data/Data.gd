class_name GameData
extends RefCounted
# ============================================================
#  Data.gd  —  static content tables (faces / characters /
#  relics / enemies / map / events).  Access via GameData.xxx
#  Every getter returns a fresh deep-duplicate so instances
#  never share references.
# ============================================================

static var _faces_cache := {}

# ---------- FACE FACTORY ----------
static func _face(d: Dictionary) -> Dictionary:
	var base := {
		"id": "", "name": "", "type": "attack", "value": 0, "symbol": "",
		"rarity": "common", "desc": "", "trigger": "", "skill_cost": 0,
		"cost": 0, "apply": "", "apply_val": 0, "reflect": 0,
		"resource": "", "amount": 0, "skill": "", "aoe": false,
	}
	for k in d:
		base[k] = d[k]
	return base

static func _build_faces() -> void:
	var list := [
		# --- attacks ---
		{"id": "atk_light", "name": "轻击", "type": "attack", "value": 2, "rarity": "common", "cost": 20, "desc": "造成 2 伤害"},
		{"id": "atk_slash", "name": "劈砍", "type": "attack", "value": 4, "rarity": "common", "cost": 26, "desc": "造成 4 伤害"},
		{"id": "atk_heavy", "name": "重斩", "type": "attack", "value": 6, "rarity": "uncommon", "cost": 44, "desc": "造成 6 伤害"},
		{"id": "atk_burn", "name": "火刃", "type": "attack", "value": 3, "symbol": "fire", "rarity": "uncommon", "cost": 38, "apply": "burn", "apply_val": 2, "desc": "造成 3，施加【燃烧 2】"},
		{"id": "atk_bolt", "name": "雷击", "type": "attack", "value": 3, "symbol": "bolt", "rarity": "uncommon", "cost": 34, "desc": "造成 3（雷符）"},
		{"id": "atk_exec", "name": "处决", "type": "attack", "value": 3, "rarity": "uncommon", "cost": 40, "trigger": "expose_double", "desc": "造成 3；若目标【暴露】则改为 ×2"},
		{"id": "atk_pierce", "name": "穿刺", "type": "attack", "value": 4, "symbol": "target", "rarity": "uncommon", "cost": 38, "trigger": "ignore_block", "desc": "造成 4，无视格挡"},
		{"id": "atk_smash", "name": "巨力重砸", "type": "attack", "value": 7, "rarity": "epic", "cost": 64, "desc": "造成 7 伤害（史诗）"},
		# --- blocks ---
		{"id": "blk_light", "name": "格挡", "type": "block", "value": 3, "rarity": "common", "cost": 20, "desc": "获得 3 格挡"},
		{"id": "blk_guard", "name": "铁壁", "type": "block", "value": 5, "symbol": "shield", "rarity": "uncommon", "cost": 34, "desc": "获得 5 格挡"},
		{"id": "blk_thorn", "name": "荆棘格挡", "type": "block", "value": 4, "symbol": "shield", "rarity": "epic", "cost": 58, "reflect": 3, "desc": "获得 4 格挡；本回合受击反弹 3"},
		# --- pip / energy ---
		{"id": "pip_one", "name": "聚能", "type": "pip", "value": 1, "rarity": "common", "cost": 20, "desc": "产生 1 能量(pip)"},
		{"id": "pip_two", "name": "充能", "type": "pip", "value": 2, "rarity": "uncommon", "cost": 32, "desc": "产生 2 能量(pip)"},
		{"id": "pip_bolt", "name": "雷容", "type": "pip", "value": 1, "symbol": "bolt", "rarity": "common", "cost": 22, "desc": "产生 1 能量（雷符）"},
		# --- skills ---
		{"id": "sk_expose", "name": "曝光", "type": "skill", "rarity": "uncommon", "cost": 30, "skill": "apply_expose", "desc": "施加【暴露】(目标本回合受伤 +25%)"},
		{"id": "sk_overload", "name": "超载斩", "type": "skill", "rarity": "epic", "cost": 62, "skill_cost": 3, "skill": "double_attacks", "desc": "消耗 3 能量：本回合所有攻击 ×2"},
		{"id": "sk_reroll", "name": "巧手", "type": "skill", "rarity": "uncommon", "cost": 28, "skill": "gain_reroll", "desc": "获得 +1 重投（本回合）"},
		{"id": "sk_chain", "name": "连环计", "type": "skill", "rarity": "uncommon", "cost": 36, "skill_cost": 2, "skill": "aoe2", "aoe": true, "desc": "消耗 2 能量：对所有敌人造成 2"},
		{"id": "sk_mend", "name": "应急包扎", "type": "skill", "rarity": "uncommon", "cost": 30, "skill_cost": 2, "skill": "heal5", "desc": "消耗 2 能量：全队回复 5 HP"},
		# --- resource ---
		{"id": "res_coin", "name": "财运", "type": "resource", "rarity": "common", "cost": 20, "resource": "gold", "amount": 4, "desc": "产出 4 金币"},
		{"id": "res_potion", "name": "灵巧药剂", "type": "resource", "rarity": "uncommon", "cost": 24, "resource": "potion", "amount": 1, "desc": "产出 1 重投药水"},
		# --- curse ---
		{"id": "curse_blank", "name": "锈蚀", "type": "curse", "rarity": "curse", "cost": 0, "desc": "空面：无任何效果"},
	]
	_faces_cache.clear()
	for d in list:
		_faces_cache[d["id"]] = _face(d)

static func faces() -> Dictionary:
	if _faces_cache.is_empty():
		_build_faces()
	return _faces_cache

static func get_face(id: String) -> Dictionary:
	var all := faces()
	if all.has(id):
		return all[id].duplicate(true)
	return _face({"id": "missing", "name": "?", "type": "curse"})

# ---------- CHARACTERS ----------
static func starting_party() -> Array:
	return [
		{
			"id": "anvil", "name": "铁砧", "role": "坦克 / 前排", "sprite": "hero_anvil",
			"color": "block", "symbol": "shield",
			"passive": "guard", "passive_name": "护卫",
			"passive_desc": "敌人每次攻击对全队 -1 伤害",
			"faces": _faces_of(["blk_light", "blk_light", "blk_guard", "atk_slash", "atk_light", "pip_one"]),
		},
		{
			"id": "spark", "name": "火花", "role": "爆发 / 输出", "sprite": "hero_spark",
			"color": "attack", "symbol": "fire",
			"passive": "overload", "passive_name": "过载",
			"passive_desc": "本回合第 3 个分配的攻击面 +50%",
			"faces": _faces_of(["atk_slash", "atk_bolt", "atk_burn", "sk_expose", "atk_exec", "pip_one"]),
		},
		{
			"id": "trick", "name": "狡环", "role": "操控 / 辅助", "sprite": "hero_trick",
			"color": "resource", "symbol": "target",
			"passive": "nimble", "passive_name": "灵巧",
			"passive_desc": "每次重投积 1 层巧劲，满 3 层得 +2 能量",
			"faces": _faces_of(["pip_bolt", "pip_two", "sk_reroll", "res_coin", "atk_light", "blk_light"]),
		},
	]

static func _faces_of(ids: Array) -> Array:
	var out := []
	for id in ids:
		out.append(get_face(id))
	return out

# ---------- RELICS ----------
static var _relics := {
	"r_dicebag":    {"id": "r_dicebag", "name": "骰袋", "desc": "每回合 +1 重投", "hook": "reroll_plus", "val": 1},
	"r_whetstone":  {"id": "r_whetstone", "name": "磨刀石", "desc": "所有攻击 +1", "hook": "atk_plus", "val": 1},
	"r_aegis":      {"id": "r_aegis", "name": "护心镜", "desc": "每场战斗开始 +4 格挡", "hook": "start_block", "val": 4},
	"r_capacitor":  {"id": "r_capacitor", "name": "蓄能电容", "desc": "每回合开始 +1 能量", "hook": "start_pip", "val": 1},
	"r_emberheart": {"id": "r_emberheart", "name": "余烬之心", "desc": "【燃烧】额外 +1 层", "hook": "burn_plus", "val": 1},
	"r_luckycoin":  {"id": "r_luckycoin", "name": "幸运币", "desc": "战斗金币 +50%", "hook": "gold_mult", "val": 0},
	"r_exposer":    {"id": "r_exposer", "name": "显影镜", "desc": "对【暴露】敌人额外 +1 伤害", "hook": "expose_plus", "val": 1},
	"r_phoenix":    {"id": "r_phoenix", "name": "不死鸟羽", "desc": "非 Boss 战首次致死时以 1 HP 存活（每局 1 次）", "hook": "phoenix", "val": 0},
}

static func relic(id: String) -> Dictionary:
	if _relics.has(id):
		return _relics[id].duplicate(true)
	return {}

static func all_relic_ids() -> Array:
	return _relics.keys()

# ---------- ENEMIES ----------
static var _enemies := {
	"rat":        {"id": "rat", "name": "锈鼠", "sprite": "enemy_rat", "hp": 11, "teach": "基础分配"},
	"shield":     {"id": "shield", "name": "盾卫", "sprite": "enemy_shield", "hp": 16, "teach": "破防 / 集火"},
	"spider":     {"id": "spider", "name": "毒蛛", "sprite": "enemy_spider", "hp": 13, "teach": "速战 vs 苟"},
	"disruptor":  {"id": "disruptor", "name": "干扰者", "sprite": "enemy_disruptor", "hp": 14, "teach": "操控应对"},
	"charger":    {"id": "charger", "name": "蓄力者", "sprite": "enemy_charger", "hp": 18, "teach": "抢输出窗口 / 格挡墙"},
	"slime":      {"id": "slime", "name": "分裂史莱姆", "sprite": "enemy_slime", "hp": 15, "teach": "AOE / 目标选择"},
	"slime_small":{"id": "slime_small", "name": "小史莱姆", "sprite": "enemy_slime_small", "hp": 6, "teach": ""},
	"twin_a":     {"id": "twin_a", "name": "熔炉·赤", "sprite": "enemy_twin", "hp": 22, "teach": "目标优先级"},
	"twin_b":     {"id": "twin_b", "name": "熔炉·蓝", "sprite": "enemy_twin", "hp": 22, "teach": "目标优先级"},
	"boss_rustking":{"id": "boss_rustking", "name": "锈王", "sprite": "enemy_boss", "hp": 130, "teach": "Boss 考题 + 失败置换"},
}

static func enemy(id: String) -> Dictionary:
	var d: Dictionary = _enemies.get(id, _enemies["rat"]).duplicate(true)
	d["max_hp"] = d["hp"]
	d["block"] = 0
	d["statuses"] = {}     # expose / burn / poison / weak -> turns/stacks
	d["counter"] = 0       # internal AI counter
	d["alive"] = true
	return d

# ---------- LOOT / SHOP POOLS ----------
static func loot_face_pool() -> Array:
	return ["atk_heavy", "atk_burn", "atk_bolt", "atk_exec", "atk_pierce", "atk_smash",
			"blk_guard", "blk_thorn", "pip_two", "pip_bolt",
			"sk_expose", "sk_overload", "sk_reroll", "sk_chain", "sk_mend",
			"res_coin", "res_potion"]

static func random_face(rng: RandomNumberGenerator) -> Dictionary:
	# rarity-weighted draw from the loot pool
	var pool := loot_face_pool()
	var weighted := []
	for id in pool:
		var f: Dictionary = faces()[id]
		var w := 60
		match f["rarity"]:
			"common": w = 60
			"uncommon": w = 30
			"epic": w = 10
		for i in range(w):
			weighted.append(id)
	return get_face(weighted[rng.randi_range(0, weighted.size() - 1)])

static func random_relic(rng: RandomNumberGenerator) -> Dictionary:
	var ids := all_relic_ids()
	return relic(ids[rng.randi_range(0, ids.size() - 1)])

# ---------- MAP ----------
static func _node(id: String, type: String, title: String, enemy_id: String = "") -> Dictionary:
	return {"id": id, "type": type, "title": title, "enemy": enemy_id, "done": false}

static func build_map(rng: RandomNumberGenerator) -> Array:
	# NOTE: index into a *typed* Array[String] so the element type is String
	# (Godot 4.6 cannot infer ':=' from indexing an untyped array literal).
	var pool1: Array[String] = ["charger", "shield"]
	var pool2: Array[String] = ["spider", "shield"]
	var pool3: Array[String] = ["slime", "spider"]
	var c1 := pool1[rng.randi_range(0, 1)]
	var c2 := pool2[rng.randi_range(0, 1)]
	var c3a := "disruptor"
	var c3b := pool3[rng.randi_range(0, 1)]
	return [
		[_node("L0_0", "combat", "普通战斗", "rat")],
		[_node("L1_0", "combat", "普通战斗", c1), _node("L1_1", "event", "事件 · 锈蚀祭坛")],
		[_node("L2_0", "shop", "商店"), _node("L2_1", "combat", "普通战斗", c2)],
		[_node("L3_0", "rest", "休息处")],
		[_node("L4_0", "elite", "精英 · 双子熔炉", "twin")],
		[_node("L5_0", "combat", "普通战斗", c3a), _node("L5_1", "combat", "普通战斗", c3b)],
		[_node("L6_0", "boss", "Boss · 锈王", "boss_rustking")],
	]

# ---------- EVENTS ----------
static func event(id: String) -> Dictionary:
	match id:
		"L1_1":
			return {
				"title": "锈蚀祭坛",
				"text": "一座渗着锈水的祭坛。坛上凹槽似乎想要「吞掉」些什么，作为交换。",
				"choices": [
					{"label": "献祭一个面 → 得 35 金币", "effect": "sacrifice_face_gold"},
					{"label": "撬开祭坛（50% 得遗物 / 50% 受 8 伤害）", "effect": "gamble_relic"},
					{"label": "不碰，安全离开", "effect": "leave"},
				],
			}
		_:
			return {
				"title": "迷雾商人",
				"text": "雾里浮出一个兜帽商人，只做一锤子买卖。",
				"choices": [
					{"label": "付 8 HP → 换 1 个随机遗物", "effect": "hp_for_relic"},
					{"label": "付 20 金币 → 得 2 重投药水", "effect": "buy_potions"},
					{"label": "摆摆手离开", "effect": "leave"},
				],
			}
