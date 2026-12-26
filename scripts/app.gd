extends Node
# Toc Toc · la app (estilo Magic Tiles 3, en pixel claro): carga, inicio con lista de canciones,
# ficha de canción, pestañas, final y ajustes. La partida vive en juego.gd.

const WEB := "https://victormoreno172-sys.github.io/Toc-toc/"
const TINTA := Color("2a1450")       # texto y bordes
const ROSA := Color("ff5fa8")
const CIAN := Color("34e0d0")
const AMARILLO := Color("ffd23f")
const LILA := Color("a98bff")
const PAPEL := Color("fffaf2")
const ROJO := Color("ff4f5e")
const VERDE := Color("3ccf7a")
const CANCIONES := [["Himno de la Alegría", "Beethoven", "portada_ciudad"], ["Jingle Bells", "Tradicional", "portada_nieve"], ["Para Elisa", "Beethoven", "portada_playa"], ["El rey de la montaña", "Grieg", "portada_cerrojo"]]
const MUNDOS := ["Calle Neón", "Pueblo Nevado", "Playa del Sol"]
const PUERTAS_MUNDO := 12

var juego: Node3D
var capa: CanvasLayer
var raiz: Control
var p := {}               # pantallas y piezas
var pestana := "inicio"
var modo := "pies"
var dif := 1
var puerta := 1
var prog := ConfigFile.new()
var fuente: FontFile
var captura := {}

# ---------------------------------------------------------------- arranque
func _ready() -> void:
	fuente = load("res://fuentes/Silkscreen-Bold.ttf")
	prog.load("user://progreso.cfg")
	juego = load("res://scripts/juego.gd").new()
	add_child(juego)
	juego.terminado.connect(_final)
	juego.desfase = float(prog.get_value("p", "desfase_toque2", 0.0))
	capa = CanvasLayer.new()
	capa.layer = 5
	add_child(capa)
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tema := Theme.new()
	tema.default_font = fuente
	tema.default_font_size = 26
	raiz.theme = tema
	capa.add_child(raiz)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captura="):
			var c: PackedStringArray = a.substr(10).split(":")
			captura = {"que": c[0], "t": float(c[1]), "archivo": c[2]}
	_carga()
	_app()
	_aviso()
	if captura:
		_hacer_captura()
		return
	await get_tree().create_timer(1.6).timeout
	if not prog.get_value("p", "visto", false):
		prog.set_value("p", "visto", true)
		_guardar()
		modo = "pies"; dif = 0
		_jugar(1)
		_toast("No toques la pantalla: deja el móvil delante y pisa cuando la baldosa llegue a su casilla")
	else:
		_ir_app()
	_buscar_version()

func _hacer_captura() -> void:
	var q: String = captura.que
	var pc := 0
	var desde := -1.0
	if "#" in q:
		desde = float(q.split("#")[1])
		q = q.split("#")[0]
	if "@" in q:
		pc = int(q.split("@")[1])
		q = q.split("@")[0]
	if q in ["pies", "dedos"]:
		modo = q
		p.carga.visible = false
		juego.captura = {"t": captura.t, "archivo": captura.archivo}
		_jugar(pc if pc > 0 else (4 if captura.t > 40 else 1))
		juego.musica.seek(desde if desde >= 0 else captura.t - 1.0)
		return
	if q != "carga":
		_ir_app()
		if q in ["coleccion", "ligas", "amigos", "tienda"]:
			_pestana(q)
		if q == "ficha":
			_ficha(_nivel())
		if q == "final":
			_final(true, {"pasos": 256, "total": 256, "combo": 256, "notas": [230, 20, 6, 0, 0], "puntos": 24000, "modo": "pies", "puerta": 1})
	await get_tree().create_timer(captura.t).timeout
	get_viewport().get_texture().get_image().save_png(captura.archivo)
	get_tree().quit()

func _guardar() -> void:
	prog.save("user://progreso.cfg")

func _nivel(m := "") -> int:
	return int(prog.get_value("p", "nivel_" + (m if m else modo), 1))

func _num(k: String) -> int:
	return int(prog.get_value("p", k, 0))

func _sumar(k: String, n: int) -> void:
	prog.set_value("p", k, _num(k) + n)

func _estrellas(k: int, m := "") -> int:
	return int(prog.get_value("e", "%s_%d" % [m if m else modo, k], 0))

func _estrellas_total() -> int:
	var t := 0
	if prog.has_section("e"):
		for k in prog.get_section_keys("e"):
			t += int(prog.get_value("e", k, 0))
	return t

# ---------------------------------------------------------------- piezas pixel
func _lbl(txt: String, tam := 26, color := TINTA, borde := 0, borde_c := TINTA) -> Label:
	var l := Label.new()
	l.text = txt
	var ls := LabelSettings.new()
	ls.font = fuente; ls.font_size = tam; ls.font_color = color
	if borde > 0:
		ls.outline_size = borde; ls.outline_color = borde_c
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _caja(fondo: Color, borde := TINTA, grosor := 5, sombra := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fondo
	sb.border_color = borde
	sb.set_border_width_all(grosor)
	sb.set_corner_radius_all(10)
	sb.corner_detail = 2           # esquinas en escalón, como en el pixel art
	if sombra:
		sb.shadow_color = Color(TINTA, 0.35); sb.shadow_size = 1; sb.shadow_offset = Vector2(0, 7)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 14; sb.content_margin_bottom = 14
	return sb

func _panel(fondo := PAPEL, borde := TINTA) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _caja(fondo, borde))
	return pc

func _boton(txt: String, color := ROSA, texto := Color.WHITE, tam := 34, alto := 92, icono := "") -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, alto)
	b.add_theme_font_override("font", fuente)
	b.add_theme_font_size_override("font_size", tam)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, texto)
	b.add_theme_color_override("font_outline_color", TINTA)
	b.add_theme_constant_override("outline_size", 8 if texto == Color.WHITE else 0)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := _caja(color.darkened(0.12 if st == "pressed" else 0.0))
		if st == "pressed":
			sb.shadow_offset = Vector2(0, 2)
		sb.content_margin_top = 6; sb.content_margin_bottom = 12
		b.add_theme_stylebox_override(st, sb)
	if icono:
		b.icon = load("res://pixel/" + icono + ".png")
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", int(alto * 0.5))
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return b

func _ic(nombre: String, tam := 48) -> TextureRect:
	var t := TextureRect.new()
	var en_pixel := not (nombre.begins_with("portada_") or nombre in ["logo", "menu_fondo"])
	t.texture = load(("res://pixel/" if en_pixel else "res://arte/") + nombre + ".png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.custom_minimum_size = Vector2(tam, tam)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _portada(nombre: String, alto: int) -> TextureRect:
	var t := _ic(nombre, 0)
	t.custom_minimum_size = Vector2(alto, alto) if alto < 200 else Vector2(0, alto)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.clip_contents = true
	return t

func _fondo_menu() -> TextureRect:
	var f := TextureRect.new()
	f.texture = load("res://arte/menu_fondo.png")
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f

func _estrellas_fila(n: int, tam := 36) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	for i in 3:
		h.add_child(_ic("ic_estrella" if i < n else "ic_estrella_vacia", tam))
	return h

func _vbox(sep := 16) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

func _hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

func _expandir(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

# ---------------------------------------------------------------- carga
func _carga() -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(c)
	p.carga = c
	c.add_child(_fondo_menu())
	var logo := TextureRect.new()
	logo.texture = load("res://arte/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -310; logo.offset_right = 310; logo.offset_top = 230; logo.offset_bottom = 700
	c.add_child(logo)
	var pies_h := _hbox(60)
	pies_h.set_anchors_preset(Control.PRESET_CENTER)
	pies_h.offset_left = -220; pies_h.offset_right = 220; pies_h.offset_top = 0; pies_h.offset_bottom = 200
	pies_h.alignment = BoxContainer.ALIGNMENT_CENTER
	pies_h.add_child(_ic("pie_izq_feliz", 170)); pies_h.add_child(_ic("pie_der_feliz", 170))
	c.add_child(pies_h)
	var abajo := _vbox(14)
	abajo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	abajo.offset_left = -280; abajo.offset_right = 280; abajo.offset_top = -260; abajo.offset_bottom = -90
	c.add_child(abajo)
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 34)
	barra.add_theme_stylebox_override("background", _caja(PAPEL, TINTA, 5, false))
	var lleno := _caja(ROSA, TINTA, 5, false)
	lleno.content_margin_top = 0; lleno.content_margin_bottom = 0
	barra.add_theme_stylebox_override("fill", lleno)
	abajo.add_child(barra)
	create_tween().tween_property(barra, "value", 100.0, 1.4)
	var n := _lbl("Sube el volumen. Nunca juegues mientras conduces.", 20, TINTA)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	abajo.add_child(n)
	var b := _lbl("BICTORIOUS GAMES", 22, Color("6a4aa0"))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	abajo.add_child(b)

# ---------------------------------------------------------------- la app
func _app() -> void:
	var a := Control.new()
	a.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.visible = false
	raiz.add_child(a)
	p.app = a
	a.add_child(_fondo_menu())
	for k in ["inicio", "coleccion", "ligas", "amigos", "tienda"]:
		var s := ScrollContainer.new()
		s.set_anchors_preset(Control.PRESET_FULL_RECT)
		s.offset_top = 196; s.offset_bottom = -150
		s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		s.visible = false
		a.add_child(s)
		var m := MarginContainer.new()
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for lado in ["left", "right"]:
			m.add_theme_constant_override("margin_" + lado, 24)
		m.add_theme_constant_override("margin_top", 10)
		m.add_theme_constant_override("margin_bottom", 40)
		s.add_child(m)
		var v := _vbox(20)
		m.add_child(v)
		p["pag_" + k] = s
		p["v_" + k] = v
	# barra de arriba: avatar y nivel, monedas, diamantes y ajustes
	var top := MarginContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 190
	for lado in ["left", "right"]:
		top.add_theme_constant_override("margin_" + lado, 20)
	top.add_theme_constant_override("margin_top", 52)
	a.add_child(top)
	var fila := _hbox(10)
	top.add_child(fila)
	var yo := _panel()
	_expandir(yo)
	var yh := _hbox(12)
	var av := TextureRect.new(); av.texture = load("res://icon.png"); av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.custom_minimum_size = Vector2(60, 60); av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	yh.add_child(av)
	var yv := _vbox(4)
	p.lbl_nivel = _lbl("NIVEL 1", 24)
	yv.add_child(p.lbl_nivel)
	var xp := ProgressBar.new(); xp.show_percentage = false; xp.custom_minimum_size = Vector2(0, 16); xp.max_value = 3
	xp.add_theme_stylebox_override("background", _caja(Color("e8dcff"), TINTA, 3, false))
	var xl := _caja(CIAN, TINTA, 3, false); xl.content_margin_top = 0; xl.content_margin_bottom = 0
	xp.add_theme_stylebox_override("fill", xl)
	yv.add_child(xp); p.xp = xp
	_expandir(yv); yh.add_child(yv)
	yo.add_child(yh)
	fila.add_child(yo)
	for d in [["ic_moneda", "monedas"], ["ic_diamante", "diamantes"]]:
		var pill := _panel()
		var h := _hbox(6)
		h.add_child(_ic(d[0], 40))
		var l := _lbl("0", 26)
		h.add_child(l)
		pill.add_child(h)
		fila.add_child(pill)
		p["lbl_" + d[1]] = l
	var aj := _boton("", PAPEL, TINTA, 24, 84, "ic_engranaje")
	aj.custom_minimum_size = Vector2(84, 84)
	aj.pressed.connect(_ajustes)
	fila.add_child(aj)
	# pestañas de abajo
	var nav := PanelContainer.new()
	var sbn := StyleBoxFlat.new(); sbn.bg_color = PAPEL; sbn.border_color = TINTA; sbn.border_width_top = 6
	sbn.content_margin_bottom = 20; sbn.content_margin_top = 10
	nav.add_theme_stylebox_override("panel", sbn)
	nav.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nav.offset_top = -150
	a.add_child(nav)
	var nh := _hbox(0)
	nav.add_child(nh)
	p.nav = nh
	for d in [["tienda", "TIENDA", "ic_tienda"], ["coleccion", "COLECCIÓN", "ic_corona"], ["inicio", "INICIO", "ic_casa"], ["ligas", "LIGAS", "ic_trofeo"], ["amigos", "AMIGOS", "ic_amigos"]]:
		var b := Button.new()
		b.flat = true
		_expandir(b)
		b.custom_minimum_size = Vector2(0, 116)
		var v := _vbox(2); v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_preset(Control.PRESET_FULL_RECT); v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var marco := PanelContainer.new(); marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marco.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		marco.add_child(_ic(d[2], 58))
		v.add_child(marco)
		var l := _lbl(d[1], 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		b.add_child(v)
		b.pressed.connect(_pestana.bind(d[0]))
		b.set_meta("t", d[0]); b.set_meta("marco", marco)
		nh.add_child(b)
	_ficha_base()

func _ir_app() -> void:
	p.carga.visible = false
	p.app.visible = true
	if p.has("final"):
		p.final.visible = false
	_refrescar()
	_pestana(pestana)

func _pestana(t: String) -> void:
	pestana = t
	for k in ["inicio", "coleccion", "ligas", "amigos", "tienda"]:
		p["pag_" + k].visible = k == t
	for b in p.nav.get_children():
		var on: bool = b.get_meta("t") == t
		var marco: PanelContainer = b.get_meta("marco")
		var sb := _caja(AMARILLO if on else Color(0, 0, 0, 0), TINTA if on else Color(0, 0, 0, 0), 4, on)
		sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 4; sb.content_margin_bottom = 4
		marco.add_theme_stylebox_override("panel", sb)
	match t:
		"inicio": _llenar_inicio()
		"coleccion": _llenar_coleccion()
		"ligas": _llenar_ligas()
		"amigos": _llenar_amigos()
		"tienda": _llenar_tienda()

func _refrescar() -> void:
	var est := _estrellas_total()
	p.lbl_nivel.text = "NIVEL %d" % (1 + est / 3)
	p.xp.value = est % 3
	p.lbl_monedas.text = str(_num("monedas"))
	p.lbl_diamantes.text = str(_num("diamantes"))

func _limpiar(v: VBoxContainer) -> void:
	for c in v.get_children():
		v.remove_child(c)
		c.queue_free()

func _titulo(v: VBoxContainer, txt: String) -> void:
	var t := _lbl(txt, 44, Color.WHITE, 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)

func _texto(txt: String, tam := 22, color := Color("4a3478")) -> Label:
	var l := _lbl(txt, tam, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l

func _cambiar_modo(m: String) -> void:
	modo = m
	_refrescar()
	_llenar_inicio()

func _poner_dif(i: int, k: int) -> void:
	dif = i
	_ficha(k)

# ---------------------------------------------------------------- inicio: mundo y lista de canciones
func _llenar_inicio() -> void:
	var v: VBoxContainer = p.v_inicio
	_limpiar(v)
	var modos := _hbox(14)
	for m in ["pies", "dedos"]:
		var b := _boton("PIES" if m == "pies" else "DEDOS", CIAN if m == modo else PAPEL, TINTA, 30, 84, "ic_pie" if m == "pies" else "ic_piano")
		_expandir(b)
		b.pressed.connect(_cambiar_modo.bind(m))
		modos.add_child(b)
	v.add_child(modos)
	var atajos := _hbox(12)
	for d in [["RETO", "ic_reloj", "reto"], ["COFRE", "ic_cofre", "cofre"], ["PASE", "ic_entrada", "pase"]]:
		var b := _boton(d[0], PAPEL, TINTA, 22, 72, d[1])
		_expandir(b)
		b.pressed.connect(_atajo.bind(d[2]))
		atajos.add_child(b)
	v.add_child(atajos)
	# tarjeta del mundo
	var nivel := _nivel()
	var w: int = min(2, (nivel - 1) / PUERTAS_MUNDO)
	var mundo := _panel(TINTA, TINTA)
	var mv := _vbox(10)
	mv.add_child(_portada(["portada_ciudad", "portada_nieve", "portada_playa"][w], 240))
	mv.add_child(_lbl("MUNDO %d · %s" % [w + 1, MUNDOS[w].to_upper()], 30, Color.WHITE, 8))
	var hechas: int = clamp(nivel - 1 - w * PUERTAS_MUNDO, 0, PUERTAS_MUNDO)
	var pr := ProgressBar.new(); pr.show_percentage = false; pr.max_value = PUERTAS_MUNDO; pr.value = hechas; pr.custom_minimum_size = Vector2(0, 22)
	pr.add_theme_stylebox_override("background", _caja(Color("4a2a80"), Color.WHITE, 3, false))
	var pl := _caja(AMARILLO, Color.WHITE, 3, false); pl.content_margin_top = 0; pl.content_margin_bottom = 0
	pr.add_theme_stylebox_override("fill", pl)
	mv.add_child(pr)
	mv.add_child(_lbl("%d / %d PUERTAS ABIERTAS" % [hechas, PUERTAS_MUNDO], 20, Color("e8dcff")))
	mundo.add_child(mv)
	v.add_child(mundo)
	_titulo(v, "CANCIONES")
	for i in PUERTAS_MUNDO:
		v.add_child(_tarjeta_cancion(w * PUERTAS_MUNDO + i + 1, nivel))

func _tarjeta_cancion(k: int, nivel: int) -> PanelContainer:
	var c: Array = CANCIONES[(k - 1) % CANCIONES.size()]
	var jefe := k % 4 == 0
	var abierta := k <= nivel
	var t := _panel(PAPEL if abierta else Color("e6def5"), ROJO if jefe else TINTA)
	var h := _hbox(16)
	var portada := _portada(c[2], 120)
	if not abierta:
		portada.modulate = Color(0.55, 0.5, 0.65)
	h.add_child(portada)
	var v := _vbox(6)
	_expandir(v)
	var arriba := _hbox(8)
	arriba.add_child(_lbl("PUERTA %d" % k, 18, ROJO if jefe else Color("8a6ab8")))
	if jefe:
		var j := PanelContainer.new()
		var sj := _caja(ROJO, TINTA, 3, false); sj.content_margin_top = 0; sj.content_margin_bottom = 2; sj.content_margin_left = 8; sj.content_margin_right = 8
		j.add_theme_stylebox_override("panel", sj)
		j.add_child(_lbl("JEFE", 16, Color.WHITE))
		arriba.add_child(j)
	v.add_child(arriba)
	var nom := _lbl(c[0].to_upper(), 26)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(nom)
	v.add_child(_lbl(c[1], 18, Color("8a6ab8")))
	v.add_child(_estrellas_fila(_estrellas(k), 32))
	h.add_child(v)
	if abierta:
		var b := _boton("", ROSA if k == nivel else CIAN, Color.WHITE, 24, 96, "ic_jugar")
		b.custom_minimum_size = Vector2(96, 96)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_ficha.bind(k))
		h.add_child(b)
	else:
		var cand := _ic("ic_candado", 70)
		cand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(cand)
	t.add_child(h)
	return t

func _atajo(q: String) -> void:
	if q == "reto":
		_ficha(max(1, _nivel() - 1))
		_toast("Reto del día: termina sin ninguna nota mala")
	elif q == "cofre":
		var hoy := Time.get_date_string_from_system()
		if prog.get_value("p", "cofre", "") == hoy:
			_toast("Vuelve mañana a por otro cofre")
		else:
			prog.set_value("p", "cofre", hoy)
			_sumar("monedas", 50)
			_guardar(); _refrescar()
			_toast("¡+50 monedas!")
	else:
		_pestana("tienda")

# ---------------------------------------------------------------- otras pestañas
func _llenar_coleccion() -> void:
	var v: VBoxContainer = p.v_coleccion
	_limpiar(v)
	_titulo(v, "COLECCIÓN")
	var t := _panel(); var tv := _vbox(12)
	tv.add_child(_lbl("PIES", 30))
	var g := GridContainer.new(); g.columns = 3
	g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 12)
	for n in ["pie_izq_normal", "pie_der_normal", "pie_izq_feliz", "pie_der_feliz", "pie_izq_pisa", "pie_der_pisa"]:
		g.add_child(_expandir(_ic(n, 150)))
	tv.add_child(g)
	tv.add_child(_texto("Más pieles en el pase de temporada: calcetines, chanclas, pies de robot..."))
	t.add_child(tv); v.add_child(t)
	var e := _panel(); var ev := _vbox(12)
	ev.add_child(_lbl("ESCENARIOS", 30))
	var g2 := GridContainer.new(); g2.columns = 2
	g2.add_theme_constant_override("h_separation", 12); g2.add_theme_constant_override("v_separation", 12)
	for c in CANCIONES:
		var vv := _vbox(4)
		vv.add_child(_portada(c[2], 220))
		vv.add_child(_lbl(c[0].to_upper(), 16))
		g2.add_child(_expandir(vv))
	ev.add_child(g2)
	e.add_child(ev); v.add_child(e)

func _llenar_ligas() -> void:
	var v: VBoxContainer = p.v_ligas
	_limpiar(v)
	var med := _ic("liga_medalla1", 120)
	med.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(med)
	_titulo(v, "LIGA PLATA")
	var h := _hbox(8); h.alignment = BoxContainer.ALIGNMENT_CENTER
	var nombres := ["BRONCE", "PLATA", "ORO", "RUBÍ", "DIAMANTE"]
	for i in 5:
		var vv := _vbox(2)
		var ic := _ic("liga_trofeo%d" % i, 96 if i == 1 else 64)
		if i > 1:
			ic.modulate = Color(0.75, 0.7, 0.85)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vv.add_child(ic)
		var l := _lbl(nombres[i], 14, TINTA if i == 1 else Color("8a6ab8"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vv.add_child(l)
		h.add_child(vv)
	v.add_child(h)
	var t := _panel(); var tv := _vbox(10)
	tv.add_child(_lbl("ESTA SEMANA", 30))
	if modo == "pies":
		tv.add_child(_texto("Las ligas son de los mundos de dedos, donde se puede fallar. En pies llevas %d pasos bailados." % _num("pasos_total")))
	else:
		var filas := [["Marta", 4820], ["Pies Veloces", 4410], ["Laura", 3105], ["Dani", 1520], ["Uñita99", 820], ["TÚ", _num("semana")]]
		filas.sort_custom(func(x, y): return x[1] > y[1])
		for i in filas.size():
			var r := PanelContainer.new()
			var yo: bool = filas[i][0] == "TÚ"
			r.add_theme_stylebox_override("panel", _caja(AMARILLO if yo else Color(0, 0, 0, 0), TINTA if yo else Color(0, 0, 0, 0), 3, false))
			var rh := _hbox(14)
			rh.add_child(_lbl(str(i + 1), 26))
			rh.add_child(_expandir(_lbl(filas[i][0], 26)))
			rh.add_child(_lbl(str(filas[i][1]), 26))
			r.add_child(rh)
			tv.add_child(r)
	tv.add_child(_texto("30 jugadores. Los 10 primeros suben cada domingo. Rivales de ejemplo en esta versión.", 18))
	t.add_child(tv); v.add_child(t)

func _invitar() -> void:
	DisplayServer.clipboard_set("¡Juega conmigo a Toc Toc! " + WEB + "descargar/")
	_toast("Invitación copiada: pégala en WhatsApp")

func _llenar_amigos() -> void:
	var v: VBoxContainer = p.v_amigos
	_limpiar(v)
	_titulo(v, "AMIGOS")
	var t := _panel(); var tv := _vbox(12)
	tv.add_child(_lbl("INVITA Y GANÁIS 200", 28))
	var b := _boton("INVITAR", VERDE, Color.WHITE, 30, 88, "ic_amigos")
	b.pressed.connect(_invitar)
	tv.add_child(b)
	t.add_child(tv); v.add_child(t)
	var r := _panel(); var rv := _vbox(12)
	rv.add_child(_lbl("RETOS", 28))
	var rh := _hbox(12)
	rh.add_child(_expandir(_texto("Laura te reta: 14.200 puntos en Para Elisa", 22, TINTA)))
	var acc := _boton("ACEPTAR", ROSA, Color.WHITE, 22, 72)
	acc.pressed.connect(_ficha.bind(3))
	rh.add_child(acc)
	rv.add_child(rh)
	rv.add_child(_texto("Amigos de ejemplo en esta versión.", 18))
	r.add_child(rv); v.add_child(r)
	var bd := _panel(); var bv := _vbox(10)
	bv.add_child(_lbl("BANDAS · PRONTO", 28))
	bv.add_child(_texto("Hasta 5 amigos que suman pasos y notas juntos cada semana."))
	bd.add_child(bv); v.add_child(bd)

func _llenar_tienda() -> void:
	var v: VBoxContainer = p.v_tienda
	_limpiar(v)
	_titulo(v, "TIENDA")
	for d in [["PASE DE TEMPORADA", "pr_pase", "30 niveles con premios. Fila gratis para todos y fila de pago (2,99 €) con pieles y escenarios."],
			["COFRE DE PIELES", "pr_cofre", "Una piel de pies al azar. 500 monedas."],
			["PAQUETE DE DIAMANTES", "pr_diamantes", "Para abrir puertas sin esperar."],
			["QUITAR ANUNCIOS", "pr_corona", "Pago único: 3,99 €."]]:
		var t := _panel(); var h := _hbox(16)
		h.add_child(_ic(d[1], 90))
		var tv := _vbox(6); _expandir(tv)
		tv.add_child(_lbl(d[0], 24))
		tv.add_child(_texto(d[2], 18))
		h.add_child(tv)
		t.add_child(h); v.add_child(t)
	v.add_child(_texto("En esta versión de prueba no se puede comprar nada.", 18, TINTA))

# ---------------------------------------------------------------- ficha de canción
func _ficha_base() -> void:
	var f := Control.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.visible = false
	raiz.add_child(f)
	p.ficha = f
	var velo := ColorRect.new(); velo.color = Color(TINTA, 0.6); velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(_cerrar_ficha)
	f.add_child(velo)
	var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(c)
	var pan := _panel()
	pan.custom_minimum_size = Vector2(620, 0)
	c.add_child(pan)
	var v := _vbox(18)
	pan.add_child(v)
	p.ficha_v = v

func _cerrar_ficha(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
		p.ficha.visible = false

func _ficha(k: int) -> void:
	puerta = k
	var v: VBoxContainer = p.ficha_v
	_limpiar(v)
	var c: Array = CANCIONES[(k - 1) % CANCIONES.size()]
	v.add_child(_portada(c[2], 300))
	v.add_child(_lbl("PUERTA %d%s" % [k, " · JEFE: EL GRAN CERROJO" if k % 4 == 0 else ""], 20, ROJO if k % 4 == 0 else Color("8a6ab8")))
	var t := _lbl(c[0].to_upper(), 38)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(t)
	v.add_child(_lbl(c[1] + " · versión Toc Toc", 20, Color("8a6ab8")))
	v.add_child(_estrellas_fila(_estrellas(k), 44))
	v.add_child(_texto("PIES: no toques la pantalla. Deja el móvil delante y pisa al ritmo." if modo == "pies" else "DEDOS: toca las tiras a tiempo. Si fallas una nota, se acaba.", 20, TINTA))
	var h := _hbox(10)
	for i in 3:
		var b := _boton(["FÁCIL", "NORMAL", "DIFÍCIL"][i], CIAN if i == dif else PAPEL, TINTA, 22, 70)
		_expandir(b)
		b.pressed.connect(_poner_dif.bind(i, k))
		h.add_child(b)
	v.add_child(h)
	var j := _boton("¡JUGAR!", ROSA, Color.WHITE, 46, 110, "ic_jugar")
	j.pressed.connect(_jugar.bind(k))
	v.add_child(j)
	p.ficha.visible = true

# ---------------------------------------------------------------- partida y final
func _jugar(k: int) -> void:
	puerta = k
	p.ficha.visible = false
	p.app.visible = false
	p.carga.visible = false
	if p.has("final"):
		p.final.visible = false
	var c: Array = CANCIONES[(k - 1) % CANCIONES.size()]
	juego.titulo = (c[0] + " · " + c[1]).to_upper()
	juego.empezar(modo, k, dif)

func _otra_vez() -> void:
	_jugar(puerta)

func _final(ganado: bool, info: Dictionary) -> void:
	if info.has("desfase"):
		prog.set_value("p", "desfase_toque2", float(info.desfase))   # el ajuste automático del toque se guarda
	var nivel := _nivel()
	var sube := false
	var est := 0
	var monedas := int(info.puntos / 100)
	if ganado:
		var n: Array = info.notas
		var buenas: int = n[0] + n[1]
		est = 3 if buenas >= int(info.total * 0.9) else (2 if buenas >= int(info.total * 0.6) else 1)
		monedas += 20
		if est > _estrellas(puerta):
			prog.set_value("e", "%s_%d" % [modo, puerta], est)
		if est == 3:
			_sumar("diamantes", 1)
		if puerta == nivel:
			prog.set_value("p", "nivel_" + modo, nivel + 1)
			sube = true
	_sumar("monedas", monedas)
	if modo == "pies":
		_sumar("pasos_total", int(info.pasos))
	else:
		_sumar("semana", int(info.puntos))
	_guardar()
	if p.has("final"):
		p.final.queue_free()
	var f := Control.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(f)
	p.final = f
	f.add_child(_fondo_menu())
	var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.add_child(c)
	var pan := _panel()
	pan.custom_minimum_size = Vector2(620, 0)
	c.add_child(pan)
	var v := _vbox(18)
	pan.add_child(v)
	var titulo := "¡PUERTA ABIERTA!" if ganado else "¡HAS FALLADO!"
	if ganado and info.modo == "pies":
		titulo = "¡LO LOGRASTE!"
	var t := _lbl(titulo, 50, AMARILLO if ganado else ROJO, 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if ganado:
		var ef := _estrellas_fila(est, 90)
		ef.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(ef)
	var grande := _lbl(str(info.pasos), 96, ROSA, 12)
	grande.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(grande)
	var sub := _lbl("PASOS" if info.modo == "pies" else "NOTAS DE %d" % info.total, 26)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	if ganado and info.modo == "pies":
		var q := _lbl("¿CUÁNTOS HAS HECHO TÚ?", 28, CIAN, 8)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(q)
	if ganado:
		var cofre := _ic("pr_cofre_abierto" if est == 3 else "pr_monedas", 150)
		cofre.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(cofre)
	var premios := _hbox(10); premios.alignment = BoxContainer.ALIGNMENT_CENTER
	premios.add_child(_ic("ic_moneda", 48)); premios.add_child(_lbl("+%d" % monedas, 30))
	if est == 3:
		premios.add_child(_ic("ic_diamante", 48)); premios.add_child(_lbl("+1", 30))
	v.add_child(premios)
	if sube:
		var s := _lbl("¡PUERTA %d DESBLOQUEADA!" % (puerta + 1), 22, VERDE)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
	if not ganado:
		var s2 := _texto("Para abrir la puerta hay que llegar al final sin fallar ninguna nota.", 20, TINTA)
		s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s2)
	var sig := _boton("SIGUIENTE" if ganado else "VOLVER", VERDE if ganado else CIAN, Color.WHITE, 36, 100)
	sig.pressed.connect(_ir_app)
	v.add_child(sig)
	var h := _hbox(12)
	var otra := _boton("OTRA VEZ", PAPEL, TINTA, 26, 84)
	_expandir(otra)
	otra.pressed.connect(_otra_vez)
	h.add_child(otra)
	var comp := _boton("COMPARTIR", PAPEL, TINTA, 26, 84)
	_expandir(comp)
	comp.pressed.connect(_compartir.bind(int(info.pasos)))
	h.add_child(comp)
	v.add_child(h)

func _compartir(n: int) -> void:
	DisplayServer.clipboard_set("He hecho %d pasos en Toc Toc. ¿Cuántos haces tú? %s" % [n, WEB + "descargar/"])
	_toast("Copiado: pégalo donde quieras")

# ---------------------------------------------------------------- ajustes, avisos y versión
func _borrar() -> void:
	prog = ConfigFile.new()
	prog.set_value("p", "visto", true)
	_guardar()
	_refrescar()
	_pestana(pestana)
	_toast("Progreso borrado")

func _ajustes() -> void:
	var a := Control.new(); a.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(a)
	var velo := ColorRect.new(); velo.color = Color(TINTA, 0.6); velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.add_child(velo)
	var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.add_child(c)
	var pan := _panel(); pan.custom_minimum_size = Vector2(600, 0)
	c.add_child(pan)
	var v := _vbox(20)
	pan.add_child(v)
	var t := _lbl("AJUSTES", 44); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(_texto("PIES: deja el móvil delante y pisa al ritmo, sin tocar la pantalla. DEDOS: 4 tiras (también teclas D F J K).", 20, TINTA))
	v.add_child(_texto("El ritmo se ajusta solo: toca al ritmo de la música y, a los pocos toques, la baldosa, el sonido y el ¡PERFECTO! van a la vez.", 18, Color("8a6ab8")))
	var r := _boton("BORRAR PROGRESO", PAPEL, ROJO, 24, 80)
	r.pressed.connect(_borrar)
	v.add_child(r)
	var ver := _lbl("VERSIÓN %d · BICTORIOUS GAMES" % _mi_version(), 18, Color("8a6ab8"))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ver)
	var b := _boton("VOLVER", AMARILLO, TINTA, 32, 90)
	b.pressed.connect(a.queue_free)
	v.add_child(b)

# Ajustar ritmo (como en los juegos de ritmo de verdad): suenan 16 golpes y tocas a la vez.
# La diferencia media entre tus toques y los golpes es el retraso de tu móvil o tus auriculares.
const CLIC_BPM := 100.0
var cal: Dictionary = {}

func _calibrar() -> void:
	var c := Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(c)
	var velo := ColorRect.new(); velo.color = Color(TINTA, 0.85); velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(velo)
	var v := _vbox(24); v.set_anchors_preset(Control.PRESET_CENTER); v.offset_left = -300; v.offset_right = 300; v.offset_top = -380; v.offset_bottom = 380
	c.add_child(v)
	var t := _lbl("AJUSTAR RITMO", 40, Color.WHITE, 10); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var e := _texto("Toca el botón justo cuando suene cada golpe. Con los auriculares que uses para jugar.", 22, Color("e8dcff"))
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(e)
	var b := _boton("TOC", ROSA, Color.WHITE, 70, 300)
	v.add_child(b)
	var info := _lbl("", 24, Color.WHITE); info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var jp := AudioStreamPlayer.new(); jp.stream = load("res://musica/clic.ogg"); c.add_child(jp)
	cal = {"capa": c, "jugador": jp, "toques": [], "info": info}
	b.button_down.connect(_toque_cal)
	jp.finished.connect(_fin_cal)
	jp.play()
	info.text = "Escucha y toca..."

func _toque_cal() -> void:
	var jp: AudioStreamPlayer = cal.jugador
	var t := jp.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var B := 60.0 / CLIC_BPM
	var k: float = round((t - 1.0) / B)
	if k < 2 or k > 15:      # los dos primeros golpes son para coger el ritmo
		return
	cal.toques.append(t - (1.0 + k * B))
	cal.info.text = "%d / 14" % cal.toques.size()

func _fin_cal() -> void:
	var tq: Array = cal.toques
	if tq.size() < 6:
		cal.info.text = "Pocos toques. Vuelve a intentarlo."
		await get_tree().create_timer(1.6).timeout
		cal.capa.queue_free()
		return
	tq.sort()
	var med: float = tq[tq.size() / 2]
	prog.set_value("p", "desfase", med)
	_guardar()
	juego.desfase = med
	cal.capa.queue_free()
	_toast("Ritmo ajustado: %+d ms" % int(round(med * 1000)))

func _aviso() -> void:
	var pan := _panel(AMARILLO)
	pan.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pan.offset_left = -320; pan.offset_right = 320; pan.offset_top = -330; pan.offset_bottom = -200
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _lbl("", 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	pan.add_child(l)
	pan.visible = false
	capa.add_child(pan)
	p.aviso = pan
	p.aviso_l = l

func _toast(t: String) -> void:
	var pan: PanelContainer = p.aviso
	p.aviso_l.text = t
	pan.visible = true
	pan.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(pan, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pan.hide)

func _mi_version() -> int:
	var v = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	return int(v.get("build", 0)) if v is Dictionary else 0

func _abrir_descarga() -> void:
	OS.shell_open(WEB + "descargar/")

func _buscar_version() -> void:
	# las actualizaciones se bajan solas al abrir (scripts/arranque.gd); aquí solo se avisa si hace falta
	# instalar una APK nueva porque cambió algo del motor
	if Engine.has_meta("apk_nueva"):
		var b := _boton("INSTALA LA VERSIÓN NUEVA", VERDE, Color.WHITE, 26, 84)
		b.set_anchors_preset(Control.PRESET_CENTER_TOP)
		b.offset_left = -300; b.offset_right = 300; b.offset_top = 230; b.offset_bottom = 314
		b.pressed.connect(_abrir_descarga)
		raiz.add_child(b)

func _version_lista(_r: int, codigo: int, _h: PackedStringArray, cuerpo: PackedByteArray, mia: int) -> void:
	if codigo != 200:
		return
	var w = JSON.parse_string(cuerpo.get_string_from_utf8())
	if w is Dictionary and int(w.get("build", 0)) > mia:
		var b := _boton("¡ACTUALIZAR!", VERDE, Color.WHITE, 30, 84)
		b.set_anchors_preset(Control.PRESET_CENTER_TOP)
		b.offset_left = -200; b.offset_right = 200; b.offset_top = 230; b.offset_bottom = 314
		b.pressed.connect(_abrir_descarga)
		raiz.add_child(b)
