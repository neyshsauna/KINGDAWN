extends SceneTree
## Kleidung ansehen: xvfb-run … godot --path . -s tools/wearview.gd -- out=/tmp/wv figuren=Hunter,Knight_01 sets=arm,arm2,hatcoatboot
func _initialize() -> void:
	var n := Node3D.new(); n.set_script(load("res://tools/wearview_node.gd")); root.add_child(n)
