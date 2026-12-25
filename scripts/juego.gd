extends Node3D
# Toc Toc · Fase 1: la Puerta 1 de Pasolandia en 3D.
# Todo se construye desde código: camino, regalos, aros, escenario, pies y marcador.

const LW := 1.7          # ancho de cada tira
const SP := 16.0         # velocidad: metros por segundo hacia la cámara
const LEAD := 2.2        # segundos que tarda un regalo en llegar desde el fondo
const COL2 := [Color("ff5fa8"), Color("34e0d0")]
const COL4 := [Color("ff5fa8"), Color("ffd23f"), Color("34e0d0"), Color("a98bff")]
const NOMBRES := {"intro": "¡A CALENTAR!", "calle": "CALLE DE LAS FAROLAS", "estribillo": "¡A TOPE!", "puente": "¡RESPIRA!", "final": "¡LA PUERTA!"}
# márgenes (segundos): 2 buenas, 1 normal y 2 malas
const NOTAS := [["¡PERFECTO!", 0.05, Color("ffd23f"), 100], ["¡GENIAL!", 0.09, Color("34e0d0"), 80], ["¡BIEN!", 0.14, Color("ffffff"), 55], ["¡CASI!", 0.19, Color("ff9f45"), 25], ["¡POR LOS PELOS!", 0.24, Color("ff5fa8"), 10]]

var datos := {}
var modo := "pies"
var L := 2
var notas: Array = []
var jugando := false
var acabado := false
var fallado := false
var pasos := 0
var combo := 0
var mejor := 0
var puntos := 0
var cuenta_notas := [0, 0, 0, 0, 0]
var seccion := -1
var ultimo_paso := [-9.0, -9.0, -9.0, -9.0]
var pulsado := [0.0, 0.0, 0.0, 0.0]

var musica: AudioStreamPlayer
var cam: Camera3D
var mundo: Node3D
var cielo: MeshInstance3D
var aros: Array = []
var rayos: Array = []
var chispas: Array = []
var pies: Array = []
var decorado: Array = []
var mat_camino: ShaderMaterial
var mat_suelo: ShaderMaterial
var hud: CanvasLayer
var ui: CanvasLayer
var lbl_titulo: Label
var lbl_pasos: Label
var lbl_pasos_txt: Label
var lbl_nota: Label
var lbl_cartel: Label
var barra: ProgressBar
var menu: Control
var fin: Control
var f_titulo: FontFile
var f_texto: FontFile
var captura := {}  # para las pruebas: modo y segundo en que hacer la foto

func _ready() -> void:
	f_titulo = load("res://fuentes/LilitaOne.ttf")
	f_texto = load("res://fuentes/Nunito.ttf")
	datos = JSON.parse_string(FileAccess.get_file_as_string("res://musica/pasolandia.json"))
	musica = AudioStreamPlayer.new()
	musica.stream = load("res://musica/pasolandia.ogg")
	add_child(musica)
	musica.finished.connect(_fin_cancion)
	_entorno()
	_hud()
	_menu()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captura="):
			var p: PackedStringArray = a.substr(10).split(":")
			captura = {"modo": p[0], "t": float(p[1]), "archivo": p[2]}
	if captura and captura.modo != "menu":
		empezar(captura.modo)
		musica.seek(captura.t - 1.0)

# ---------------------------------------------------------------- escena 3D
func _entorno() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b0d3a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9b6ff")
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("6a3196")
	env.fog_depth_begin = 26.0
	env.fog_depth_end = 58.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.03
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-55, 25, 0)
	sol.light_energy = 1.1
	sol.light_color = Color("fff0ff")
	add_child(sol)
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	# el cielo va pegado a la cámara, al fondo del todo
	cielo = MeshInstance3D.new()
	var q := QuadMesh.new()
	cielo.mesh = q
	var mc := StandardMaterial3D.new()
	mc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mc.albedo_texture = load("res://arte/cielo.jpg")
	mc.disable_fog = true
	mc.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cielo.material_override = mc
	cam.add_child(cielo)

func _montar_mundo() -> void:
	if mundo:
		mundo.queue_free()
	mundo = Node3D.new()
	add_child(mundo)
	aros.clear(); rayos.clear(); chispas.clear(); pies.clear(); decorado.clear()
	var w := L * LW
	var cols: Array = COL2 if L == 2 else COL4
	# suelo de adoquines a los lados (se mueve con la canción)
	mat_suelo = ShaderMaterial.new()
	mat_suelo.shader = _shader_suelo()
	mat_suelo.set_shader_parameter("tex", load("res://arte/camino.png"))
	var suelo := MeshInstance3D.new()
	var ps := PlaneMesh.new(); ps.size = Vector2(60, 120)
	suelo.mesh = ps; suelo.material_override = mat_suelo
	suelo.position = Vector3(0, -0.02, -50)
	mundo.add_child(suelo)
	# el camino
	mat_camino = ShaderMaterial.new()
	mat_camino.shader = _shader_camino()
	mat_camino.set_shader_parameter("tiras", float(L))
	var camino := MeshInstance3D.new()
	var pc := PlaneMesh.new(); pc.size = Vector2(w + 0.4, 120)
	camino.mesh = pc; camino.material_override = mat_camino
	camino.position = Vector3(0, 0.0, -50)
	mundo.add_child(camino)
	# bordes de neón
	for s in [-1, 1]:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.16, 0.14, 120)
		b.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("ff5fa8"); m.emission_enabled = true; m.emission = Color("ff5fa8"); m.emission_energy_multiplier = 2.5
		b.material_override = m
		b.position = Vector3(s * (w / 2 + 0.2), 0.07, -50)
		mundo.add_child(b)
	# aros, rayos de luz y chispas de cada tira
	for l in L:
		var x := -w / 2 + (l + 0.5) * LW
		var disco := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = LW * 0.4; cm.bottom_radius = LW * 0.4; cm.height = 0.02
		disco.mesh = cm
		var md := StandardMaterial3D.new(); md.albedo_color = Color(0.04, 0.02, 0.12, 0.6); md.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		disco.material_override = md; disco.position = Vector3(x, 0.02, 0)
		mundo.add_child(disco)
		var aro := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = LW * 0.36; tm.outer_radius = LW * 0.44
		aro.mesh = tm
		var ma := StandardMaterial3D.new(); ma.albedo_color = cols[l]; ma.emission_enabled = true; ma.emission = cols[l]; ma.emission_energy_multiplier = 1.6
		aro.material_override = ma; aro.position = Vector3(x, 0.05, 0); aro.scale = Vector3(1, 0.35, 1)
		mundo.add_child(aro); aros.append(aro)
		var rayo := MeshInstance3D.new()
		var rq := PlaneMesh.new(); rq.size = Vector2(LW * 0.9, 28)
		rayo.mesh = rq
		var mr := ShaderMaterial.new(); mr.shader = _shader_rayo(); mr.set_shader_parameter("color", cols[l]); mr.set_shader_parameter("fuerza", 0.0)
		rayo.material_override = mr; rayo.position = Vector3(x, 0.04, -14)
		mundo.add_child(rayo); rayos.append(rayo)
		var ch := CPUParticles3D.new()
		ch.emitting = false; ch.one_shot = true; ch.amount = 14; ch.lifetime = 0.7; ch.explosiveness = 1.0
		ch.direction = Vector3(0, 1, 0); ch.spread = 70; ch.initial_velocity_min = 3.0; ch.initial_velocity_max = 7.0
		ch.gravity = Vector3(0, -12, 0); ch.scale_amount_min = 0.12; ch.scale_amount_max = 0.28
		var pq := QuadMesh.new(); pq.size = Vector2(1, 1)
		var mp := StandardMaterial3D.new()
		mp.albedo_texture = load("res://arte/fx_brillo.png"); mp.albedo_color = cols[l].lightened(0.3)
		mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mp.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mp.vertex_color_use_as_albedo = true
		pq.material = mp
		ch.mesh = pq
		var grad := Gradient.new(); grad.set_color(0, Color(1, 1, 1, 1)); grad.set_color(1, Color(1, 1, 1, 0))
		ch.color_ramp = grad
		ch.position = Vector3(x, 0.3, 0)
		mundo.add_child(ch); chispas.append(ch)
	# Pinrel y Talón, abajo en primer plano (solo en pies)
	if L == 2:
		for l in 2:
			var s := _cartel("res://arte/" + ["tr_p", "tr_t"][l] + ".png", 1.35)
			s.position = Vector3(-w / 2 + (l + 0.5) * LW, 0.0, 2.7)
			mundo.add_child(s); pies.append(s)
	# escenario: farolas, bancos, casitas... a los dos lados, en filas que vienen hacia ti
	for i in 26:
		for lado in [-1, 1]:
			var n := randi() % 16
			var lejos := i % 2 == 1
			var s := _cartel("res://arte/s%d.png" % n, 2.6 if lejos else 1.9)
			s.position = Vector3(lado * (w / 2 + (4.6 if lejos else 1.9) + randf() * 0.6), 0, -i * 4.0 - randf() * 1.5)
			s.set_meta("lejos", lejos)
			mundo.add_child(s); decorado.append(s)
	# cosas del cielo que flotan
	for i in 6:
		var s := _cartel("res://arte/c%d.png" % (randi() % 16), 1.6)
		s.position = Vector3(randf_range(-9, 9), randf_range(6, 10), -30 - randf() * 20)
		s.set_meta("cielo", true)
		mundo.add_child(s); decorado.append(s)
	# los regalos
	for n in notas:
		var g := _regalo(cols[n.l])
		g.visible = false
		mundo.add_child(g)
		n["nodo"] = g

func _cartel(ruta: String, alto: float) -> Sprite3D:
	var s := Sprite3D.new()
	var t: Texture2D = load(ruta)
	s.texture = t
	s.pixel_size = alto / t.get_height()
	s.offset = Vector2(0, t.get_height() / 2.0)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s

func _regalo(c: Color) -> Node3D:
	var g := Node3D.new()
	var oro := StandardMaterial3D.new(); oro.albedo_color = Color("ffd23f"); oro.metallic = 0.6; oro.roughness = 0.3
	oro.emission_enabled = true; oro.emission = Color("6a4a00"); oro.emission_energy_multiplier = 0.6
	var caja := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.05, 0.82, 1.05); caja.mesh = bm
	var mc := StandardMaterial3D.new(); mc.albedo_color = c; mc.roughness = 0.35; mc.emission_enabled = true; mc.emission = c; mc.emission_energy_multiplier = 0.35
	caja.material_override = mc; g.add_child(caja)
	for sz in [Vector3(1.09, 0.84, 0.22), Vector3(0.22, 0.84, 1.09)]:
		var r := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = sz; r.mesh = rm; r.material_override = oro; g.add_child(r)
	for s in [-1, 1]:
		var lazo := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.09; tm.outer_radius = 0.19
		lazo.mesh = tm; lazo.material_override = oro
		lazo.position = Vector3(s * 0.14, 0.47, 0); lazo.rotation = Vector3(PI / 2, 0, s * 0.6)
		g.add_child(lazo)
	return g

func _shader_camino() -> Shader:
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded;
uniform float tiras = 2.0;
uniform float avance = 0.0;
void fragment(){
	float z = UV.y * 120.0 - avance;
	vec3 c = mix(vec3(0.08,0.035,0.2), vec3(0.13,0.06,0.3), step(0.5, fract(z / 9.0)));
	float linea = 1.0 - smoothstep(0.0, 0.12, abs(fract(z / 4.5) - 0.5) * 4.5);
	c += vec3(0.9,0.7,1.0) * linea * 0.12;
	float x = UV.x * tiras;
	float sep = 1.0 - smoothstep(0.0, 0.03, abs(fract(x + 0.5) - 0.5));
	if (x > 0.2 && x < tiras - 0.2) c += vec3(1.0) * sep * 0.22;
	ALBEDO = c;
}"""
	return s

func _shader_suelo() -> Shader:
	var s := Shader.new()
	s.code = """shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float avance = 0.0;
void fragment(){
	vec2 uv = vec2(UV.x * 10.0, UV.y * 20.0 - avance / 6.0);
	ALBEDO = texture(tex, uv).rgb * vec3(0.55, 0.45, 0.7);
	ROUGHNESS = 0.8;
}"""
	return s

func _shader_rayo() -> Shader:
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 color : source_color = vec4(1.0);
uniform float fuerza = 0.0;
void fragment(){
	ALBEDO = color.rgb;
	ALPHA = fuerza * pow(UV.y, 2.0) * 0.8;
}"""
	return s

# ---------------------------------------------------------------- marcador (2D encima)
func _lbl(tam: int, color := Color.WHITE, borde := 10) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = f_titulo; ls.font_size = tam; ls.font_color = color
	ls.outline_size = borde; ls.outline_color = Color("1b0d3a")
	ls.shadow_size = 0; ls.shadow_color = Color(0, 0, 0, 0.4); ls.shadow_offset = Vector2(0, 6)
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var raiz := Control.new(); raiz.set_anchors_preset(Control.PRESET_FULL_RECT); raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(raiz)
	lbl_titulo = _lbl(34)
	lbl_titulo.set_anchors_preset(Control.PRESET_TOP_WIDE); lbl_titulo.offset_top = 70; lbl_titulo.offset_bottom = 120
	lbl_titulo.text = "TOC TOC · PASOLANDIA"
	raiz.add_child(lbl_titulo)
	barra = ProgressBar.new()
	barra.set_anchors_preset(Control.PRESET_TOP_WIDE); barra.offset_top = 126; barra.offset_bottom = 140; barra.offset_left = 120; barra.offset_right = -120
	barra.show_percentage = false; barra.max_value = 1.0
	var fondo := StyleBoxFlat.new(); fondo.bg_color = Color(1, 1, 1, 0.2); fondo.set_corner_radius_all(8)
	var lleno := StyleBoxFlat.new(); lleno.bg_color = Color("ff5fa8"); lleno.set_corner_radius_all(8)
	barra.add_theme_stylebox_override("background", fondo); barra.add_theme_stylebox_override("fill", lleno)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(barra)
	lbl_cartel = _lbl(78, Color("ffd23f"), 16)
	lbl_cartel.set_anchors_preset(Control.PRESET_TOP_WIDE); lbl_cartel.offset_top = 230; lbl_cartel.offset_bottom = 420
	lbl_cartel.autowrap_mode = TextServer.AUTOWRAP_WORD; lbl_cartel.offset_left = 30; lbl_cartel.offset_right = -30
	lbl_cartel.pivot_offset = Vector2(330, 95)
	raiz.add_child(lbl_cartel)
	lbl_nota = _lbl(64, Color("ffd23f"), 14)
	lbl_nota.set_anchors_preset(Control.PRESET_CENTER); lbl_nota.offset_left = -340; lbl_nota.offset_right = 340; lbl_nota.offset_top = 40; lbl_nota.offset_bottom = 130
	lbl_nota.pivot_offset = Vector2(340, 45)
	raiz.add_child(lbl_nota)
	lbl_pasos = _lbl(96, Color.WHITE, 16)
	lbl_pasos.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); lbl_pasos.offset_left = -150; lbl_pasos.offset_right = 150; lbl_pasos.offset_top = -330; lbl_pasos.offset_bottom = -220
	lbl_pasos.pivot_offset = Vector2(150, 55)
	raiz.add_child(lbl_pasos)
	lbl_pasos_txt = _lbl(30, Color.WHITE, 8)
	lbl_pasos_txt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); lbl_pasos_txt.offset_left = -200; lbl_pasos_txt.offset_right = 200; lbl_pasos_txt.offset_top = -225; lbl_pasos_txt.offset_bottom = -185
	raiz.add_child(lbl_pasos_txt)
	hud.visible = false

# ---------------------------------------------------------------- menú y final
func _boton(txt: String, color: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(460, 120)
	b.add_theme_font_override("font", f_titulo)
	b.add_theme_font_size_override("font_size", 48)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color("1b0d3a"))
	b.add_theme_constant_override("outline_size", 10)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.darkened(0.15 if st == "pressed" else 0.0)
		sb.set_corner_radius_all(60); sb.border_color = Color("ffd23f"); sb.set_border_width_all(6)
		sb.shadow_color = Color(0.04, 0.02, 0.12, 0.9); sb.shadow_size = 0; sb.shadow_offset = Vector2(0, 8)
		sb.content_margin_top = 8
		b.add_theme_stylebox_override(st, sb)
	return b

func _menu() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	var fondo := TextureRect.new()
	fondo.texture = load("res://arte/fondo_carga.jpg")
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	menu.add_child(fondo)
	var t := _lbl(150, Color("ff5fa8"), 24)
	t.text = "TOC TOC"
	t.set_anchors_preset(Control.PRESET_TOP_WIDE); t.offset_top = 110; t.offset_bottom = 300
	menu.add_child(t)
	var sub := _lbl(40, Color.WHITE, 10)
	sub.text = "Puerta 1 · Pasolandia"
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE); sub.offset_top = 290; sub.offset_bottom = 350
	menu.add_child(sub)
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caja.offset_left = -230; caja.offset_right = 230; caja.offset_top = -470; caja.offset_bottom = -140
	caja.add_theme_constant_override("separation", 34)
	menu.add_child(caja)
	var bp := _boton("👣  CON LOS PIES", Color("ff5fa8"))
	bp.pressed.connect(func(): empezar("pies"))
	caja.add_child(bp)
	var bd := _boton("🎹  CON LOS DEDOS", Color("7a4fd6"))
	bd.pressed.connect(func(): empezar("dedos"))
	caja.add_child(bd)
	var nota := Label.new()
	nota.text = "Sube el volumen. Y nunca juegues mientras conduces."
	nota.add_theme_font_override("font", f_texto); nota.add_theme_font_size_override("font_size", 24)
	nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(nota)
	_buscar_version(caja)
	# pantalla final
	fin = Control.new()
	fin.set_anchors_preset(Control.PRESET_FULL_RECT)
	fin.visible = false
	ui.add_child(fin)

func _mostrar_fin(ganado: bool) -> void:
	for c in fin.get_children():
		c.queue_free()
	var fondo := TextureRect.new()
	fondo.texture = load("res://arte/fondo_puerta.jpg") if ganado else null
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fin.add_child(fondo)
	var oscuro := ColorRect.new(); oscuro.color = Color(0.1, 0.05, 0.22, 0.35 if ganado else 0.8)
	oscuro.set_anchors_preset(Control.PRESET_FULL_RECT); fin.add_child(oscuro)
	var t := _lbl(92, Color("ffd23f") if ganado else Color("ff4f5e"), 18)
	t.text = "¡PUERTA ABIERTA!" if ganado else "¡FALLO!"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.set_anchors_preset(Control.PRESET_TOP_WIDE); t.offset_top = 150; t.offset_bottom = 380; t.offset_left = 30; t.offset_right = -30
	fin.add_child(t)
	var r := _lbl(40, Color.WHITE, 10)
	var total: int = notas.size()
	r.text = ("%d pasos bailados" % pasos) if modo == "pies" else ("%d de %d notas · combo %d" % [pasos, total, mejor])
	r.set_anchors_preset(Control.PRESET_TOP_WIDE); r.offset_top = 390; r.offset_bottom = 450
	fin.add_child(r)
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caja.offset_left = -230; caja.offset_right = 230; caja.offset_top = -330; caja.offset_bottom = -110
	caja.add_theme_constant_override("separation", 26)
	fin.add_child(caja)
	var b1 := _boton("OTRA VEZ", Color("ff5fa8"))
	b1.pressed.connect(func(): empezar(modo))
	caja.add_child(b1)
	var b2 := _boton("MENÚ", Color("7a4fd6"))
	b2.pressed.connect(_volver_menu)
	caja.add_child(b2)
	fin.visible = true

func _volver_menu() -> void:
	fin.visible = false
	hud.get_child(0).visible = false
	menu.visible = true
	if mundo:
		mundo.visible = false

# al abrir, mira si hay una versión nueva en la página de descarga
const WEB := "https://victormoreno172-sys.github.io/toc-toc/"
func _buscar_version(caja: VBoxContainer) -> void:
	if captura:
		return
	var mia := 0
	var v = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	if v is Dictionary:
		mia = int(v.get("build", 0))
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, codigo, _h, cuerpo):
		if codigo != 200:
			return
		var w = JSON.parse_string(cuerpo.get_string_from_utf8())
		if w is Dictionary and int(w.get("build", 0)) > mia and mia > 0:
			var b := _boton("¡ACTUALIZAR!", Color("34a853"))
			b.pressed.connect(func(): OS.shell_open(WEB + "descargar/"))
			caja.add_child(b)
			caja.move_child(b, 0))
	http.request(WEB + "version.json?n=%d" % Time.get_ticks_msec())

# ---------------------------------------------------------------- partida
func empezar(m: String) -> void:
	modo = m
	L = 2 if modo == "pies" else 4
	notas.clear()
	for n in datos[modo]:
		notas.append({"t": float(n.t), "l": int(n.l), "hit": 0})
	pasos = 0; combo = 0; mejor = 0; puntos = 0; seccion = -1; fallado = false; acabado = false
	cuenta_notas = [0, 0, 0, 0, 0]
	_montar_mundo()
	mundo.visible = true
	menu.visible = false; fin.visible = false
	hud.visible = true; hud.get_child(0).visible = true
	lbl_pasos.text = "0"; lbl_pasos_txt.text = "PASOS" if modo == "pies" else "NOTAS"; lbl_nota.text = ""
	_cartel_grande("¡USA LOS PIES!" if modo == "pies" else "¡USA LOS DEDOS!")
	musica.volume_db = 0
	musica.play()
	jugando = true

func _ahora() -> float:
	return musica.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()

func _process(dt: float) -> void:
	_colocar_cielo()
	if not jugando:
		if captura and captura.modo == "menu" and Time.get_ticks_msec() > captura.t * 1000:
			get_viewport().get_texture().get_image().save_png(captura.archivo)
			get_tree().quit()
		return
	var t := _ahora()
	barra.value = clamp(t / float(datos.duracion), 0.0, 1.0)
	# carteles de cada parte de la canción
	var sc: Array = datos.secciones
	for i in sc.size():
		if t >= float(sc[i].t) and (i == sc.size() - 1 or t < float(sc[i + 1].t)) and i != seccion:
			seccion = i
			var nombre: String = sc[i].nombre
			if nombre == "cuenta":
				pass
			elif NOMBRES.has(nombre):
				_cartel_grande(NOMBRES[nombre])
	# cuenta atrás: toc, toc, toc, toc
	var B := 60.0 / float(datos.bpm)
	if t < 4 * B and t > 0:
		var k := int(t / B)
		if lbl_nota.text != "TOC" or lbl_nota.get_meta("k", -1) != k:
			lbl_nota.set_meta("k", k)
			_palabra("TOC", Color("ffd23f"))
	# notas
	if modo == "pies" and not fallado:
		for n in notas:
			if n.hit == 0 and t >= n.t:
				_acierto(n, 0.0)
	if modo == "dedos" and not fallado and captura:
		for n in notas:
			if n.hit == 0 and t >= n.t:
				_acierto(n, 0.0)
	if modo == "dedos" and not fallado:
		for n in notas:
			if n.hit == 0 and t - n.t > NOTAS[4][1]:
				_fallo()
				break
	_mover(t, dt, B)
	if captura and t >= captura.t:
		var img := get_viewport().get_texture().get_image()
		img.save_png(captura.archivo)
		get_tree().quit()

func _colocar_cielo() -> void:
	var d := 150.0
	var vp := get_viewport().get_visible_rect().size
	var alto := 2.0 * d * tan(deg_to_rad(cam.fov) / 2.0)
	var ancho := alto * vp.x / vp.y
	var tex: Texture2D = (cielo.material_override as StandardMaterial3D).albedo_texture
	var r := float(tex.get_height()) / tex.get_width()
	var w: float = max(ancho, alto / r)
	(cielo.mesh as QuadMesh).size = Vector2(w, w * r)
	cielo.position = Vector3(0, 0, -d)

func _mover(t: float, dt: float, B: float) -> void:
	var w := L * LW
	var mt := t - 4 * B
	var bp: float = fmod(max(mt, 0.0) / B, 1.0)
	var pulso := exp(-bp * 6.0) if mt > 0 else 0.0
	var nombre: String = datos.secciones[max(seccion, 0)].nombre
	# cámara: en el estribillo se mece, en el final también se inclina
	var meneo := 0.0
	var giro := 0.0
	if nombre in ["estribillo", "final"]:
		meneo = sin(mt * PI / (2 * B)) * 0.5
	if nombre == "final":
		giro = sin(mt * PI / (4 * B)) * 0.05
	var lejos := 1.0 if L == 2 else 1.95
	cam.position = Vector3(meneo, 3.5 * lejos, 6.4 * lejos)
	cam.look_at(Vector3(meneo * 0.4, 0, -9))
	cam.rotate_object_local(Vector3(0, 0, 1), giro)
	cam.fov = (60.0 if L == 2 else 62.0) - pulso * 1.2
	mat_camino.set_shader_parameter("avance", t * SP)
	mat_suelo.set_shader_parameter("avance", t * SP)
	# regalos
	for n in notas:
		var g: Node3D = n.nodo
		var z: float = -(n.t - t) * SP
		var ver: bool = n.hit == 0 and z > -LEAD * SP - 1 and z < 6
		g.visible = ver
		if ver:
			g.position = Vector3(-w / 2 + (n.l + 0.5) * LW, 0.45 + sin(t * 6 + n.t) * 0.04, z)
			g.rotation.y = sin(t * 2 + n.t * 3) * 0.35
	# aros, rayos y pies
	for l in L:
		pulsado[l] = max(0.0, pulsado[l] - dt * 4.0)
		var k: float = pulsado[l]
		aros[l].scale = Vector3(1 + 0.16 * k + 0.05 * pulso, 0.35, 1 + 0.16 * k + 0.05 * pulso)
		(rayos[l].material_override as ShaderMaterial).set_shader_parameter("fuerza", k)
	for l in pies.size():
		var s: Sprite3D = pies[l]
		var salto := 0.0
		var desde: float = t - ultimo_paso[l]
		if desde < B * 0.5:
			salto = sin(desde / (B * 0.5) * PI) * 0.32
		var k2: float = pulsado[l]
		s.position.y = 0.0 + salto
		s.scale = Vector3(1 + k2 * 0.1, 1 - k2 * 0.12, 1)
	# escenario: avanza y vuelve al fondo
	for s in decorado:
		if s.has_meta("cielo"):
			s.position.x += dt * 0.6
			if s.position.x > 10: s.position.x = -10
			continue
		s.position.z += dt * SP
		if s.position.z > 7:
			s.position.z -= 104
	# marcador: el número late con cada paso
	lbl_pasos.scale = lbl_pasos.scale.lerp(Vector2.ONE, dt * 10)
	lbl_nota.scale = lbl_nota.scale.lerp(Vector2.ONE, dt * 12)
	lbl_cartel.scale = lbl_cartel.scale.lerp(Vector2.ONE, dt * 8)
	var vida: float = Time.get_ticks_msec() / 1000.0 - float(lbl_cartel.get_meta("t", -9.0))
	lbl_cartel.modulate.a = clamp(2.0 - vida, 0.0, 1.0)
	var vn: float = Time.get_ticks_msec() / 1000.0 - float(lbl_nota.get_meta("t", -9.0))
	lbl_nota.modulate.a = clamp((0.6 - vn) / 0.2, 0.0, 1.0)

func _cartel_grande(txt: String) -> void:
	lbl_cartel.text = txt
	lbl_cartel.scale = Vector2(1.4, 1.4)
	lbl_cartel.set_meta("t", Time.get_ticks_msec() / 1000.0)

func _palabra(txt: String, c: Color) -> void:
	lbl_nota.text = txt
	lbl_nota.label_settings.font_color = c
	lbl_nota.scale = Vector2(1.45, 1.45)
	lbl_nota.set_meta("t", Time.get_ticks_msec() / 1000.0)

func _acierto(n: Dictionary, d: float) -> void:
	n.hit = 1
	var gi := 4
	for i in NOTAS.size():
		if abs(d) <= NOTAS[i][1]:
			gi = i
			break
	cuenta_notas[gi] += 1
	pasos += 1
	if gi >= 3:
		combo = 0
	else:
		combo += 1
	mejor = max(mejor, combo)
	puntos += NOTAS[gi][3]
	lbl_pasos.text = str(pasos)
	lbl_pasos.scale = Vector2(1.25, 1.25)
	lbl_pasos_txt.text = ("PASOS" if modo == "pies" else "NOTAS") + ("  ·  COMBO %d" % combo if combo > 4 else "")
	_palabra(NOTAS[gi][0], NOTAS[gi][2])
	pulsado[n.l] = 1.0
	ultimo_paso[n.l] = n.t
	var ch: CPUParticles3D = chispas[n.l]
	ch.restart()
	ch.emitting = true

func _fallo() -> void:
	fallado = true
	jugando = false
	var tw := create_tween()
	tw.tween_property(musica, "volume_db", -40.0, 0.4)
	tw.tween_callback(musica.stop)
	_palabra("¡FALLO!", Color("ff4f5e"))
	await get_tree().create_timer(1.2).timeout
	_mostrar_fin(false)

func _fin_cancion() -> void:
	if not jugando:
		return
	jugando = false
	_mostrar_fin(true)

# ---------------------------------------------------------------- toques (modo dedos)
func _input(ev: InputEvent) -> void:
	if not jugando or modo != "dedos":
		return
	if ev is InputEventScreenTouch and ev.pressed:
		_tocar(_tira_en(ev.position.x))
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var teclas := {KEY_D: 0, KEY_F: 1, KEY_J: 2, KEY_K: 3}
		if teclas.has(ev.keycode):
			_tocar(teclas[ev.keycode])

func _tira_en(x: float) -> int:
	var w := L * LW
	for l in L:
		var borde := cam.unproject_position(Vector3(-w / 2 + (l + 1) * LW, 0, 0)).x
		if x < borde:
			return l
	return L - 1

func _tocar(l: int) -> void:
	pulsado[l] = 1.0
	var t := _ahora()
	var mejor_n = null
	for n in notas:
		if n.hit != 0 or n.l != l:
			continue
		var d: float = abs(n.t - t)
		if d <= NOTAS[4][1] and (mejor_n == null or d < abs(mejor_n.t - t)):
			mejor_n = n
	if mejor_n != null:
		_acierto(mejor_n, mejor_n.t - t)
