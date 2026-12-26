extends SceneTree
# Fotos de revisión: cada modelo de una carpeta, de frente, de lado y de espaldas, en una sola imagen.
# Uso: godot --path . -s herramientas/revision3d.gd -- res://carpeta salida_dir
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var carpeta: String = args[0]
	var salida: String = args[1]
	var raiz := Node3D.new(); root.add_child(raiz)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("2a1450")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("e8e0ff"); env.ambient_light_energy = 0.8
	we.environment = env; raiz.add_child(we)
	var sol := DirectionalLight3D.new(); sol.rotation_degrees = Vector3(-35, 30, 0); sol.light_energy = 1.0; raiz.add_child(sol)
	var cam := Camera3D.new(); raiz.add_child(cam); cam.fov = 30
	cam.position = Vector3(0, 0.75, 2.6); cam.look_at(Vector3(0, 0.5, 0))
	var mat_v := StandardMaterial3D.new(); mat_v.vertex_color_use_as_albedo = true; mat_v.roughness = 1.0
	var d := DirAccess.open(carpeta)
	for f in d.get_files():
		if not f.ends_with(".glb"):
			continue
		var m: Node3D = (load(carpeta + "/" + f) as PackedScene).instantiate()
		raiz.add_child(m)
		for c in m.find_children("*", "MeshInstance3D", true, false):
			var mt = (c as MeshInstance3D).mesh.surface_get_material(0)
			if not (mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture):
				(c as MeshInstance3D).material_override = mat_v
		var tiras: Array = []
		for g in [0.0, 90.0, 180.0]:
			m.rotation_degrees.y = g
			await process_frame; await process_frame
			tiras.append(root.get_viewport().get_texture().get_image())
		var w: int = tiras[0].get_width(); var h: int = tiras[0].get_height()
		var hoja := Image.create(w * 3, h, false, tiras[0].get_format())
		for i in 3:
			hoja.blit_rect(tiras[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
		hoja.save_jpg(salida + "/" + f.get_basename() + ".jpg", 0.85)
		m.queue_free()
		await process_frame
	quit()
