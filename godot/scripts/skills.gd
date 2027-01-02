extends Node
## Fertigkeiten: Erfahrung aus Arbeit und Kampf → Stufen → Fertigkeitspunkte.
## Jeder Punkt steigert eine Fertigkeit um eine Stufe (max. 5). Die Wirkung greift an den Stellen im Spiel,
## die über mul()/bonus() nachfragen (Holz je Baum, Stein je Schlag, Schaden, Leben, Sammeln, Baukosten).

signal changed

const MAX := 5
const SKILLS := {
	"holz":   {"name": "Holzfäller", "icon": "wood", "desc": "+1 Holz je gefälltem Baum pro Stufe"},
	"stein":  {"name": "Bergmann", "icon": "stone", "desc": "+20 % Chance auf einen Extra-Stein je Schlag pro Stufe"},
	"kampf":  {"name": "Kämpfer", "icon": "sword", "desc": "+8 % Schaden pro Stufe"},
	"zaeh":   {"name": "Zähigkeit", "icon": "_hp", "desc": "+10 maximales Leben pro Stufe"},
	"sammel": {"name": "Sammler", "icon": "berry", "desc": "+15 % Chance auf doppelte Ausbeute beim Sammeln pro Stufe"},
	"bau":    {"name": "Baumeister", "icon": "_build", "desc": "+8 % Chance, dass ein Bauteil nichts kostet, pro Stufe"},
	"trag":   {"name": "Tragkraft", "icon": "_bag", "desc": "+10 kg Tragkraft pro Stufe"},
}
## Erfahrung je Tätigkeit
const XP := {"tree": 6, "rock": 1, "gather": 1, "build": 5, "craft": 3, "goal": 20, "research": 15}

var world
var xp := 0
var level := 0
var points := 0
var lv := {}           # Fertigkeit → Stufe

func setup(w) -> void:
	world = w
	for k in SKILLS: lv[k] = 0

## Benötigte Gesamterfahrung für Stufe n (wächst langsam: 40, 100, 180, 280 …)
static func need(n: int) -> int: return 20 * n * (n + 1)

func gain(kind: String, amount := -1) -> void:
	if world.testwelt and String(kind) != "admin": return   # Testwelt: Stufen würden den Schaden verfälschen
	var a: int = amount if amount >= 0 else int(XP.get(kind, 1))
	if a <= 0: return
	xp += a
	while xp >= need(level + 1):
		level += 1; points += 1
		if world and world.ui:
			world.ui.banner(tr("Stufe %d erreicht") % level, tr("Ein Fertigkeitspunkt ist frei (Tab → Inventar)"), "_trophy")
		if world and world.sound: world.sound.ui("ok", 0.0)
	changed.emit()

func spend(k: String) -> bool:
	if points <= 0 or int(lv.get(k, 0)) >= MAX: return false
	lv[k] = int(lv[k]) + 1; points -= 1
	if k == "zaeh" and world: world.surv.hp = minf(world.surv.hp + 10.0, max_hp())
	changed.emit()
	return true

func get_lv(k: String) -> int: return int(lv.get(k, 0))

func max_hp() -> float: return 100.0 + 10.0 * get_lv("zaeh")
func dmg_mul() -> float: return 1.0 + 0.08 * get_lv("kampf")
func wood_bonus() -> int: return get_lv("holz")
func roll(k: String) -> bool:
	var p: float = {"stein": 0.2, "sammel": 0.15, "bau": 0.08}.get(k, 0.0) * get_lv(k)
	return p > 0.0 and randf() < p

func save_state() -> Dictionary: return {"xp": xp, "level": level, "points": points, "lv": lv}
func load_state(d: Dictionary) -> void:
	xp = int(d.get("xp", 0)); level = int(d.get("level", 0)); points = int(d.get("points", 0))
	var l: Dictionary = d.get("lv", {})
	for k in SKILLS: lv[k] = int(l.get(k, 0))

## Abschnitt im Inventar: Stufe, Fortschrittsbalken, Fertigkeiten mit „+“
func fill(box: VBoxContainer, ui) -> void:
	for c in box.get_children(): c.queue_free()
	var UT = load("res://scripts/ui_theme.gd")
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 14); box.add_child(top)
	top.add_child(ui.lbl(tr("Stufe %d") % level, 18, UT.GOLD))
	var pb := ProgressBar.new(); pb.custom_minimum_size = Vector2(260, 14); pb.show_percentage = false
	pb.min_value = need(level); pb.max_value = need(level + 1); pb.value = xp; pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pb)
	top.add_child(ui.lbl(tr("%d / %d EP") % [xp, need(level + 1)], 15, UT.TEXT_DIM))
	if points > 0: top.add_child(ui.badge(tr("1 Punkt frei") if points == 1 else tr("%d Punkte frei") % points, UT.GOLD))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 24); g.add_theme_constant_override("v_separation", 6); box.add_child(g)
	for k in SKILLS:
		var s: Dictionary = SKILLS[k]
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); h.custom_minimum_size.x = 490
		h.add_child(ui.icon_rect(String(s["icon"]), 26))
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pips := ""
		for i in MAX: pips += "●" if i < get_lv(k) else "○"
		v.add_child(ui.lbl(tr(String(s["name"])) + "  " + pips, 16))
		v.add_child(ui.lbl(tr(String(s["desc"])), 13, UT.TEXT_DIM))
		h.add_child(v)
		var b := Button.new(); b.text = "+"; b.custom_minimum_size = Vector2(60, 52) if (ui._touch_on() or ui._mobile()) else Vector2(44, 40)
		b.disabled = points <= 0 or get_lv(k) >= MAX
		b.pressed.connect(func():
			if spend(k):
				if world.sound: world.sound.ui("ok")
				fill(box, ui))
		h.add_child(b)
		g.add_child(h)
