extends SceneTree
## Ego-Hand ansehen: xvfb-run … godot --path . -s tools/vmview.gd -- out=/tmp/vm teile=sword,axe,ham schlag=0
func _initialize() -> void:
	var n := Node3D.new(); n.set_script(load("res://tools/vmview_node.gd")); root.add_child(n)
