extends SceneTree
## Einzelteile ansehen: xvfb-run … godot --path . -s tools/propview.gd -- out=/tmp/pv teile=bedroll,tent,tripod
func _initialize() -> void:
	var n := Node3D.new(); n.set_script(load("res://tools/propview_node.gd")); root.add_child(n)
