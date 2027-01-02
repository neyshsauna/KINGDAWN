extends Node
## Schleichen & Entdecken (wie GTA / Assassin's Creed)
## Menschliche Gegner (Banditen, Soldaten, Ritter, Nordmänner, Skelette, Goblins) sehen dich nur in ihrem Sichtkegel
## und nur ohne Hindernis dazwischen. Sie hören dich rennen. Wer dich bemerkt, wird erst misstrauisch (?) und sucht,
## dann schlägt er Alarm (!) und ruft seine Leute. Von hinten schaltest du Ahnungslose mit dem Jagdmesser leise aus.

var world
var sneak := false          # Spieler schleicht (C · Touch-Knopf · Controller L3)
var busy := false           # leises Ausschalten läuft
var noise := 0.0            # Lärm durch Kampf: Radius in Metern, klingt ab
var _hud: Label
var _hud_t := 0.0
var _tip_done := false

const FOV_DOT := 0.5        # Sichtkegel ±60°
const SIDE_DOT := -0.1      # Augenwinkel bis ±95°, aber nur auf kurze Entfernung

func setup(w) -> void:
	world = w
	var cl := CanvasLayer.new(); cl.layer = 5; add_child(cl)
	_hud = Label.new(); _hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.size = Vector2(360, 30)
	_hud.add_theme_font_size_override("font_size", 20)
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); _hud.add_theme_constant_override("outline_size", 6)
	_hud.visible = false; cl.add_child(_hud)

func humanoid(c) -> bool:
	return c.spec.has("role") or c.spec.has("pk")

func toggle() -> void:
	sneak = not sneak
	if sneak: load("res://scripts/pk_anim.gd").install(world.player.model)
	if sneak and not _tip_done:
		_tip_done = true
		world.toast("🤫 Schleichen: leiser und schwerer zu sehen. Gegner sehen nur nach vorn – von hinten schaltest du sie mit dem Jagdmesser leise aus.")

func make_noise(r: float) -> void: noise = maxf(noise, r)

# ---------------- Sehen und Hören ----------------
## Sichtweite eines Wächters: Tag voll, Nacht halb (mit Fackel in der Hand fast voll), schleichend 55 %
func vis_range(base: float) -> float:
	var r := base
	if not world.is_day(): r *= 0.9 if world.surv.equipped() == "torch" else 0.5
	if sneak: r *= 0.55
	return r

## Freie Sicht zwischen zwei Punkten (Gelände, Häuser, Mauern, Felsen blockieren)
func los(a: Vector3, b: Vector3, ex: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | 2)
	q.exclude = ex
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Sieht ein Auge (Position, Blickrichtung, Reichweite) den Spieler? 0 = nein, sonst 0,3–1 (näher = deutlicher)
func sees_player(eye: Vector3, fwd: Vector3, rng: float, ex: Array[RID]) -> float:
	var p: Vector3 = world.player.global_position + Vector3(0, 0.9 if sneak else 1.35, 0)
	var to := Vector3(p.x - eye.x, 0, p.z - eye.z)
	var d := to.length()
	if d < (0.7 if sneak else 2.2): return 1.0   # direkt daneben spürt man jeden (schleichend erst beim Anstoßen)
	if d > rng: return 0.0
	var dot := fwd.dot(to / maxf(d, 0.01))
	if dot < SIDE_DOT or (dot < FOV_DOT and d > rng * 0.35): return 0.0
	ex.append(world.player.get_rid())
	if not los(eye, p, ex): return 0.0
	return clampf(1.0 - d / rng * 0.7, 0.3, 1.0)

## Hört er dich? Rennen 10 m, Sprinten 15 m, Gehen 5 m, Schleichen nichts; Kampflärm extra
func hears(d: float) -> bool:
	var v: Vector3 = world.player.velocity
	var hs := Vector2(v.x, v.z).length()
	var r := 0.0
	if not sneak and hs > 0.5: r = 5.0 if hs < 2.6 else (10.0 if hs < 5.6 else 15.0)
	return d < maxf(r, noise)

# ---------------- Wahrnehmung eines Gegners ----------------
## Wird von creature._hostile für menschliche Gegner aufgerufen. Gibt true zurück, wenn er dich angreift.
func update(c, dt: float, dpl: float) -> bool:
	if c.aggro: c.aware = 1.2
	c._st_t -= dt
	if c._st_t <= 0.0:   # Sichtstrahl nur ~7× pro Sekunde
		c._st_t = 0.15 + randf() * 0.05
		var eye: Vector3 = c.position + Vector3(0, float(c.spec.get("height", 1.8)) * 0.9, 0)
		var base: float = float(c.spec.get("aggro_r", 14.0)) * 1.7
		c._st_vis = sees_player(eye, Vector3(sin(c.yaw), 0, cos(c.yaw)), vis_range(base), [] as Array[RID]) if not world.player_dead else 0.0
	var pp: Vector3 = world.player.global_position
	if c._st_vis > 0.0:
		c.aware += dt * (0.5 + 2.4 * c._st_vis) * (0.6 if sneak else 1.0)
		c.last_seen = pp; c._lost_t = 0.0
	elif hears(dpl):
		c.aware = maxf(c.aware, 0.55); c.last_seen = pp
	else:
		c._lost_t += dt
		if c.aware >= 1.0 and c._lost_t < 8.0: pass   # eben noch gesehen: sucht weiter am letzten Ort
		else: c.aware -= dt * 0.15
	c.aware = clampf(c.aware, 0.0, 1.2)
	if c.aware >= 1.0 and not c.alert:
		c.alert = true
		_shout(c)
	elif c.aware < 0.6 and c.alert:
		c.alert = false; c.aggro = false
	_icon(c)
	return c.alert

## Alarm: Gefährten in 18 m werden sofort aufmerksam
func _shout(c) -> void:
	world.sound.play("swing", c.position + Vector3(0, 1.6, 0), -4.0, 0.6)
	for o in world.creatures.list:
		if o == c or not is_instance_valid(o) or not o.alive() or not humanoid(o) or o.spec.get("ai", "") != "hostile" or world.creatures._kam(o): continue
		if o.position.distance_to(c.position) < 18.0:
			o.aware = maxf(o.aware, 1.0); o.alert = true; o.last_seen = c.last_seen
			_icon(o)

## ? (gelb, wächst mit dem Verdacht) oder ! (rot) über dem Kopf
func _icon(c) -> void:
	var l: Label3D = c.get_meta("st_icon") if c.has_meta("st_icon") else null
	if c.aware < 0.08 or not c.alive():
		if l: l.queue_free(); c.remove_meta("st_icon")
		return
	if l == null:
		l = Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = false
		l.font_size = 120; l.pixel_size = 0.0028; l.outline_size = 22; l.outline_modulate = Color(0, 0, 0, 0.8)
		l.font = load("res://scripts/ui_theme.gd").font_bold()
		l.position = Vector3(0, float(c.spec.get("height", 1.8)) + 0.55, 0)
		c.add_child(l); c.set_meta("st_icon", l)
	if c.alert:
		l.text = "!"; l.modulate = Color(1.0, 0.25, 0.2, clampf((c.position.distance_to(world.player.global_position) - 2.0) / 3.0, 0.0, 1.0)); l.scale = Vector3.ONE * 1.15
	else:
		l.text = "?"; l.modulate = Color(1.0, 0.85, 0.25, 0.45 + 0.55 * minf(c.aware, 1.0)); l.scale = Vector3.ONE * (0.6 + 0.5 * minf(c.aware, 1.0))

# ---------------- Anzeige oben ----------------
func _process(dt: float) -> void:
	noise = maxf(0.0, noise - dt * 12.0)
	_hud_t -= dt
	if _hud_t > 0.0: return
	_hud_t = 0.2
	var st := 0
	for c in world.creatures.list:
		if not is_instance_valid(c) or c.get("aware") == null or c.aware < 0.08: continue
		if c.position.distance_to(world.player.global_position) > 60.0: continue
		st = maxi(st, 2 if c.alert else 1)
	_hud.visible = (sneak or st > 0) and not (st == 2 and world.combat_t > 0.0) and world.ui.visible and not world.ui.open
	var pb: Control = world.ui.prompt_box; _hud.position = Vector2((_hud.get_viewport_rect().size.x - 360.0) * 0.5, pb.position.y - 44.0)   # über Herzen, Waffenname und Aufforderung
	_hud.text = ["Schleichen · unentdeckt", "? Verdächtig – sie suchen dich", "! Entdeckt!"][st] if sneak or st > 0 else ""
	_hud.add_theme_color_override("font_color", [Color(0.75, 0.95, 0.8), Color(1, 0.85, 0.3), Color(1, 0.35, 0.3)][st])

# ---------------- Leise ausschalten ----------------
## Ahnungsloser menschlicher Gegner direkt vor dir, du stehst hinter ihm
func takedown_target():
	if busy or world.player_dead: return null
	var pp: Vector3 = world.player.global_position
	var best = null; var bd := 1.9
	for c in world.creatures.list:
		if not is_instance_valid(c) or not c.alive() or not humanoid(c) or c.spec.get("ai", "") != "hostile": continue
		if float(c.spec.get("hp", 100)) > 220.0 or c.get("alert") == true or c.raid or world.creatures._kam(c): continue   # Bosse und Alarmierte nicht
		var to := Vector3(pp.x - c.position.x, 0, pp.z - c.position.z)
		var d := to.length()
		if d > bd or absf(pp.y - c.position.y) > 1.2: continue
		if Vector3(sin(c.yaw), 0, cos(c.yaw)).dot(to / maxf(d, 0.01)) > -0.25: continue   # nicht hinter ihm
		best = c; bd = d
	return best

func takedown(c) -> void:
	if not world.surv.owns("knife"):
		world.toast("Zum leisen Ausschalten brauchst du ein Jagdmesser (Herstellen).")
		return
	busy = true
	var p = world.player
	var PA = load("res://scripts/pk_anim.gd")
	PA.install(p.model)
	if c.human: PA.install(c.human)   # erst beim Gebrauch erzeugen (spart Ladezeit auf dem Handy)
	var paired: bool = PA.has_clips(p.model) and c.human != null and PA.has_clips(c.human)
	var prev_tool: String = world.surv.equipped()
	c.set_meta("td", true); c.speed = 0.0
	var fwd := Vector3(sin(c.yaw), 0, cos(c.yaw))
	var left := Vector3(cos(c.yaw), 0, -sin(c.yaw))
	var spot: Vector3 = c.position - fwd * 0.32 - left * 0.14   # dicht hinter ihm, Messerhand außen
	spot.y = world.h(spot.x, spot.z) + 0.05
	p.cine_t = 2.6
	p.set_tool("knife")
	if p._tool_node: p._tool_node.rotate_object_local(Vector3.RIGHT, -PI / 2)   # Klinge nach oben: Stich von oben über die Schulter
	p.model_yaw = c.yaw + PI; p.model.rotation.y = c.yaw   # schaut in dieselbe Richtung wie das Opfer
	# Kamera: von der Messerseite (rechts vom Spieler), leicht von hinten, beide Figuren mittig
	var mid: Vector3 = (c.position + spot) * 0.5
	var eye_dir: Vector3 = (-left * 0.8 + fwd * 0.6).normalized()   # vorn rechts: Gesicht des Opfers, Messer über seiner Schulter
	p.cine_at = mid + Vector3(0, 0.62, 0)
	var ex: Array[RID] = [p.get_rid()]
	# freie Sicht suchen (Bäume, Felsen): erst seitlich auf Augenhöhe, dann näher, dann höher, zuletzt die andere Seite
	var found := false
	for hd in [[0.42, 3.6], [0.42, 2.7], [1.4, 3.0], [2.4, 2.8]]:
		for cand in [eye_dir, (-left + fwd * 0.25).normalized(), (-left - fwd * 0.35).normalized(), (-left * 0.6 + fwd * 0.8).normalized(), (left * 0.8 + fwd * 0.6).normalized()]:   # Messerseite zuerst
			var e: Vector3 = p.cine_at + (cand as Vector3) * float(hd[1]) + Vector3(0, float(hd[0]), 0)
			e.y = maxf(e.y, world.h(e.x, e.z) + 0.4)
			var pts := [p.cine_at, c.position + Vector3(0, 1.0, 0), spot + Vector3(0, 1.0, 0), c.position + fwd * 0.9 + Vector3(0, 0.3, 0),
				p.cine_at + (p.cine_at - e).cross(Vector3.UP).normalized() * 0.7]   # beide Figuren, Liegestelle, Bildrand
			if pts.all(func(q): return los(e, q, ex)):
				p.cine_eye = e; found = true; break
		if found: break
	if not found: p.cine_eye = p.cine_at + eye_dir * 1.8 + Vector3(0, 2.2, 0)   # notfalls steil von oben
	p.cine_cam = true
	var tw := create_tween()
	tw.tween_property(p, "global_position", spot, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		p.model.cur = ""
		if paired:
			p.model.play("TD_Attack", 0.06, 1.0)
			c.human.cur = ""; c.human.play("TD_Victim", 0.08, 1.0)
		else:
			p.model.play("Melee_Hook", 0.08, 0.9); c._play("hit", 0.05, 0.7, true)
		world.sound.play("cloth", c.position + Vector3(0, 1.4, 0), -2.0, 0.8))
	tw.tween_interval(0.46)
	tw.tween_callback(func():   # Stich: kurz Zeitlupe
		Engine.time_scale = 0.45
		world.sound.play("swing", c.position + Vector3(0, 1.3, 0), -8.0, 0.7)
		world.sound.play("hit", c.position + Vector3(0, 1.2, 0), -14.0, 0.8))
	tw.tween_interval(0.12)
	tw.tween_callback(func(): Engine.time_scale = 1.0)
	tw.tween_interval(0.55)
	tw.tween_callback(func():
		c.remove_meta("td")
		c.quiet_death = true
		c.die(p)
		if not paired: _collapse(c))
	tw.tween_interval(1.0)
	tw.tween_callback(func():
		world.sound.play("cloth", c.position, -6.0, 0.6)   # schlägt auf
		p.model.cur = ""; p.model.play("Sneak_Idle", 0.3)
		p.cine_t = 0.0; p.cine_cam = false; p.cine_eye = Vector3.INF; busy = false
		p.yaw = c.yaw + PI; p.pitch = -0.25   # danach normale Kamera hinter dir
		if p._tool_node: p._tool_node.rotate_object_local(Vector3.RIGHT, PI / 2)
		if prev_tool != "knife": p.set_tool(prev_tool)
		world.surv.wear("knife")
		if world.has_method("add_xp"): world.add_xp(6)
		_witnesses(c.position))

## Ersatz für Figuren ohne eigene Clips (andere Skelette): Pose einfrieren, in die Knie, nach vorn auf den Boden
func _collapse(c) -> void:
	var vm: Node3D = c.model
	if vm == null: return
	if c.human and c.human.anim: c.human.anim.play("hit", 0.05, 0.25); c.human.cur = "hit"
	var tw := create_tween()
	tw.tween_property(vm, "position:y", vm.position.y - 0.28, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(vm, "rotation:x", 0.3, 0.32)
	tw.tween_interval(0.12)
	tw.tween_property(vm, "rotation:x", 1.42, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(vm, "position:y", vm.position.y - 0.12, 0.42)
	tw.tween_callback(func():
		if c.human and c.human.anim: c.human.anim.pause()
		world.sound.play("cloth", c.position, -6.0, 0.6))

## Wer das Ausschalten sieht, wird misstrauisch und sieht nach
func _witnesses(at: Vector3) -> void:
	for o in world.creatures.list:
		if not is_instance_valid(o) or not o.alive() or not humanoid(o) or o.get("aware") == null: continue
		var d: float = o.position.distance_to(at)
		if d > 14.0: continue
		var eye: Vector3 = o.position + Vector3(0, 1.6, 0)
		var to: Vector3 = at - o.position; to.y = 0
		if Vector3(sin(o.yaw), 0, cos(o.yaw)).dot(to.normalized()) < FOV_DOT: continue
		if not los(eye, at + Vector3(0, 0.8, 0), [world.player.get_rid()] as Array[RID]): continue
		o.aware = maxf(o.aware, 0.85); o.last_seen = at
		_icon(o)
