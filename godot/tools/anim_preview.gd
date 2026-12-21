extends SceneTree
## Vorschau eigener pk-Clips: zwei Figuren auf einer Wiese, Bilder zu festen Zeiten.
## Aufruf: xvfb-run … godot --path . -s tools/anim_preview.gd -- out=/tmp/ap clip=td side=1
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var n := Node3D.new(); n.set_script(load("res://tools/anim_preview_node.gd")); n.set("args", args); root.add_child(n)
