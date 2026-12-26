extends SceneTree
# Juega solo una partida de dedos con toques humanos simulados, para grabarla en vídeo:
#   godot --path . -s herramientas/demo_furia.gd --write-movie /tmp/demo.avi --fixed-fps 30 --resolution 720x1560 -- PUERTA DIFICULTAD [SEGUNDOS]
# Falla a propósito unas notas (FALLOS, por orden) para que se vea bajar la energía.
const FALLOS := [18, 19, 47, 48, 49, 120]
var app
var plan := {}
var suelta := {}
var hasta := 0.0
var furias := 0
var visto := -1

func _initialize() -> void:
	seed(3)
	var a := OS.get_cmdline_user_args()
	app = load("res://escenas/main.tscn").instantiate()
	app.captura = {"que": "carga", "t": 9999.0, "archivo": ""}   # que no salte solo al menú
	root.add_child(app)
	hasta = float(a[2]) if a.size() > 2 else 0.0
	await create_timer(0.3).timeout
	app.modo = "dedos"; app.dif = int(a[1])
	app._jugar(int(a[0]))
	var j = app.juego
	var orden := 0
	var ult := -1.0
	for n in j.notas:
		if n.t != ult:
			orden += 1
		ult = n.t
		plan[n] = 99.0 if orden in FALLOS else clamp(randfn(0.0, 0.028), -0.1, 0.1)
	j.terminado.connect(func(g, i):
		print("FIN ganado=%s xp=%d base=%d estrellas=%d notas=%s combo=%d furias=%d monedas_base=%d" % [g, i.xp, i.total * 100, i.estrellas, i.notas, i.combo, furias, i.puntos])
		await create_timer(3.0).timeout
		quit())

func _process(_dt: float) -> bool:
	if app == null or not app.juego.jugando or plan.is_empty():
		return false
	var j = app.juego
	var t: float = j._ahora_toque()
	if hasta > 0 and t > hasta:
		return true
	for l in suelta.keys():
		if t > suelta[l]:
			j.dedos_en.erase(200 + l); suelta.erase(l)
	for n in j.notas:
		if n.hit == 0 and plan[n] < 50 and t >= n.t + plan[n]:
			j.dedos_en[200 + n.l] = n.l
			suelta[n.l] = n.t + (n.h + 0.08 if n.h > 0 else 0.08)
			j._tocar(n.l)
	# el botón se pulsa con un toque de verdad, en su sitio de la pantalla
	if j.carga >= j.FURIA_NOTAS and not j._en_furia(t) and int(t) != visto:
		visto = int(t)
		for ap in [true, false]:
			var e := InputEventScreenTouch.new()
			e.index = 5; e.pressed = ap; e.position = j.barra_f.get_global_rect().get_center()
			root.push_input(e, true)
		if j._en_furia(t):
			furias += 1
			print("FURIA en el segundo %.1f, energía %.2f" % [t, j.energia])
	return false
