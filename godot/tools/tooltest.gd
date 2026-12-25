extends SceneTree
## Aufruf: xvfb-run … godot --path . -s tools/tooltest.gd -- out=/tmp/tt
func _initialize() -> void:
	var n := Node3D.new(); n.set_script(load("res://tools/tooltest_node.gd")); root.add_child(n)
