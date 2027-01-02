extends SceneTree
## Alle Waffen in der Ego-Sicht, echte Spielerklasse: je Waffe Ruhe und fünf Phasen des Schlags bzw. Schusses.
## godot --path . -s tools/voxel/egobogen.gd -- <ausgabe.png> [Waffen] [Hieb 0–2]
class Welt extends Node3D:
	var surv := Sv.new(); var opt_shake := true; var combat_t := 1.0; var clock := 0.0; var ride = null; var laufbahn = null; var realm = null; var settlers = null; var player_dead := false
class Sv extends Node:
	var k := "shield"
	func shield_k() -> String: return k
	func coat_on() -> bool: return false
	func arm_e() -> String: return ""
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var wf: Array = Array((a[1] if a.size() > 1 else "hand,sword,gsword,axe,spear,club,whammer,bow,xbow,musket").split(",")); var hn := int(a[2]) if a.size() > 2 else 0
	var w := Welt.new(); root.add_child(w)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.62, 0.5, 0.3); g.material_override = gm; w.add_child(g)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.7, 0); sun.light_color = Color(1, 0.94, 0.84); w.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.6, 0.76, 0.92); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.72, 0.76, 0.86); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_ACES; we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); cam.fov = 70; w.add_child(cam); cam.current = true
	var P = load("res://scripts/player.gd").new(); P.process_mode = Node.PROCESS_MODE_DISABLED; w.add_child(P)
	P.setup(cam, {"male": true, "k_frisur": "kurz", "k_haut": 1, "k_kleid": 3, "hair_color": "schwarz", "name": "A"}); P.first_person = true; P.visible = false
	cam.position = Vector3(0, 1.62, 0); cam.rotation.x = -0.05
	var bilder := []
	for k in wf:
		P.set_tool(k); P._shield_k = P.sh_ok(); P._vm_build()
		for i in 6:
			P.atk_t = -1.0; P.shot_age = 9.0; P.hieb_n = hn
			if i > 0:
				if k in P.RANGED: P.shot_age = [0.0, 0.04, 0.2, 0.42, 0.6, 0.75][i]
				else:
					P.atk_k = k; P.atk_w = P.WPN[k]; var h: float = float(P.atk_w[3]) / float(P.atk_w[4]); P._hieb_von = P.EgoKampf.lage(P.EgoKampf.RUHEN.get(P._vm_art, P.EgoKampf.RUHE))
					P.atk_t = float(P.atk_w[4]) * [0.0, h * 0.5, h * 0.8, h, h + 0.08, h + 0.25][i]
			for z in 3: P._vm_tick(0.3, 0.0)
			for z in 3: await process_frame
			await RenderingServer.frame_post_draw; bilder.append(root.get_viewport().get_texture().get_image())
	var bw: int = bilder[0].get_width(); var bh: int = bilder[0].get_height(); var o := Image.create(bw * 6, bh * wf.size(), false, Image.FORMAT_RGB8)
	for i in bilder.size(): bilder[i].convert(Image.FORMAT_RGB8); o.blit_rect(bilder[i], Rect2i(0, 0, bw, bh), Vector2i((i % 6) * bw, int(i / 6.0) * bh))
	o.save_png(a[0]); quit()
