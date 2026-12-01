extends SceneTree
func _init():
	var t: Theme = load("res://scripts/ui_theme.gd").build()
	print("THEME ", ResourceSaver.save(t, "res://assets/ui/theme.tres"))
	quit()
