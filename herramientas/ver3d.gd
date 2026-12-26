extends SceneTree
# Escaparate de modelos: los pone en fila, girados a tres cuartos, y saca una foto.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var salida: String = args[0]
	var nombres: PackedStringArray = args[1].split(",")
	var giro := float(args[2]) if args.size() > 2 else 35.0
	var raiz := Node3D.new()
	root.add_child(raiz)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("2a1450")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("d8c8ff"); env.ambient_light_energy = 0.7
	we.environment = env; raiz.add_child(we)
	var sol := DirectionalLight3D.new(); sol.rotation_degrees = Vector3(-40, 40, 0); sol.light_energy = 1.1; raiz.add_child(sol)
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 1.0
	var x := -float(nombres.size() - 1) * 0.65
	for n in nombres:
		var esc: PackedScene = load("res://modelos/%s.glb" % n)
		var m := esc.instantiate()
		raiz.add_child(m)
		if not n.begins_with("f_"):
			for c in m.find_children("*", "MeshInstance3D", true, false):
				(c as MeshInstance3D).material_override = mat
		m.position = Vector3(x, 0, 0); m.rotation_degrees.y = giro
		x += 1.3
	var cam := Camera3D.new(); raiz.add_child(cam)
	cam.position = Vector3(0, 0.9, float(nombres.size()) * 0.95); cam.look_at(Vector3(0, 0.5, 0)); cam.fov = 38
	await process_frame; await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png(salida)
	quit()
