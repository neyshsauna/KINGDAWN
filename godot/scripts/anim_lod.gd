extends RefCounted
## Animations-LOD: Figuren außer Sicht pausieren, ferne seltener aktualisieren.
## Spart CPU (Knochen-Berechnung), vor allem im Web/auf dem iPhone, wo Skript und Animation einen Kern teilen.
## Nah (< 40 m) jedes Bild, mittel (< 90 m) jedes 2., fern jedes 4. Bild mit aufgesammelter Zeit (Bewegung bleibt gleich schnell).

const NEAR := 40.0
const MID := 90.0

static func apply(n: Node3D, d: float, dt: float) -> void:
	var aps: Array = n.get_meta("_aps", [])
	var fr := Engine.get_process_frames()
	if (aps.is_empty() and fr % 30 == 0) or (not aps.is_empty() and not is_instance_valid(aps[0])):
		aps = n.find_children("*", "AnimationPlayer", true, false)   # Modelle werden teils erst später geladen/getauscht
		n.set_meta("_aps", aps)
	if aps.is_empty(): return
	var step := 0
	if not n.visible: step = -1
	elif d >= MID: step = 4
	elif d >= NEAR: step = 2
	for ap in aps:
		if not is_instance_valid(ap): continue
		var a := ap as AnimationPlayer
		if step == 0:
			if a.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
				var acc: float = a.get_meta("_acc", 0.0)
				if acc > 0.0: a.advance(acc)                         # Rückstand aufholen, dann normal weiter
				a.set_meta("_acc", 0.0)
				a.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			continue
		if a.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			a.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if step < 0: continue                                          # unsichtbar: pausiert
		var acc2: float = minf(a.get_meta("_acc", 0.0) + dt, 0.5)
		if (fr + n.get_instance_id()) % step == 0:
			a.advance(acc2); acc2 = 0.0
		a.set_meta("_acc", acc2)
