extends Node
# ============================================================
#  Game.gd  —  Autoload singleton "Game"
#  Holds run state, meta-progression, palette + UI theme,
#  and small global helpers. No screen logic lives here.
# ============================================================

# ---------- palette (pixel / Q版 retro) ----------
const PAL := {
	"bg":        Color("16121d"),
	"panel":     Color("241b2e"),
	"panel_lt":  Color("33263f"),
	"border":    Color("4a3a5e"),
	"border_lt": Color("6b5384"),
	"ink":       Color("efe6d8"),
	"ink_dim":   Color("9b8fae"),
	"gold":      Color("e8b341"),
	"hp":        Color("d8463a"),
	"hp_dark":   Color("7a241d"),
	"block":     Color("4a78c0"),
	"pip":       Color("ffd23f"),
	"attack":    Color("e05a4a"),
	"skill":     Color("b06ad0"),
	"resource":  Color("4ec07a"),
	"curse":     Color("7a6f86"),
	"good":      Color("6fcf6f"),
	"warn":      Color("e8a33d"),
	"bad":       Color("d8463a"),
	"expose":    Color("ff7ad0"),
	"fire":      Color("ff7a3d"),
	"poison":    Color("8fd14f"),
}

func c(name: String) -> Color:
	return PAL.get(name, Color.WHITE)

# ---------- meta (persists to user://) ----------
var runs_played: int = 0
var slice_cleared: bool = false
var meta_unlocks: Array = []   # strings

# ---------- run state ----------
var max_hp: int = 60
var hp: int = 60
var gold: int = 0
var reroll_potions: int = 0
var party: Array = []          # active character dicts (lose one -> 2 dice)
var bench_faces: Array = []    # owned-but-unequipped faces
var relics: Array = []         # relic dicts
var map_layers: Array = []     # Array[Array[node dict]]
var layer_index: int = 0       # current layer the player is choosing from
var chosen_path: Array = []    # node ids chosen, for map drawing
var bargain_signs: int = 0     # how many contracts signed this run
var disabled_faces: int = 0    # faces stolen by boss this combat (cosmetic counter)

var rng := RandomNumberGenerator.new()
var ui_theme: Theme

# -------- sprite cache --------
var _spr := {}

# -------- audio --------
const MAX_POTIONS := 3            # §11: 重投药水携带上限
var sfx_enabled := true
var _sfx := {}
var _players: Array = []

func _ready() -> void:
	rng.randomize()
	_load_meta()
	_build_theme()
	_setup_audio()

# ============================================================
#  RUN LIFECYCLE
# ============================================================
func new_run() -> void:
	runs_played += 1
	max_hp = 60
	hp = 60
	gold = 45
	reroll_potions = 1
	bench_faces = []
	relics = []
	bargain_signs = 0
	party = GameData.starting_party()
	map_layers = GameData.build_map(rng)
	layer_index = 0
	chosen_path = []
	_save_meta()

func active_dice() -> int:
	return party.size()

func has_relic(id: String) -> bool:
	for r in relics:
		if r.get("id", "") == id:
			return true
	return false

func add_relic(r: Dictionary) -> void:
	if not has_relic(r.get("id", "")):
		relics.append(r)

func heal(amount: int) -> void:
	hp = clampi(hp + amount, 0, max_hp)

func add_gold(amount: int) -> void:
	gold = max(0, gold + amount)

func add_potions(n: int) -> void:
	reroll_potions = clampi(reroll_potions + n, 0, MAX_POTIONS)

# ============================================================
#  AUDIO  (procedural WAVs in assets/sfx; pooled players)
# ============================================================
func _setup_audio() -> void:
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		_players.append(p)

func play(name: String) -> void:
	if not sfx_enabled:
		return
	var s = _get_sfx(name)
	if s == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = s
			p.play()
			return
	_players[0].stream = s
	_players[0].play()

func _get_sfx(name: String):
	if _sfx.has(name):
		return _sfx[name]
	var path := "res://assets/sfx/%s.wav" % name
	var s = load(path) if ResourceLoader.exists(path) else null
	_sfx[name] = s
	return s

# ============================================================
#  META SAVE / LOAD  (best-effort, never fatal)
# ============================================================
const SAVE_PATH := "user://dicespire_meta.json"

func _save_meta() -> void:
	var data := {
		"runs_played": runs_played,
		"slice_cleared": slice_cleared,
		"meta_unlocks": meta_unlocks,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func _load_meta() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		runs_played = int(parsed.get("runs_played", 0))
		slice_cleared = bool(parsed.get("slice_cleared", false))
		meta_unlocks = parsed.get("meta_unlocks", [])

func mark_cleared() -> void:
	slice_cleared = true
	if not meta_unlocks.has("unlock_new_faces"):
		meta_unlocks.append("unlock_new_faces")
	_save_meta()

# ============================================================
#  SPRITES
# ============================================================
func sprite(name: String) -> Texture2D:
	if _spr.has(name):
		return _spr[name]
	var path := "res://assets/sprites/%s.png" % name
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_spr[name] = tex
	return tex

# ============================================================
#  UI THEME  (chunky pixel look, CJK font)
# ============================================================
func _build_theme() -> void:
	ui_theme = Theme.new()
	var font := _load_font()
	if font:
		ui_theme.default_font = font
		ThemeDB.fallback_font = font
	ui_theme.default_font_size = 22
	ThemeDB.fallback_font_size = 22

	# Buttons — generous vertical padding for finger-friendly touch targets
	ui_theme.set_stylebox("normal", "Button", _box(PAL.panel_lt, PAL.border_lt, 3, 12, 11))
	ui_theme.set_stylebox("hover", "Button", _box(PAL.border, PAL.gold, 3, 12, 11))
	ui_theme.set_stylebox("pressed", "Button", _box(PAL.border_lt, PAL.gold, 3, 12, 11))
	ui_theme.set_stylebox("disabled", "Button", _box(Color("1d1726"), Color("2c2336"), 3, 12, 11))
	ui_theme.set_color("font_color", "Button", PAL.ink)
	ui_theme.set_color("font_hover_color", "Button", PAL.gold)
	ui_theme.set_color("font_pressed_color", "Button", PAL.gold)
	ui_theme.set_color("font_disabled_color", "Button", PAL.ink_dim)
	ui_theme.set_font_size("font_size", "Button", 22)

	# Panels
	ui_theme.set_stylebox("panel", "PanelContainer", _box(PAL.panel, PAL.border, 3, 8, 8))
	ui_theme.set_stylebox("panel", "Panel", _box(PAL.panel, PAL.border, 3, 8, 8))

	# Labels
	ui_theme.set_color("font_color", "Label", PAL.ink)
	ui_theme.set_font_size("font_size", "Label", 22)

	# ProgressBar
	ui_theme.set_stylebox("background", "ProgressBar", _box(Color("120e18"), PAL.border, 2, 0, 0))
	var fill := _box(PAL.hp, PAL.hp, 0, 0, 0)
	ui_theme.set_stylebox("fill", "ProgressBar", fill)
	ui_theme.set_color("font_color", "ProgressBar", PAL.ink)

func _box(bg: Color, border: Color, bw: int = 3, mx: int = 8, my: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.corner_radius_top_left = 0
	s.corner_radius_top_right = 0
	s.corner_radius_bottom_left = 0
	s.corner_radius_bottom_right = 0
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s

func _load_font() -> Font:
	var path := "res://assets/ui_font.otf"
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is Font:
			return r
	# Runtime fallback (no import needed)
	var ff := FontFile.new()
	if ff.has_method("load_dynamic_font"):
		ff.load_dynamic_font(path)
		return ff
	return null
