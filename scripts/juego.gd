extends Node3D
signal terminado(ganado: bool, info: Dictionary)
# Toc Toc · la partida en 3D: carretera, baldosas y luces hechas por código; decorado y personajes
# con los dibujos de Nano Banana (recortados en pixel/) mirando siempre a la cámara.
# Cada canción tiene 2 escenarios: el segundo entra en la parte «final».

const LW := 1.7          # ancho de cada tira
const SP := 16.0         # metros por segundo hacia la cámara (Difícil va más rápido)
var vel := SP
var desfase := 0.0       # ajuste automático del ritmo (segundos), aprendido de los toques
var dedos_en := {}       # dedo -> tira donde está apoyado (para mantener y deslizar)
const LEAD := 2.2        # segundos que tarda una baldosa en llegar desde el fondo
const LARGO := 230.0     # largo del tramo de escenario que se repite (llega casi al horizonte)
const COL2 := [Color("ff5fa8"), Color("34e0d0")]
const COL4 := [Color("ff5fa8"), Color("ffd23f"), Color("34e0d0"), Color("a98bff")]
const TEX2 := ["losa_rosa", "losa_cian"]
const TEX4 := ["losa_rosa", "losa_amarilla", "losa_cian", "losa_lila"]
const NOMBRES := {"intro": "¡A CALENTAR!", "calle": "CALLE NEÓN", "estribillo": "¡A TOPE!", "puente": "¡RESPIRA!", "final": "¡A LA LUNA!"}
# márgenes (segundos): 2 buenas, 1 normal y 2 malas
const NOTAS := [["¡PERFECTO!", 0.05, Color("ffd23f"), 100], ["¡GENIAL!", 0.09, Color("34e0d0"), 80], ["¡BIEN!", 0.14, Color("ffffff"), 55], ["¡CASI!", 0.19, Color("ff9f45"), 25], ["¡POR LOS PELOS!", 0.24, Color("ff5fa8"), 10]]

var datos := {}
var modo := "pies"
var L := 2
var notas: Array = []

# Modo dedos: energía, XP y FURIA (al estilo de Guitar Hero). Todas las cifras, aquí.
const E_FALLO := 0.2      # energía que quita una nota que se escapa (5 seguidas = fin)
const E_BUENA := 0.02     # energía que devuelve una nota buena
const COMBO_PASO := 10    # cada 10 buenas seguidas sube el multiplicador...
const MULTI_MAX := 4      # ...hasta x4
const FURIA_NOTAS := 40   # notas buenas (no hace falta que sean seguidas) para llenar la FURIA
const FURIA_PULSOS := 16  # 4 compases
const XP_ESTRELLAS := [1.2, 2.8]  # 2 y 3 estrellas: XP como múltiplo de los puntos base de la canción
var energia := 1.0
var xp := 0
var carga := 0
var furia_fin := -1.0     # segundo de la canción en que se acaba la FURIA (-1 = apagada)
var ultimo_fallo := -9.0
var hud_dedos: Control
var barra_e: ProgressBar
var barra_m: ProgressBar
var barra_f: ProgressBar
var lbl_multi: Label
var lbl_furia: Label
var luz_furia: ColorRect
var llamas: Array = []
const DEDO_BOTON := -2    # el dedo que ha pulsado FURIA no toca ninguna tira

var jugando := false
var fallado := false
var pasos := 0
var combo := 0
var mejor := 0
var puntos := 0
var cuenta_notas := [0, 0, 0, 0, 0]
var seccion := -1
var ultimo_paso := [-9.0, -9.0, -9.0, -9.0]
var pulsado := [0.0, 0.0, 0.0, 0.0]
var captura := {}
var puerta := 1
var ventana := 1.0
var titulo := ""
var escena := "ciudad"
var escenas := ["ciudad", "espacio"]
# cada escena: cielo, suelo, color de la niebla, luz ambiente y su nombre
const ESCENAS := {
	"ciudad": {"cielo": "cielo_ciudad", "fondo": "fondo_ciudad", "hor": 0.995, "suelo": "acera", "rep": 2.0, "niebla": "4a1f7a", "luz": "d8c8ff", "nombre": "CALLE NEÓN"},
	"espacio": {"cielo": "cielo_espacio", "fondo": "fondo_espacio", "hor": 0.972, "suelo": "suelo_luna", "rep": 4.0, "niebla": "3a3a6a", "luz": "e0e0ff", "nombre": "¡A LA LUNA!"},
	"nieve": {"cielo": "cielo_nieve", "fondo": "fondo_nieve", "hor": 0.99, "suelo": "suelo_nieve", "rep": 3.0, "niebla": "6a80c0", "luz": "ffffff", "nombre": "PUEBLO NEVADO"},
	"aurora": {"cielo": "cielo_aurora", "fondo": "fondo_aurora", "hor": 0.945, "suelo": "suelo_nieve", "rep": 3.0, "niebla": "1c3a5a", "luz": "c8f0ff", "nombre": "¡AURORA BOREAL!"},
	"playa": {"cielo": "cielo_playa", "fondo": "fondo_playa", "hor": 0.995, "suelo": "suelo_arena", "rep": 3.0, "niebla": "ffb0a0", "luz": "fff0e0", "nombre": "PLAYA AL ATARDECER"},
	"mar": {"cielo": "cielo_mar", "fondo": "fondo_mar", "hor": 0.981, "suelo": "suelo_mar", "rep": 3.0, "niebla": "2a6ab0", "luz": "b0e0ff", "nombre": "¡AL FONDO DEL MAR!"},
}
const SUELO_LARGO := 1600.0
const SUELO_ANCHO := 400.0
const PAREJAS := [["ciudad", "espacio"], ["nieve", "aurora"], ["playa", "mar"], ["ciudad", "espacio"]]

var musica: AudioStreamPlayer
var cam: Camera3D
var env: Environment
var mundo: Node3D
var cielo: MeshInstance3D
var grupo := {}           # "ciudad" y "espacio": cosas que pasan a los lados
var moviles: Array = []   # todo lo que avanza hacia la cámara y se repite
var mat_camino: StandardMaterial3D
var mat_suelo: StandardMaterial3D
var marcos: Array = []
var flashes: Array = []
var ondas: Array = []
var chispas: Array = []
var pies: Array = []
var corredor: Sprite3D
var jefe: Sprite3D

var hud: CanvasLayer
var lbl_titulo: Label
var lbl_lema: Label
var lbl_pasos: Label
var lbl_pasos_txt: Label
var lbl_nota: Label
var lbl_cartel: Label
var lbl_pie: Array = []
var barra: ProgressBar
var velo: ColorRect
var fuente: FontFile
var tex := {}

func _ready() -> void:
	fuente = load("res://fuentes/Silkscreen-Bold.ttf")
	musica = AudioStreamPlayer.new()
	add_child(musica)
	musica.finished.connect(_fin_cancion)
	_entorno()
	_hud()

func T(n: String) -> Texture2D:
	if not tex.has(n):
		tex[n] = load("res://pixel/" + n + ".png")
	return tex[n]

func _mat(t: Texture2D, brillo := 0.0, color := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.albedo_color = color
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if brillo > 0:
		m.emission_enabled = true
		m.emission_texture = t
		m.emission_energy_multiplier = brillo
	return m

func _color(c: Color, brillo := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if brillo > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = brillo
	return m

func _sprite(n: String, alto: float, cara := false) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = T(n)
	s.pixel_size = alto / s.texture.get_height()
	s.offset = Vector2(0, s.texture.get_height() / 2.0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED if cara else BaseMaterial3D.BILLBOARD_FIXED_Y
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return s

# Decorado: dibujos planos que siempre miran a la cámara (como en Octopath o Paper Mario), con una
# sombra suave en el suelo para que no parezcan recortes pegados.
var mat_sombra: StandardMaterial3D

func _pieza(n: String, alto: float, lado := 1) -> Node3D:
	var g := Node3D.new()
	var s := _sprite(n, alto)
	s.flip_h = lado > 0 and not n.begins_with("pez")
	g.add_child(s)
	if mat_sombra == null:
		mat_sombra = _mat(T("sombra"))
		mat_sombra.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_sombra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat_sombra.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var ancho: float = s.texture.get_width() * s.pixel_size
	var sb := _plano(Vector2(ancho * 0.95, ancho * 0.45), mat_sombra)
	sb.position = Vector3(0, 0.02, 0)
	g.add_child(sb)
	return g

func _caja(tam: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	mi.mesh = b
	mi.material_override = m
	return mi

func _plano(tam: Vector2, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = tam
	mi.mesh = p
	mi.material_override = m
	return mi

# ---------------------------------------------------------------- cámara, luz y cielo
func _entorno() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b0d3a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8c8ff")
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("4a1f7a")
	env.fog_depth_begin = 110.0
	env.fog_depth_end = 225.0
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	sol.light_energy = 0.9
	sol.light_color = Color("ffe8ff")
	add_child(sol)
	cam = Camera3D.new()
	cam.fov = 62
	add_child(cam)
	cielo = MeshInstance3D.new()
	cielo.mesh = QuadMesh.new()
	var mc := _mat(T("cielo_ciudad"))
	mc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mc.disable_fog = true
	cielo.material_override = mc
	cam.add_child(cielo)

func _colocar_cielo() -> void:
	var d := 180.0
	var vp := get_viewport().get_visible_rect().size
	var alto := 2.0 * d * tan(deg_to_rad(cam.fov) / 2.0)
	var ancho := alto * vp.x / vp.y
	var t: Texture2D = (cielo.material_override as StandardMaterial3D).albedo_texture
	var r := float(t.get_height()) / t.get_width()
	if cielo.get_meta("horizonte", false):
		# la imagen se apoya en el horizonte y el color de arriba rellena el resto
		var lejos := cam.global_transform.affine_inverse() * Vector3(cam.global_position.x, cam.global_position.y, cam.global_position.z - 2000.0)
		var yh := lejos.y / -lejos.z * d
		var w2 := ancho * 1.12
		var hq := w2 * r
		var hor: float = cielo.get_meta("hor", 1.0)
		# la línea del horizonte de la imagen cae justo en el horizonte del mundo
		cielo.position = Vector3(0, yh + hq * (hor - 0.5), -d)
		(cielo.mesh as QuadMesh).size = Vector2(w2, hq)
		return
	var w: float = max(ancho, alto / r)
	(cielo.mesh as QuadMesh).size = Vector2(w, w * r)
	cielo.position = Vector3(0, alto * 0.5 - w * r * 0.5 + alto * 0.02, -d)

# ---------------------------------------------------------------- el mundo
func _montar_mundo() -> void:
	if mundo:
		mundo.queue_free()
	mundo = Node3D.new()
	add_child(mundo)
	marcos.clear(); flashes.clear(); ondas.clear(); chispas.clear(); pies.clear(); moviles.clear()
	grupo = {}
	for e in escenas:
		grupo[e] = Node3D.new()
	for g in grupo.values():
		mundo.add_child(g)
	var w := L * LW
	var cols: Array = COL2 if L == 2 else COL4
	# suelo de fondo, aceras y camino
	mat_suelo = _mat(T("acera"))
	var suelo := _plano(Vector2(SUELO_ANCHO, SUELO_LARGO), mat_suelo)
	suelo.position = Vector3(0, -0.03, 10 - SUELO_LARGO / 2)
	mundo.add_child(suelo)
	mat_camino = _mat(T("asfalto"), 0.0, Color(0.75, 0.7, 0.9))
	mat_camino.uv1_scale = Vector3((w + 0.3) / 2.0, SUELO_LARGO / 2.0, 1)
	var camino := _plano(Vector2(w + 0.3, SUELO_LARGO), mat_camino)
	camino.position = Vector3(0, 0, 10 - SUELO_LARGO / 2)
	mundo.add_child(camino)
	# bordes de neón (rosa a la izquierda, cian a la derecha) y rayas entre tiras
	for i in 2:
		var c: Color = COL2[i]
		var b := _caja(Vector3(0.14, 0.1, SUELO_LARGO), _color(c, 3.0))
		b.position = Vector3((-1 if i == 0 else 1) * (w / 2 + 0.15), 0.05, 10 - SUELO_LARGO / 2)
		mundo.add_child(b)
	for l in range(1, L):
		var r := _caja(Vector3(0.03, 0.02, SUELO_LARGO), _color(Color(0.75, 0.7, 0.95), 0.15))
		r.position = Vector3(-w / 2 + l * LW, 0.01, 10 - SUELO_LARGO / 2)
		mundo.add_child(r)
	# casillas de golpe: marco de neón, destello blanco y onda
	for l in L:
		var x := -w / 2 + (l + 0.5) * LW
		var lado := LW * 0.84
		var tx: Array = TEX2 if L == 2 else TEX4
		var fondo := _plano(Vector2(lado * 0.95, lado * 0.95), _mat(T(tx[l]), 0.0, Color(1, 1, 1, 0.28)))
		(fondo.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		(fondo.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fondo.position = Vector3(x, 0.02, 0)
		mundo.add_child(fondo)
		var marco := Node3D.new()
		marco.position = Vector3(x, 0.05, 0)
		var mm := _color(cols[l], 2.6)
		for e in [[Vector3(lado, 0.08, 0.1), Vector3(0, 0, -lado / 2)], [Vector3(lado, 0.08, 0.1), Vector3(0, 0, lado / 2)], [Vector3(0.1, 0.08, lado), Vector3(-lado / 2, 0, 0)], [Vector3(0.1, 0.08, lado), Vector3(lado / 2, 0, 0)]]:
			var bb := _caja(e[0], mm)
			bb.position = e[1]
			marco.add_child(bb)
		mundo.add_child(marco); marcos.append(marco)
		var fl := _plano(Vector2(lado * 0.95, lado * 0.95), _color(Color(1, 1, 1, 0)))
		var mf := fl.material_override as StandardMaterial3D
		mf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fl.position = Vector3(x, 0.06, 0)
		mundo.add_child(fl); flashes.append(fl)
		var onda := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = LW * 0.5; tm.outer_radius = LW * 0.55
		onda.mesh = tm
		var mo := _color(Color(cols[l], 0.0))
		mo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		onda.material_override = mo
		onda.position = Vector3(x, 0.07, 0)
		mundo.add_child(onda); ondas.append(onda)
		var ch := CPUParticles3D.new()
		ch.emitting = false; ch.one_shot = true; ch.amount = 6; ch.lifetime = 0.5; ch.explosiveness = 1.0
		ch.direction = Vector3(0, 1, 0); ch.spread = 60; ch.initial_velocity_min = 3.0; ch.initial_velocity_max = 6.0
		ch.gravity = Vector3(0, -14, 0); ch.scale_amount_min = 0.7; ch.scale_amount_max = 1.2
		var pq := QuadMesh.new()
		pq.size = Vector2(0.22, 0.22)
		var mp := _mat(T("chispa"), 0.0, cols[l].lightened(0.4))
		mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pq.material = mp
		ch.mesh = pq
		ch.position = Vector3(x, 0.3, 0)
		mundo.add_child(ch); chispas.append(ch)
	llamas.clear()
	if L == 4:
		for lado in [-1, 1]:
			var ll := _llama(lado * (w / 2 + 0.35))
			mundo.add_child(ll); llamas.append(ll)
	# los pies, grandes, abajo (solo en el modo pies)
	if L == 2:
		for l in 2:
			var s := Node3D.new()
			for cara in ["normal", "pisa", "feliz"]:
				var p := _sprite("pie_%s_%s" % [["izq", "der"][l], cara], 0.85, true)
				p.name = cara
				p.visible = cara == "normal"
				s.add_child(p)
			s.position = Vector3((-w / 2 + (l + 0.5) * LW) * 0.8, 0.1, 2.7)
			mundo.add_child(s); pies.append(s)
	# el corredor que va delante

	for e in escenas:
		_montar_escena(e, w)
	# baldosas
	var texs: Array = TEX2 if L == 2 else TEX4
	for n in notas:
		var g := _baldosa(texs[n.l], cols[n.l], n)
		g.visible = false
		mundo.add_child(g)
		n["nodo"] = g
	_poner_escena(escenas[0], false)

func _repetir(n: Node3D) -> void:
	moviles.append(n)

func _ciudad(g: Node3D, w: float, casas: bool) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 11
	if casas:
		# casitas nevadas al fondo de cada lado
		for lado in [-1, 1]:
			var z := -1.0
			while z > -LARGO:
				var s := _pieza("casa_nieve%d" % r.randi_range(0, 1), 4.2, lado)
				s.position = Vector3(lado * (w / 2 + 7.5), 0, z)
				g.add_child(s); _repetir(s)
				z -= 9.0
		return
	# edificios: fachadas giradas 50° hacia la cámara (no de canto), en diente de sierra
	for lado in [-1, 1]:
		var z := -2.0
		while z > -LARGO:
			var alto_e := r.randf_range(6.5, 9.5) if L == 2 else r.randf_range(9.0, 13.0)
			var s := _sprite("edificio%d" % r.randi_range(0, 7), alto_e)
			s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			s.rotation_degrees.y = -lado * 50.0
			var ancho: float = s.texture.get_width() * s.pixel_size
			s.position = Vector3(lado * (w / 2 + 5.0 + ancho * 0.32), 0, z)
			g.add_child(s); _repetir(s)
			z -= ancho * 0.77 + 0.3

func _cosas(g: Node3D, w: float, lista: Array, semilla: int, cerca := 1.2, lejos := 8.0) -> void:
	# lista: [[nombre, alto mínimo, alto máximo, peso], ...]
	# Orden fijo, como un decorado: farolas en espejo a ritmo constante pegadas a la carretera,
	# una fila de cosas medianas con hueco entre ellas y unas pocas grandes al fondo.
	var r := RandomNumberGenerator.new(); r.seed = semilla
	var luces: Array = []; var med: Array = []; var gran: Array = []
	for c in lista:
		var n: String = c[0]
		var dest: Array = luces if (n.begins_with("farol") or n == "antorcha") else (gran if c[2] > 2.6 else med)
		for k in c[3]:
			dest.append(c)
	if not luces.is_empty():
		var z := -3.0
		while z > -LARGO:
			var c: Array = luces[0]
			for lado in [-1, 1]:
				var s := _pieza(c[0], c[2], lado)
				s.position = Vector3(lado * (w / 2 + 0.9), 0, z)
				g.add_child(s); _repetir(s)
			z -= 12.0
	for fila in [[med, cerca + 1.6, 8.0, 0.75], [gran, cerca + 4.6, 10.0, 0.8]]:
		var bolsa: Array = fila[0]
		if bolsa.is_empty():
			continue
		for lado in [-1, 1]:
			var z := -6.0 - (float(fila[2]) * 0.5 if lado == 1 else 0.0)
			while z > -LARGO:
				if r.randf() < float(fila[3]):
					var c: Array = bolsa[r.randi_range(0, bolsa.size() - 1)]
					var s := _pieza(c[0], (float(c[1]) + float(c[2])) * 0.5, lado)
					s.position = Vector3(lado * (w / 2 + float(fila[1]) + r.randf_range(0, 0.5)), 0, z)
					g.add_child(s); _repetir(s)
				z -= float(fila[2])

func _particulas(g: Node3D, que: String) -> void:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	var m: StandardMaterial3D
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	if que == "lluvia":
		p.amount = 160; p.lifetime = 0.9; p.emission_box_extents = Vector3(12, 1, 30)
		p.direction = Vector3(0, -1, 0.15); p.spread = 2; p.initial_velocity_min = 16; p.initial_velocity_max = 20
		q.size = Vector2(0.03, 0.5)
		m = _color(Color(0.8, 0.85, 1.0, 0.45))
		p.position = Vector3(0, 9, -18)
	elif que == "copos":
		p.amount = 140; p.lifetime = 3.0; p.emission_box_extents = Vector3(12, 1, 30)
		p.direction = Vector3(0.2, -1, 0.3); p.spread = 20; p.initial_velocity_min = 2; p.initial_velocity_max = 4
		q.size = Vector2(0.14, 0.14)
		m = _mat(T("copo"))
		p.position = Vector3(0, 9, -18)
	else:
		p.amount = 60; p.lifetime = 4.0; p.emission_box_extents = Vector3(10, 0.5, 30)
		p.direction = Vector3(0, 1, 0.2); p.spread = 10; p.initial_velocity_min = 1.5; p.initial_velocity_max = 3
		q.size = Vector2(0.22, 0.22)
		m = _mat(T("burbuja"))
		p.position = Vector3(0, 0, -18)
	p.gravity = Vector3.ZERO
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	g.add_child(p)

func _montar_escena(e: String, w: float) -> void:
	var g: Node3D = grupo[e]
	match e:
		"ciudad":
			_ciudad(g, w, false)
			_cosas(g, w, [["farola_neon", 3.2, 3.4, 4], ["maquina", 1.8, 2.0, 1], ["cono", 0.6, 0.7, 1], ["hidrante", 0.7, 0.8, 1], ["banco", 0.9, 1.0, 1], ["palmera_maceta", 1.6, 1.9, 1], ["papelera", 0.9, 1.0, 1], ["patinete", 1.1, 1.2, 1], ["flecha", 1.8, 2.0, 1], ["cabina", 2.3, 2.5, 1], ["bici", 1.0, 1.1, 1], ["gato", 0.7, 0.8, 1], ["buzon", 1.1, 1.2, 1], ["carrito", 2.0, 2.2, 1], ["altavoz", 1.5, 1.7, 1]], 17, 1.0, 3.6)
			_particulas(g, "lluvia")
		"nieve":
			_ciudad(g, w, true)
			_cosas(g, w, [["arbol_navidad", 2.8, 3.4, 2], ["abeto", 2.6, 3.4, 3], ["muneco", 1.5, 1.7, 1], ["farola_nieve", 2.8, 3.0, 2], ["pinguino", 0.8, 1.0, 1], ["trineo", 0.8, 0.9, 1], ["regalos", 0.9, 1.1, 1], ["baston", 1.1, 1.3, 1], ["banco_nieve", 0.9, 1.0, 1], ["reno", 1.5, 1.7, 1], ["valla_nieve", 0.8, 0.9, 1], ["farolillo", 0.9, 1.0, 1]], 29, 1.0, 4.5)
			_particulas(g, "copos")
		"espacio":
			_cosas(g, w, [["cristal_rosa", 1.8, 3.4, 3], ["cristal_cian", 1.8, 3.4, 3], ["cupula", 2.2, 2.8, 1], ["roca", 0.7, 1.2, 2], ["cohete", 3.0, 4.0, 1], ["parabolica", 2.2, 2.6, 1], ["alien", 1.1, 1.3, 1], ["bandera", 2.0, 2.2, 1], ["rover", 1.2, 1.4, 1], ["torre", 3.6, 4.4, 1], ["astronauta", 1.3, 1.5, 1], ["robot", 1.2, 1.4, 1], ["farola_luna", 3.0, 3.2, 2]], 23)
		"aurora":
			_cosas(g, w, [["hielo", 1.2, 2.2, 3], ["pinguino", 0.8, 1.0, 3], ["iglu", 1.6, 2.0, 2], ["abeto", 2.6, 3.6, 4], ["reno", 1.5, 1.7, 1], ["muneco", 1.5, 1.7, 1], ["farolillo", 0.9, 1.0, 1]], 31)
			_particulas(g, "copos")
		"playa":
			_cosas(g, w, [["palmera", 4.0, 5.0, 4], ["palmera_baja", 2.8, 3.2, 2], ["caseta", 2.4, 2.8, 2], ["sombrilla", 1.8, 2.0, 2], ["tumbona", 0.9, 1.0, 1], ["tabla", 1.7, 1.9, 1], ["socorrista", 3.0, 3.2, 1], ["castillo", 1.0, 1.2, 1], ["pelota", 0.5, 0.6, 1], ["cangrejo", 0.5, 0.6, 1], ["estrella_mar", 0.5, 0.6, 1], ["caracola", 0.5, 0.6, 1], ["cubo", 0.6, 0.7, 1], ["carrito_helado", 1.9, 2.1, 1], ["antorcha", 2.0, 2.2, 1], ["coco", 0.4, 0.5, 1]], 41, 1.2, 7.0)
		"mar":
			_cosas(g, w, [["coral_rosa", 1.8, 3.0, 3], ["coral_naranja", 1.8, 3.0, 3], ["alga", 2.4, 3.8, 3], ["concha", 0.6, 0.7, 1], ["tortuga", 1.0, 1.2, 1], ["pulpo", 1.2, 1.4, 1], ["cofre_hundido", 1.0, 1.2, 1], ["ancla", 1.4, 1.6, 1], ["estrella_roja", 0.6, 0.7, 1], ["erizo", 0.6, 0.7, 1], ["cangrejo_rojo", 0.6, 0.7, 1]], 53)
			var rm := RandomNumberGenerator.new(); rm.seed = 9
			for i in 4:
				var md := _sprite("medusa" if i % 2 else "pez_globo", rm.randf_range(0.9, 1.3))
				md.position = Vector3((1 if i % 2 else -1) * rm.randf_range(w / 2 + 2.5, 8.0), rm.randf_range(2.5, 5.0), -rm.randf_range(5, LARGO))
				g.add_child(md); _repetir(md)
			var r := RandomNumberGenerator.new(); r.seed = 7
			for i in 6:
				var pz := _sprite("pez_amarillo" if i % 2 else "pez_rosa", r.randf_range(0.5, 0.9))
				pz.position = Vector3((1 if i % 2 else -1) * r.randf_range(w / 2 + 2.0, 9.0), r.randf_range(2.0, 5.0), -r.randf_range(5, LARGO))
				pz.flip_h = i % 2 == 0
				g.add_child(pz); _repetir(pz)
			_particulas(g, "burbujas")

func _poner_escena(que: String, destello := true) -> void:
	escena = que
	for k in grupo:
		grupo[k].visible = k == que
	var c: Dictionary = ESCENAS[que]
	var t_cielo: Texture2D = T(c.get("fondo", c.cielo))
	(cielo.material_override as StandardMaterial3D).albedo_texture = t_cielo
	cielo.set_meta("horizonte", c.has("fondo"))
	cielo.set_meta("hor", c.get("hor", 1.0))
	env.background_color = t_cielo.get_image().get_pixel(t_cielo.get_width() / 2, 1)
	mat_suelo.albedo_texture = T(c.suelo)
	mat_suelo.uv1_scale = Vector3(SUELO_ANCHO / c.rep, SUELO_LARGO / c.rep, 1)
	env.fog_light_color = Color(c.niebla)
	if c.has("fondo"):
		# la niebla del suelo lejano toma el color del horizonte del fondo: sin costura
		var img := t_cielo.get_image()
		var yh := int(float(c.get("hor", 1.0)) * img.get_height())
		var suma := Color(0, 0, 0)
		var nn := 0
		for dy in range(2, 40, 4):
			for k in 9:
				suma += img.get_pixel(int(img.get_width() * (0.42 + k * 0.02)), clamp(yh - dy, 0, img.get_height() - 1))
				nn += 1
		env.fog_light_color = suma / float(nn)
	env.ambient_light_color = Color(c.luz)
	if destello and not captura:
		velo.color = Color(1, 1, 1, 1)
		create_tween().tween_property(velo, "color:a", 0.0, 0.7)

func _baldosa(textura: String, c: Color, n: Dictionary) -> Node3D:
	var g := Node3D.new()
	var lado := LW * 0.8
	var base := _caja(Vector3(lado, 0.16, lado), _color(c.darkened(0.45), 0.4))
	base.position = Vector3(0, 0.0, 0)
	g.add_child(base)
	var cara := _plano(Vector2(lado, lado), _mat(T(textura), 0.55))
	cara.position = Vector3(0, 0.081, 0)
	g.add_child(cara)
	if n.get("h", 0.0) > 0.0:
		var largo: float = float(n.h) * vel
		var mb := _color(Color(c, 0.85), 1.4)
		mb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var barra_l := _caja(Vector3(LW * 0.45, 0.1, largo), mb)
		barra_l.position = Vector3(0, 0.04, -largo / 2)
		g.add_child(barra_l)
		var et := Label3D.new()
		et.text = "MANTÉN"; et.font = fuente; et.font_size = 48; et.pixel_size = 0.008; et.outline_size = 12
		et.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		et.billboard = BaseMaterial3D.BILLBOARD_ENABLED; et.position = Vector3(0, 0.5, 0)
		g.add_child(et)
	if n.has("con"):
		var dl: int = int(n.con) - int(n.l)
		var une4 := _caja(Vector3(abs(dl) * LW, 0.06, 0.22), _color(Color("ffd23f"), 1.6))
		une4.position = Vector3(dl * LW / 2.0, 0.04, 0)
		g.add_child(une4)
	if n.has("a"):
		var dx: float = (int(n.a) - int(n.l)) * LW
		var dz: float = -float(n.dt) * vel
		var cinta := _caja(Vector3(0.34, 0.05, sqrt(dx * dx + dz * dz)), _color(Color(1, 1, 1, 0.9), 2.0))
		cinta.rotation.y = atan2(dx, dz)
		cinta.position = Vector3(dx / 2.0, 0.05, dz / 2.0)
		g.add_child(cinta)
	if n.has("fin"):
		var fl := Label3D.new()
		fl.text = "DESLIZA"; fl.font = fuente; fl.font_size = 40; fl.pixel_size = 0.008; fl.outline_size = 12
		fl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; fl.position = Vector3(0, 0.45, 0)
		g.add_child(fl)
	if n.get("par", 0) == 1 and n.l == 0:
		var une := _caja(Vector3(LW, 0.06, 0.24), _color(Color("ffd23f"), 1.6))
		une.position = Vector3(LW / 2, 0.04, 0)
		g.add_child(une)
	return g

# ---------------------------------------------------------------- marcador
func _lbl(tam: int, color := Color.WHITE, borde := 10) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = fuente; ls.font_size = tam; ls.font_color = color
	ls.outline_size = borde; ls.outline_color = Color("1b0d3a")
	ls.shadow_size = 1; ls.shadow_color = Color(0.04, 0.02, 0.12, 0.8); ls.shadow_offset = Vector2(4, 4)
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _hud() -> void:
	hud = CanvasLayer.new()
	# el marcador va en la pantalla grande, a resolución completa, encima del 3D pixelado
	get_tree().root.add_child.call_deferred(hud)
	var raiz := Control.new(); raiz.set_anchors_preset(Control.PRESET_FULL_RECT); raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(raiz)
	lbl_titulo = _lbl(26, Color.WHITE, 8)
	lbl_titulo.set_anchors_preset(Control.PRESET_TOP_WIDE); lbl_titulo.offset_top = 56; lbl_titulo.offset_bottom = 104
	lbl_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD; lbl_titulo.offset_left = 30; lbl_titulo.offset_right = -30
	raiz.add_child(lbl_titulo)
	barra = ProgressBar.new()
	barra.set_anchors_preset(Control.PRESET_TOP_WIDE); barra.offset_top = 110; barra.offset_bottom = 122; barra.offset_left = 50; barra.offset_right = -50
	barra.show_percentage = false; barra.max_value = 1.0
	var fondo := StyleBoxFlat.new(); fondo.bg_color = Color(1, 1, 1, 0.25)
	var lleno := StyleBoxFlat.new(); lleno.bg_color = Color("ff5fa8")
	barra.add_theme_stylebox_override("background", fondo); barra.add_theme_stylebox_override("fill", lleno)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(barra)
	lbl_lema = _lbl(62, Color("ffd23f"), 14)
	lbl_lema.set_anchors_preset(Control.PRESET_TOP_WIDE); lbl_lema.offset_top = 134; lbl_lema.offset_bottom = 214
	raiz.add_child(lbl_lema)
	lbl_cartel = _lbl(46, Color.WHITE, 12)
	lbl_cartel.set_anchors_preset(Control.PRESET_TOP_WIDE); lbl_cartel.offset_top = 300; lbl_cartel.offset_bottom = 430
	lbl_cartel.autowrap_mode = TextServer.AUTOWRAP_WORD; lbl_cartel.offset_left = 30; lbl_cartel.offset_right = -30
	lbl_cartel.pivot_offset = Vector2(330, 65)
	raiz.add_child(lbl_cartel)
	lbl_nota = _lbl(60, Color("ffd23f"), 14)
	lbl_nota.set_anchors_preset(Control.PRESET_CENTER); lbl_nota.offset_left = -340; lbl_nota.offset_right = 340; lbl_nota.offset_top = 40; lbl_nota.offset_bottom = 130
	lbl_nota.pivot_offset = Vector2(340, 45)
	raiz.add_child(lbl_nota)
	lbl_pasos = _lbl(84, Color("ffd23f"), 14)
	lbl_pasos.set_anchors_preset(Control.PRESET_CENTER_TOP); lbl_pasos.offset_left = -150; lbl_pasos.offset_right = 150; lbl_pasos.offset_top = 130; lbl_pasos.offset_bottom = 230
	lbl_pasos.pivot_offset = Vector2(150, 50)
	raiz.add_child(lbl_pasos)
	lbl_pasos_txt = _lbl(28, Color.WHITE, 8)
	lbl_pasos_txt.set_anchors_preset(Control.PRESET_CENTER_TOP); lbl_pasos_txt.offset_left = -260; lbl_pasos_txt.offset_right = 260; lbl_pasos_txt.offset_top = 222; lbl_pasos_txt.offset_bottom = 262
	raiz.add_child(lbl_pasos_txt)
	for i in 2:
		var lp := _lbl(24, Color.WHITE, 8)
		lp.text = ["PIE IZQUIERDO", "PIE DERECHO"][i]
		lp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if i == 0 else Control.PRESET_BOTTOM_RIGHT)
		lp.offset_left = 10 if i == 0 else -340; lp.offset_right = 340 if i == 0 else -10; lp.offset_top = -64; lp.offset_bottom = -26
		raiz.add_child(lp); lbl_pie.append(lp)
	velo = ColorRect.new(); velo.color = Color(1, 1, 1, 0); velo.set_anchors_preset(Control.PRESET_FULL_RECT); velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(velo)
	_hud_dedos(raiz)
	hud.visible = false

# ---------------------------------------------------------------- partida
func empezar(m: String, p := 1, dif := 1) -> void:
	modo = m
	puerta = p
	var c := (p - 1) % 4 + 1
	datos = JSON.parse_string(FileAccess.get_file_as_string("res://musica/puerta%d.json" % c))
	# suena la canción original entera en los dos modos y las notas caen en su melodía. Antes, en dedos, cada nota sonaba al tocarla, pero en Android
	# un sonido lanzado con el dedo sale siempre tarde: se oía la melodía fuera de la batería.
	musica.stream = load("res://musica/puerta%d.ogg" % c)
	ventana = [1.25, 1.0, 0.85][dif]
	L = 2 if modo == "pies" else 4
	escenas = PAREJAS[(p - 1) % 4]
	notas.clear()
	var B := 60.0 / float(datos.bpm)
	for n in datos[modo]:
		var tt := float(n.t)
		if modo == "dedos" and dif == 0 and abs(fmod(tt + B * 0.25, B) - B * 0.25) > 0.03:
			continue
		# pies: en Fácil un paso por pulso; en Normal los medios pulsos solo en el estribillo y el final
		if modo == "pies" and int(n.get("o", 0)) == 1:
			if dif == 0:
				continue
			if dif == 1 and not _en_seccion(tt, ["estribillo", "final"]):
				continue
		notas.append({"t": tt, "l": int(n.l), "hit": 0, "h": float(n.get("h", 0.0)), "par": int(n.get("par", 0)), "d": float(n.get("d", 9.0))})
	vel = SP * (1.2 if dif == 2 else 1.0)
	if modo == "dedos":
		_variar_dedos(dif, B)
	dedos_en.clear()
	pasos = 0; combo = 0; mejor = 0; puntos = 0; seccion = -1; fallado = false
	cuenta_notas = [0, 0, 0, 0, 0]
	energia = 1.0; xp = 0; carga = 0; furia_fin = -1.0; ultimo_fallo = -9.0
	hud_dedos.visible = modo == "dedos"
	# el XP llega a 5 cifras: algo más pequeño y a la izquierda, para no pisar el multiplicador
	lbl_pasos.label_settings.font_size = 72 if modo == "dedos" else 84
	for x in [[lbl_pasos, 150], [lbl_pasos_txt, 260]]:
		x[0].offset_left = -x[1] - (45 if modo == "dedos" else 0)
		x[0].offset_right = x[1] - (45 if modo == "dedos" else 0)
	ultimo_paso = [-9.0, -9.0, -9.0, -9.0]
	_montar_mundo()
	mundo.visible = true
	hud.visible = true
	lbl_pasos.text = "0"; lbl_pasos_txt.text = "PASOS" if modo == "pies" else "XP"; lbl_nota.text = ""; lbl_cartel.text = ""
	lbl_titulo.text = titulo if titulo else "PUERTA %d" % puerta
	lbl_lema.text = "¡USA LOS PIES!" if modo == "pies" else "¡USA LOS DEDOS!"
	for x in lbl_pie:
		x.visible = modo == "pies"
	jefe = null
	if puerta % 4 == 0:
		jefe = _sprite("cerrojo", 5.0, true)
		jefe.position = Vector3(0, 4.0, -40)
		mundo.add_child(jefe)
		_cartel_grande("¡JEFE: EL GRAN CERROJO!")
	musica.volume_db = 0
	reloj = -1.0
	musica.play()
	jugando = true

# Variedad del modo dedos desde el nivel 1: notas dobles (dos dedos a la vez), notas largas que hay que
# mantener y deslizamientos (arrastrar el dedo de una tira a otra). Cada dificultad mete más.
func _variar_dedos(dif: int, B: float) -> void:
	var nuevas: Array = []
	var ini_calle := 0.0
	for sc in datos.secciones:
		if sc.nombre == "calle":
			ini_calle = float(sc.t)
	var por_compas := {}
	for i in notas.size():
		var n: Dictionary = notas[i]
		var sig: float = float(notas[i + 1].t) if i + 1 < notas.size() else n.t + 4 * B
		var hueco: float = sig - n.t
		var sec := _seccion_en(n.t)
		var fuerte := sec in ["estribillo", "final"]
		var compas := int(floor((n.t - ini_calle) / (4 * B) + 0.001))
		var en_compas: bool = abs(fmod(n.t - ini_calle + 0.001, 4 * B)) < 0.02
		# mantener: solo si la nota original se sigue oyendo, y mientras se oye
		if hueco >= [2.0, 1.5, 1.5][dif] * B and sec != "intro" and n.d >= 1.2 * B:
			n.h = min(hueco - 0.4 * B, n.d)
			continue
		# dobles al empezar el compás
		var toca_doble := false
		if en_compas and n.t >= ini_calle:
			if dif == 0: toca_doble = sec == "final"
			elif dif == 1: toca_doble = fuerte or compas % 2 == 0
			else: toca_doble = true
		if toca_doble:
			var otra: int = n.l + 2 if n.l <= 1 else n.l - 2
			n["con"] = otra
			nuevas.append({"t": n.t, "l": otra, "hit": 0, "h": 0.0, "par": 0})
			continue
		# deslizar hacia la siguiente nota si está cerca y en otra tira
		if dif >= 1 and i + 1 < notas.size() and hueco <= 0.8 * B and notas[i + 1].l != n.l and (fuerte or dif == 2) and not n.has("fin"):
			var k := compas
			if int(por_compas.get(k, 0)) < (1 if dif == 1 else 2):
				por_compas[k] = int(por_compas.get(k, 0)) + 1
				n["a"] = notas[i + 1].l
				n["dt"] = hueco
				notas[i + 1]["fin"] = true
	notas.append_array(nuevas)
	notas.sort_custom(func(a, b): return a.t < b.t)

func _seccion_en(tt: float) -> String:
	var sc: Array = datos.secciones
	var nom := "intro"
	for x in sc:
		if tt >= float(x.t) - 0.001:
			nom = x.nombre
	return nom

func _tira_pulsada(l: int) -> bool:
	return l in dedos_en.values()

func _en_seccion(tt: float, nombres: Array) -> bool:
	var sc: Array = datos.secciones
	for i in sc.size():
		var fin := float(sc[i + 1].t) if i + 1 < sc.size() else 9999.0
		if tt >= float(sc[i].t) - 0.001 and tt < fin and sc[i].nombre in nombres:
			return true
	return false

# Tiempo de la canción tal como suena ahora mismo por el altavoz (descontando el retraso de audio).
# La posición que da el motor avanza a saltos (bloques de audio), así que llevamos un reloj propio que
# corre con el tiempo real y se va corrigiendo suave hacia el audio: las baldosas no tiemblan ni se adelantan.
var reloj := -1.0
var reloj_ms := 0
const ADELANTO_VISUAL := 0.015  # la pantalla tarda 1-2 fotogramas en mostrarse: dibujamos un poco adelantado
# En Android Godot dice que el audio no tiene retraso (get_output_latency = 0), pero el móvil tarda
# ~150 ms en hacerlo sonar: sin esto la baldosa llega a la casilla antes de que se oiga la nota.
var retraso_audio := 0.15 if OS.get_name() == "Android" else 0.0

func _audio() -> float:
	return musica.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() - retraso_audio

var paso_dt := 0.0

func _ahora() -> float:
	var medido := _audio()
	if reloj < 0.0 or not musica.playing or abs(medido - reloj) > 0.05:
		reloj = medido
	else:
		# avanza con el tiempo del fotograma y se corrige hacia el audio (sin dejar que se quede atrás)
		reloj += paso_dt
		reloj += (medido - reloj) * 0.25
	paso_dt = 0.0
	# el ajuste mueve a la vez las baldosas y la puntuación: baldosa en la casilla = sonido = ¡PERFECTO!
	return reloj + ADELANTO_VISUAL - desfase

# Momento del toque para puntuar: el mismo reloj que las baldosas (el ajuste mueve las dos cosas a la vez)
func _ahora_toque() -> float:
	return reloj + ADELANTO_VISUAL - desfase

func _process(dt: float) -> void:
	paso_dt += dt
	_colocar_cielo()
	if not jugando:
		return
	var t := _ahora()
	barra.value = clamp(t / float(datos.duracion), 0.0, 1.0)
	var sc: Array = datos.secciones
	for i in sc.size():
		if t >= float(sc[i].t) and (i == sc.size() - 1 or t < float(sc[i + 1].t)) and i != seccion:
			seccion = i
			var nombre: String = sc[i].nombre
			if nombre == "final" and escena == escenas[0]:
				_poner_escena(escenas[1])
				_cartel_grande(ESCENAS[escenas[1]].nombre)
			elif nombre == "calle":
				_cartel_grande(ESCENAS[escenas[0]].nombre)
			elif NOMBRES.has(nombre):
				_cartel_grande(NOMBRES[nombre])
	var B := 60.0 / float(datos.bpm)
	if t < 4 * B and t > 0:
		var k := int(t / B)
		if lbl_nota.get_meta("k", -1) != k:
			lbl_nota.set_meta("k", k)
			_palabra("TOC", Color("ffd23f"))
	if (modo == "pies" or captura) and not fallado:
		for n in notas:
			if n.hit == 0 and t >= n.t:
				_acierto(n, 0.0)
	if modo == "dedos" and not fallado and not captura:
		for n in notas:
			# final de un deslizamiento: basta con llegar con el dedo a su tira a tiempo
			var tt := _ahora_toque()
			if n.hit == 0 and n.has("fin") and abs(tt - n.t) <= NOTAS[2][1] * ventana and _tira_pulsada(n.l):
				_acierto(n, n.t - tt)
			# nota larga: hay que dejar el dedo apoyado hasta el final
			if n.hit == 1 and n.h > 0 and t < n.t + n.h and t > n.t + 0.12 and not n.get("suelta", false) and not _tira_pulsada(n.l):
				n["suelta"] = true
				combo = 0
				_palabra("¡MANTÉN!", Color("ff4f5e"))
	if modo == "dedos" and not fallado:
		for n in notas:
			if _vencida(n, t):
				n.hit = 2
				_escapada(n)
				if energia <= 0.0:
					_fallo()
					break
	_mover(t, dt, B)
	if captura and captura.has("t") and t >= captura.t:
		get_tree().root.get_texture().get_image().save_png(captura.archivo)
		get_tree().quit()

func _mover(t: float, dt: float, B: float) -> void:
	var w := L * LW
	var mt := t - 4 * B
	var bp: float = fmod(max(mt, 0.0) / B, 1.0)
	var pulso := exp(-bp * 6.0) if mt > 0 else 0.0
	var nombre: String = datos.secciones[max(seccion, 0)].nombre
	var meneo := 0.0
	var giro := 0.0
	if nombre in ["estribillo", "final"]:
		meneo = sin(mt * PI / (2 * B)) * 0.4
	if nombre == "final":
		giro = sin(mt * PI / (4 * B)) * 0.04
	var lejos := 1.0 if L == 2 else 1.68
	cam.position = Vector3(meneo, 3.2 * lejos, 7.4 * lejos)
	# la cámara mira algo más arriba: las casillas quedan abajo, cerca del pulgar (como en Piano Tiles)
	cam.look_at(Vector3(meneo * 0.4, 1.4 if L == 2 else 4.3, -14))
	cam.rotate_object_local(Vector3(0, 0, 1), giro)
	cam.fov = 62.0 - pulso * 1.0
	# el suelo corre hacia la cámara
	var avance := t * vel
	mat_camino.uv1_offset.y = -avance / 2.0
	mat_suelo.uv1_offset.y = -avance / float(ESCENAS[escena].rep)
	for s in moviles:
		if s.has_meta("nada"):
			s.position.x += float(s.get_meta("nada")) * dt
			if abs(s.position.x) > 10:
				s.position.x = -sign(s.position.x) * 10
		s.position.z += dt * vel
		if s.position.z > 10:
			s.position.z -= LARGO
	# baldosas
	for n in notas:
		var g: Node3D = n.nodo
		var z: float = -(n.t - t) * vel
		var dura: float = n.h * vel
		var ver: bool = (n.hit == 0 or (n.hit == 1 and dura > 0 and z < dura)) and z > -LEAD * vel - 1 and z < 4
		g.visible = ver
		if ver:
			g.position = Vector3(-w / 2 + (n.l + 0.5) * LW, 0.1, min(z, 0.0) if n.hit == 1 else z)
	# casillas: destello y onda
	for l in L:
		pulsado[l] = max(0.0, pulsado[l] - dt * 4.0)
		var k: float = pulsado[l]
		var o: float = 1.0 + (1.0 - k) * 0.9
		ondas[l].scale = Vector3(o, 0.2, o * 0.55)
		(ondas[l].material_override as StandardMaterial3D).albedo_color.a = k * 0.9
		(flashes[l].material_override as StandardMaterial3D).albedo_color.a = k * 0.85
		marcos[l].scale = Vector3.ONE * (1.0 + 0.06 * k + 0.03 * pulso)
	# pies: cara de pisar al dar el paso, contentos con combo
	for l in pies.size():
		var s: Node3D = pies[l]
		var desde: float = t - ultimo_paso[l]
		var salto := 0.0
		if desde < B * 0.35:
			salto = sin(desde / (B * 0.35) * PI) * 0.25
		var cara := "pisa" if desde < 0.16 else ("feliz" if combo >= 20 else "normal")
		for c in s.get_children():
			c.visible = c.name == cara
		s.position.y = 0.1 + salto
	# el corredor va dando pasos

	if jefe:
		jefe.position.y = 4.0 + sin(t * PI / B) * 0.25
		jefe.texture = T("cerrojo_enfadado" if nombre == "final" else "cerrojo")
	if modo == "dedos":
		_mover_furia(t, dt, pulso)
	# textos
	lbl_pasos.scale = lbl_pasos.scale.lerp(Vector2.ONE, dt * 10)
	lbl_nota.scale = lbl_nota.scale.lerp(Vector2.ONE, dt * 12)
	lbl_cartel.scale = lbl_cartel.scale.lerp(Vector2.ONE, dt * 8)
	var ahora := Time.get_ticks_msec() / 1000.0
	# el lema y los rótulos de los pies solo al empezar; luego se ve el contador en su sitio
	var a_lema: float = clamp((4.0 * B + 1.5 - t) / 0.5, 0.0, 1.0)
	lbl_lema.modulate.a = a_lema
	lbl_pasos.modulate.a = 1.0 - a_lema
	lbl_pasos_txt.modulate.a = 1.0 - a_lema
	for x in lbl_pie:
		x.modulate.a = clamp((4.0 * B + 3.0 - t) / 0.5, 0.0, 1.0)
	lbl_cartel.modulate.a = clamp(2.0 - (ahora - float(lbl_cartel.get_meta("t", -9.0))), 0.0, 1.0)
	lbl_nota.modulate.a = clamp((0.6 - (ahora - float(lbl_nota.get_meta("t", -9.0)))) / 0.2, 0.0, 1.0)

func _cartel_grande(txt: String) -> void:
	lbl_cartel.text = txt
	lbl_cartel.scale = Vector2(1.4, 1.4)
	lbl_cartel.set_meta("t", Time.get_ticks_msec() / 1000.0)

func _palabra(txt: String, c: Color) -> void:
	lbl_nota.text = txt
	lbl_nota.label_settings.font_color = c
	lbl_nota.scale = Vector2(1.45, 1.45)
	lbl_nota.set_meta("t", Time.get_ticks_msec() / 1000.0)

# Ajuste automático del ritmo: cada móvil (y cada auricular) tarda distinto en sonar y en registrar el dedo.
# Se mira la desviación típica (mediana) de los últimos toques, que se hacen con la música, y se corrige
# poco a poco el reloj del juego: así la baldosa llega a la casilla justo cuando suena la nota.
var errores: Array = []

func _ajustar_toque(d: float) -> void:
	errores.append(d)
	if errores.size() > 16:
		errores.pop_front()
	if errores.size() >= 5:
		var o := errores.duplicate(); o.sort()
		var med: float = o[o.size() / 2]
		var nuevo: float = clamp(desfase - med * 0.2, -0.3, 0.3)
		# los toques guardados se midieron con el ajuste viejo: se pasan al nuevo. Sin esto se corregía varias
		# veces el mismo error y el ritmo se iba de un lado a otro durante la canción.
		for i in errores.size():
			errores[i] += nuevo - desfase
		desfase = nuevo

func _acierto(n: Dictionary, d: float, toque := false) -> void:
	if toque:
		_ajustar_toque(d)
	n.hit = 1
	var gi := 4
	for i in NOTAS.size():
		if abs(d) <= NOTAS[i][1] * ventana:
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
	if modo == "dedos":
		_sumar_dedos(gi, reloj)
	lbl_pasos.text = str(pasos if modo == "pies" else xp)
	lbl_pasos.scale = Vector2(1.2, 1.2)
	lbl_pasos_txt.text = ("PASOS" if modo == "pies" else "XP") + (" · COMBO %d" % combo if combo > 4 else "")
	_palabra(NOTAS[gi][0], NOTAS[gi][2])
	pulsado[n.l] = 1.0
	ultimo_paso[n.l] = reloj + ADELANTO_VISUAL
	var ch: CPUParticles3D = chispas[n.l]
	ch.restart()
	ch.emitting = true

# ---------------------------------------------------------------- energía, XP y FURIA (modo dedos)
func _en_furia(t: float) -> bool:
	return furia_fin >= 0.0 and t < furia_fin

# el multiplicador de la nota que se acaba de tocar: x1 a x4 por combo, y el doble en FURIA
func _multi(t: float) -> int:
	return min(MULTI_MAX, 1 + combo / COMBO_PASO) * (2 if _en_furia(t) else 1)

# se llama con el combo ya puesto al día
func _sumar_dedos(gi: int, t: float) -> void:
	xp += int(NOTAS[gi][3]) * _multi(t)
	if gi >= 3:
		return
	energia = min(1.0, energia + E_BUENA)
	if not _en_furia(t):
		carga = min(FURIA_NOTAS, carga + 1)

# una nota que pasa sin tocar: rompe el combo y quita energía (una doble entera cuenta como un solo fallo)
func _escapada(n: Dictionary) -> void:
	combo = 0
	if abs(float(n.t) - ultimo_fallo) < 0.001:
		return
	ultimo_fallo = n.t
	energia = max(0.0, energia - E_FALLO)
	if energia < 0.001:
		energia = 0.0
	if lbl_pasos_txt:
		lbl_pasos_txt.text = "XP"
		_palabra("¡FALLO!", Color("ff4f5e"))

func _activar_furia(t: float) -> bool:
	if carga < FURIA_NOTAS or _en_furia(t):
		return false
	carga = 0
	furia_fin = t + FURIA_PULSOS * 60.0 / float(datos.bpm)
	return true

func _pulsar_furia() -> void:
	if _activar_furia(_ahora_toque()):
		_cartel_grande("¡FURIA!")
		velo.color = Color(1, 0.6, 0.2, 0.7)

func _mover_furia(t: float, dt: float, pulso: float) -> void:
	var f := _en_furia(t)
	var m := _multi(t)
	barra_e.value = lerp(barra_e.value, energia, min(1.0, dt * 10.0))
	var ce := Color("3ccf7a") if energia > 0.6 else (Color("ffd23f") if energia > 0.3 else Color("ff4f5e"))
	(barra_e.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = ce
	barra_e.modulate.a = 1.0 if energia > 0.3 else 0.65 + 0.35 * pulso
	lbl_multi.text = "x%d" % m
	lbl_multi.label_settings.font_color = Color("ff9f45") if f else [Color.WHITE, Color("34e0d0"), Color("a98bff"), Color("ff5fa8")][min(m, 4) - 1]
	barra_m.value = COMBO_PASO if combo >= COMBO_PASO * (MULTI_MAX - 1) else combo % COMBO_PASO
	var lista := carga >= FURIA_NOTAS and not f
	if f:
		barra_f.value = (furia_fin - t) / (FURIA_PULSOS * 60.0 / float(datos.bpm))
		lbl_furia.text = "¡FURIA! x2"
	else:
		barra_f.value = float(carga) / FURIA_NOTAS
		lbl_furia.text = "¡TOCA: FURIA!" if lista else "FURIA %d/%d" % [carga, FURIA_NOTAS]
	barra_f.scale = Vector2.ONE * (1.0 + (0.06 * pulso if lista else 0.0))
	barra_f.modulate.a = 1.0 if lista or f else 0.75
	# carretera encendida, llamas en los bordes y resplandor
	luz_furia.color.a = lerp(luz_furia.color.a, (0.10 + 0.08 * pulso) if f else 0.0, min(1.0, dt * 8.0))
	mat_camino.albedo_color = mat_camino.albedo_color.lerp(Color(2.2, 0.75, 0.3) if f else Color(0.75, 0.7, 0.9), min(1.0, dt * 6.0))
	for ll in llamas:
		ll.emitting = f
	velo.color.a = max(0.0, velo.color.a - dt * 1.6)

func _llama(x: float) -> CPUParticles3D:
	var ch := CPUParticles3D.new()
	ch.emitting = false; ch.amount = 70; ch.lifetime = 0.7
	ch.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; ch.emission_box_extents = Vector3(0.25, 0.05, 17)
	ch.direction = Vector3(0, 1, 0); ch.spread = 12; ch.initial_velocity_min = 2.0; ch.initial_velocity_max = 4.5
	ch.gravity = Vector3.ZERO; ch.scale_amount_min = 0.7; ch.scale_amount_max = 1.6
	var baja := Curve.new(); baja.add_point(Vector2(0, 1)); baja.add_point(Vector2(1, 0.1))
	ch.scale_amount_curve = baja
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.35, 1.0]); gr.colors = PackedColorArray([Color("fff2a0"), Color("ff9f45"), Color(1.0, 0.2, 0.15, 0.0)])
	ch.color_ramp = gr
	var q := QuadMesh.new(); q.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m; ch.mesh = q
	ch.position = Vector3(x, 0.1, -13)
	return ch

func _barra_hud(color: Color, padre: Control) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false; b.max_value = 1.0; b.step = 0.0; b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fo := StyleBoxFlat.new(); fo.bg_color = Color("1b0d3a", 0.75); fo.border_color = Color("1b0d3a"); fo.set_border_width_all(5)
	var ll := StyleBoxFlat.new(); ll.bg_color = color; ll.border_color = Color("1b0d3a"); ll.set_border_width_all(5)
	b.add_theme_stylebox_override("background", fo); b.add_theme_stylebox_override("fill", ll)
	padre.add_child(b)
	return b

func _hud_dedos(raiz: Control) -> void:
	hud_dedos = Control.new(); hud_dedos.set_anchors_preset(Control.PRESET_FULL_RECT); hud_dedos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(hud_dedos)
	luz_furia = ColorRect.new(); luz_furia.color = Color(1.0, 0.45, 0.1, 0.0); luz_furia.set_anchors_preset(Control.PRESET_FULL_RECT)
	luz_furia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_dedos.add_child(luz_furia)
	# energía, de pie a la izquierda
	barra_e = _barra_hud(Color("3ccf7a"), hud_dedos)
	barra_e.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP; barra_e.value = 1.0
	barra_e.set_anchors_preset(Control.PRESET_TOP_LEFT); barra_e.position = Vector2(26, 330); barra_e.size = Vector2(36, 380)
	var le := _lbl(18, Color.WHITE, 8); le.text = "ENERGÍA"; le.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	le.position = Vector2(20, 292); hud_dedos.add_child(le)
	# multiplicador, a la derecha del XP, con lo que falta para subir
	lbl_multi = _lbl(64, Color.WHITE, 14)
	lbl_multi.set_anchors_preset(Control.PRESET_TOP_RIGHT); lbl_multi.offset_left = -160; lbl_multi.offset_right = -16; lbl_multi.offset_top = 140; lbl_multi.offset_bottom = 220
	hud_dedos.add_child(lbl_multi)
	barra_m = _barra_hud(Color("ffd23f"), hud_dedos); barra_m.max_value = COMBO_PASO
	barra_m.set_anchors_preset(Control.PRESET_TOP_RIGHT); barra_m.offset_left = -148; barra_m.offset_right = -28; barra_m.offset_top = 226; barra_m.offset_bottom = 248
	# botón de FURIA, abajo, debajo de las casillas: se va llenando y se vacía mientras dura
	barra_f = _barra_hud(Color("ff7a2f"), hud_dedos)
	barra_f.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); barra_f.offset_left = -220; barra_f.offset_right = 220; barra_f.offset_top = -136; barra_f.offset_bottom = -36
	barra_f.pivot_offset = Vector2(220, 50)
	lbl_furia = _lbl(36, Color.WHITE, 12); lbl_furia.set_anchors_preset(Control.PRESET_FULL_RECT)
	barra_f.add_child(lbl_furia)

# el botón solo cuenta cuando la FURIA está llena; si no, ese sitio sigue siendo parte de las tiras
func _en_boton_furia(pos: Vector2) -> bool:
	return carga >= FURIA_NOTAS and not _en_furia(_ahora_toque()) and barra_f.get_global_rect().has_point(pos)

func _fallo() -> void:
	fallado = true
	jugando = false
	var tw := create_tween()
	tw.tween_property(musica, "volume_db", -40.0, 0.4)
	tw.tween_callback(musica.stop)
	_palabra("¡SIN ENERGÍA!", Color("ff4f5e"))
	await get_tree().create_timer(1.2).timeout
	_terminar(false)

func _fin_cancion() -> void:
	if not jugando:
		return
	_terminar(true)

func _terminar(ganado: bool) -> void:
	jugando = false
	musica.stop()
	if mundo:
		mundo.visible = false
	hud.visible = false
	terminado.emit(ganado, {"desfase": desfase, "pasos": pasos, "total": notas.size(), "combo": mejor, "notas": cuenta_notas, "puntos": puntos, "xp": xp, "estrellas": _estrellas_xp(), "modo": modo, "puerta": puerta})

# estrellas del modo dedos al terminar la canción, por XP
func _estrellas_xp() -> int:
	var base := float(notas.size() * int(NOTAS[0][3]))
	return 3 if xp >= base * XP_ESTRELLAS[1] else (2 if xp >= base * XP_ESTRELLAS[0] else 1)

func parar() -> void:
	jugando = false
	musica.stop()
	if mundo:
		mundo.visible = false
	hud.visible = false

# ---------------------------------------------------------------- toques (modo dedos)
func _input(ev: InputEvent) -> void:
	if not jugando or modo != "dedos":
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _en_boton_furia(ev.position):
				dedos_en[ev.index] = DEDO_BOTON
				_pulsar_furia()
				return
			var l := _tira_en(ev.position.x)
			dedos_en[ev.index] = l
			_tocar(l)
		else:
			dedos_en.erase(ev.index)
	elif ev is InputEventScreenDrag:
		if dedos_en.get(ev.index, -1) == DEDO_BOTON:
			return
		var l2 := _tira_en(ev.position.x)
		if dedos_en.get(ev.index, -1) != l2:
			dedos_en[ev.index] = l2
			pulsado[l2] = max(pulsado[l2], 0.6)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_SPACE:
			_pulsar_furia()
		var teclas := {KEY_D: 0, KEY_F: 1, KEY_J: 2, KEY_K: 3}
		if teclas.has(ev.keycode):
			dedos_en[100 + teclas[ev.keycode]] = teclas[ev.keycode]
			_tocar(teclas[ev.keycode])
	elif ev is InputEventKey and not ev.pressed:
		var teclas2 := {KEY_D: 0, KEY_F: 1, KEY_J: 2, KEY_K: 3}
		if teclas2.has(ev.keycode):
			dedos_en.erase(100 + teclas2[ev.keycode])

func _tira_en(x: float) -> int:
	var w := L * LW
	for l in L:
		var borde := cam.unproject_position(Vector3(-w / 2 + (l + 1) * LW, 0, 0)).x
		if x < borde:
			return l
	return L - 1

# Reglas de tiempo en un solo sitio (y probadas con herramientas/prueba_ritmo.gd):
# una nota solo se da por fallada cuando ya ha pasado todo su margen tardío, igual que el temprano.
func _vencida(n: Dictionary, t: float) -> bool:
	return n.hit == 0 and t - float(n.t) > NOTAS[4][1] * ventana

func _grado(d: float) -> int:
	for i in NOTAS.size():
		if abs(d) <= NOTAS[i][1] * ventana:
			return i
	return -1

func _tocar(l: int) -> void:
	pulsado[l] = 1.0
	var t := _ahora_toque()
	var mejor_n = null
	for n in notas:
		if n.hit != 0 or n.l != l:
			continue
		var d: float = abs(n.t - t)
		if d <= NOTAS[4][1] * ventana and (mejor_n == null or d < abs(mejor_n.t - t)):
			mejor_n = n
	if mejor_n != null:
		_acierto(mejor_n, mejor_n.t - t, not captura)
