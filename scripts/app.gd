extends Node
# Toc Toc · la app: carga, mapa de puertas, pestañas, ficha de canción y final.
# La partida en 3D vive en juego.gd; esta parte la abre y recibe el resultado.

const WEB := "https://victormoreno172-sys.github.io/Toc-toc/"
const MORADO := Color("1b0d3a")
const ROSA := Color("ff5fa8")
const AMARILLO := Color("ffd23f")
const TURQUESA := Color("34e0d0")
const CREMA := Color("fff6e9")
# puertas dibujadas en el mapa (posición en la imagen, de 0 a 1)
const PUERTAS := [[.5, .919], [.2275, .833], [.8095, .815], [.3677, .692], [.209, .64], [.5728, .577], [.553, .482], [.7937, .428], [.3704, .391], [.2553, .419], [.6614, .331], [.5, .24]]
const MUNDOS := {"pies": ["Pasolandia", "La Cocina de la Abuela", "La Calle de las Farolas"], "dedos": ["La Freidora Feliz", "La Lavadora Loca", "El Valle de los Dinos"]}
const VECINOS := [["Pinrel", "p_ola"], ["Talón", "t_ola"], ["Juanete", "v1"], ["Uñita", "v2"], ["Calcetín", "v3"], ["Tobillo", "v5"], ["Dedo Gordo", "v6"], ["Chancla", "v4"]]
const CANCIONES := [["Himno de la Alegría", "Beethoven · versión Toc Toc"], ["Jingle Bells", "Tradicional · versión Toc Toc"], ["Para Elisa", "Beethoven · versión bailable"], ["El rey de la montaña", "Grieg · pelea de jefe"]]

var juego: Node3D
var capa: CanvasLayer
var raiz: Control
var pantallas := {}
var pestana := "jugar"
var modo := "pies"
var dif := 1
var puerta := 1
var prog := ConfigFile.new()
var f_titulo: FontFile
var f_texto: FontFile
var mapa_scroll: ScrollContainer
var lbl_yo: Label
var lbl_monedas: Label
var boton_jugar: Button
var ficha: Control
var aviso: Label
var captura := {}

# ---------------------------------------------------------------- arranque
func _ready() -> void:
	f_titulo = load("res://fuentes/LilitaOne.ttf")
	f_texto = load("res://fuentes/Nunito.ttf")
	prog.load("user://progreso.cfg")
	juego = load("res://scripts/juego.gd").new()
	add_child(juego)
	juego.terminado.connect(_final)
	capa = CanvasLayer.new()
	capa.layer = 5
	add_child(capa)
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tema := Theme.new()
	tema.default_font = f_texto
	tema.default_font_size = 28
	raiz.theme = tema
	capa.add_child(raiz)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captura="):
			var p: PackedStringArray = a.substr(10).split(":")
			captura = {"que": p[0], "t": float(p[1]), "archivo": p[2]}
	_carga()
	_app()
	_ficha()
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
		_toast("No toques la pantalla: deja el móvil delante y pisa con los pies cuando el regalo caiga en el aro")
	else:
		_ir_app()
	_buscar_version()

func _hacer_captura() -> void:
	var q: String = captura.que
	var puerta_c := 0
	if "@" in q:
		puerta_c = int(q.split("@")[1])
		q = q.split("@")[0]
	if q in ["pies", "dedos"]:
		modo = q
		pantallas.carga.visible = false
		juego.captura = {"t": captura.t, "archivo": captura.archivo}
		_jugar(puerta_c if puerta_c > 0 else (4 if captura.t > 40 else 1))
		juego.musica.seek(captura.t - 1.0)
		return
	if q != "carga":
		_ir_app()
		if q in ["coleccion", "ligas", "amigos", "tienda"]:
			_pestana(q)
		if q == "ficha":
			_abrir_ficha(_nivel())
		if q == "final":
			_final(true, {"pasos": 112, "total": 112, "combo": 112, "notas": [100, 10, 2, 0, 0], "puntos": 11000, "modo": "pies", "puerta": 1})
	await get_tree().create_timer(captura.t).timeout
	get_viewport().get_texture().get_image().save_png(captura.archivo)
	get_tree().quit()

func _guardar() -> void:
	prog.save("user://progreso.cfg")

func _nivel(m := "") -> int:
	return int(prog.get_value("p", "nivel_" + (m if m else modo), 1))

func _monedas() -> int:
	return int(prog.get_value("p", "monedas", 0))

func _vecinos() -> Array:
	return prog.get_value("p", "vecinos", [0, 1])

# ---------------------------------------------------------------- piezas de interfaz
func _lbl(txt: String, tam := 28, color := Color.WHITE, titulo := false, borde := 0) -> Label:
	var l := Label.new()
	l.text = txt
	var ls := LabelSettings.new()
	ls.font = f_titulo if titulo else f_texto
	ls.font_size = tam
	ls.font_color = color
	if borde > 0:
		ls.outline_size = borde
		ls.outline_color = MORADO
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _caja(color: Color, radio := 28, borde := Color(0, 0, 0, 0), grosor := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radio)
	if grosor > 0:
		sb.border_color = borde
		sb.set_border_width_all(grosor)
	sb.content_margin_left = 24; sb.content_margin_right = 24; sb.content_margin_top = 18; sb.content_margin_bottom = 18
	return sb

func _boton(txt: String, color := AMARILLO, texto := MORADO, tam := 40, alto := 100) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, alto)
	b.add_theme_font_override("font", f_titulo)
	b.add_theme_font_size_override("font_size", tam)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, texto)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := _caja(color.darkened(0.15 if st == "pressed" else 0.0), 999, MORADO.darkened(0.3), 5)
		sb.shadow_color = Color(0.04, 0.02, 0.12, 0.85); sb.shadow_offset = Vector2(0, 8 if st != "pressed" else 2); sb.shadow_size = 1
		b.add_theme_stylebox_override(st, sb)
	return b

func _icono(nombre: String, tam := 44) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://arte/" + nombre + ".png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(tam, tam)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _tarjeta(titulo: String, icono := "") -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _caja(Color(1, 1, 1, 0.08), 28, Color(1, 1, 1, 0.14), 3))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	if icono:
		h.add_child(_icono(icono, 52))
	var t := _lbl(titulo, 36, Color.WHITE, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	v.add_child(h)
	v.set_meta("panel", p)
	return v

func _nota(txt: String) -> Label:
	var l := _lbl(txt, 24, Color(1, 1, 1, 0.7))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l

func _fondo_morado() -> ColorRect:
	var c := ColorRect.new()
	c.color = MORADO
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

# ---------------------------------------------------------------- carga
func _carga() -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(c)
	pantallas.carga = c
	var f := TextureRect.new()
	f.texture = load("res://arte/fondo_carga.jpg")
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	c.add_child(f)
	var logo := TextureRect.new()
	logo.texture = load("res://arte/logo_marco.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -230; logo.offset_right = 230; logo.offset_top = 50; logo.offset_bottom = 510
	c.add_child(logo)
	var t := _lbl("TOC\nTOC", 104, ROSA, true, 18)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.label_settings.line_spacing = -30
	t.set_anchors_preset(Control.PRESET_CENTER_TOP)
	t.offset_left = -230; t.offset_right = 230; t.offset_top = 120; t.offset_bottom = 380
	c.add_child(t)
	var cinta := _lbl("¡Llama a ritmo!", 32, Color("b8245a"), true)
	cinta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cinta.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cinta.offset_left = -230; cinta.offset_right = 230; cinta.offset_top = 378; cinta.offset_bottom = 425
	c.add_child(cinta)
	var abajo := PanelContainer.new()
	abajo.add_theme_stylebox_override("panel", _caja(Color(0.1, 0.05, 0.23, 0.85), 30))
	abajo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	abajo.offset_left = -300; abajo.offset_right = 300; abajo.offset_top = -230; abajo.offset_bottom = -50
	c.add_child(abajo)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	abajo.add_child(v)
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 22)
	barra.add_theme_stylebox_override("background", _caja(Color(1, 1, 1, 0.15), 99))
	var lleno := _caja(AMARILLO, 99); lleno.content_margin_top = 0; lleno.content_margin_bottom = 0
	barra.add_theme_stylebox_override("fill", lleno)
	v.add_child(barra)
	create_tween().tween_property(barra, "value", 100.0, 1.4)
	var n := _lbl("Abriendo Pasolandia… Sube el volumen. Y nunca juegues mientras conduces.", 22, Color(1, 1, 1, 0.8))
	n.autowrap_mode = TextServer.AUTOWRAP_WORD
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var b := _lbl("BICTORIOUS GAMES", 20, Color(1, 1, 1, 0.6), true)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)

# ---------------------------------------------------------------- la app
func _app() -> void:
	var a := Control.new()
	a.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.visible = false
	raiz.add_child(a)
	pantallas.app = a
	a.add_child(_fondo_morado())
	# contenido de cada pestaña
	var cont := Control.new()
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.add_child(cont)
	pantallas.contenido = cont
	_pest_jugar(cont)
	_pest_coleccion(cont)
	_pest_ligas(cont)
	_pest_amigos(cont)
	_pest_tienda(cont)
	# barra de arriba
	var top := PanelContainer.new()
	var sbt := StyleBoxFlat.new(); sbt.bg_color = Color(0.1, 0.05, 0.23, 0.92)
	sbt.content_margin_left = 20; sbt.content_margin_right = 20; sbt.content_margin_top = 44; sbt.content_margin_bottom = 14
	top.add_theme_stylebox_override("panel", sbt)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	a.add_child(top)
	var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", 12)
	top.add_child(tv)
	var fila := HBoxContainer.new(); fila.add_theme_constant_override("separation", 12)
	tv.add_child(fila)
	var yo := PanelContainer.new(); yo.add_theme_stylebox_override("panel", _caja(Color(1, 1, 1, 0.1), 99))
	yo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_yo = _lbl("", 24, Color.WHITE)
	lbl_yo.clip_text = true
	yo.add_child(lbl_yo)
	fila.add_child(yo)
	var mon := PanelContainer.new(); mon.add_theme_stylebox_override("panel", _caja(Color(1, 1, 1, 0.1), 99))
	var mh := HBoxContainer.new(); mh.add_child(_icono("i_moneda", 36))
	lbl_monedas = _lbl("0", 26, AMARILLO, true)
	mh.add_child(lbl_monedas); mon.add_child(mh)
	fila.add_child(mon)
	var aj := _boton("⚙", Color(1, 1, 1, 0.15), Color.WHITE, 34, 70)
	aj.custom_minimum_size = Vector2(70, 70)
	aj.pressed.connect(_ajustes)
	fila.add_child(aj)
	var mundos := HBoxContainer.new(); mundos.add_theme_constant_override("separation", 12)
	tv.add_child(mundos)
	for m in ["pies", "dedos"]:
		var b := _boton("👣 Mundos de pies" if m == "pies" else "🎹 Mundos de dedos", TURQUESA if m == modo else Color(1, 1, 1, 0.12), MORADO if m == modo else Color.WHITE, 28, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): modo = m; _refrescar())
		b.set_meta("m", m)
		mundos.add_child(b)
	pantallas.mundos = mundos
	# barra de pestañas
	var nav := PanelContainer.new()
	var sbn := StyleBoxFlat.new(); sbn.bg_color = Color("120830"); sbn.border_color = Color(1, 1, 1, 0.1); sbn.border_width_top = 3
	sbn.content_margin_bottom = 18; sbn.content_margin_top = 8
	nav.add_theme_stylebox_override("panel", sbn)
	nav.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nav.offset_top = -150
	a.add_child(nav)
	var nh := HBoxContainer.new()
	nav.add_child(nh)
	for p in [["tienda", "Tienda", "i_cofre"], ["coleccion", "Colección", "i_corona"], ["jugar", "Jugar", ""], ["ligas", "Ligas", "i_trofeo"], ["amigos", "Amigos", "i_corazon"]]:
		var b := Button.new()
		b.flat = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 120)
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_END
		v.set_anchors_preset(Control.PRESET_FULL_RECT); v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if p[2]:
			v.add_child(_icono(p[2], 62))
		else:
			var r := PanelContainer.new(); r.add_theme_stylebox_override("panel", _caja(AMARILLO, 999, Color("120830"), 6))
			r.custom_minimum_size = Vector2(96, 96); r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pl := _lbl("▶", 40, MORADO, true); pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			r.add_child(pl); v.add_child(r)
		var l := _lbl(p[1], 22, Color("d9ccea"), false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		b.add_child(v)
		b.pressed.connect(func(): _pestana(p[0]))
		b.set_meta("t", p[0]); b.set_meta("l", l)
		nh.add_child(b)
	pantallas.nav = nh
	# botón grande de jugar
	boton_jugar = _boton("¡JUGAR!", ROSA, Color.WHITE, 58, 120)
	boton_jugar.add_theme_color_override("font_outline_color", Color("8a1050"))
	boton_jugar.add_theme_constant_override("outline_size", 10)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := _caja(ROSA.darkened(0.15 if st == "pressed" else 0.0), 999, AMARILLO, 7)
		sb.shadow_color = Color(0.04, 0.02, 0.12, 0.85); sb.shadow_offset = Vector2(0, 10); sb.shadow_size = 1
		boton_jugar.add_theme_stylebox_override(st, sb)
	boton_jugar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boton_jugar.offset_left = -250; boton_jugar.offset_right = 250; boton_jugar.offset_top = -300; boton_jugar.offset_bottom = -175
	boton_jugar.pressed.connect(func(): _abrir_ficha(_nivel()))
	a.add_child(boton_jugar)

func _ir_app() -> void:
	pantallas.carga.visible = false
	pantallas.app.visible = true
	_refrescar()
	_pestana("jugar")

func _pestana(t: String) -> void:
	pestana = t
	for k in ["jugar", "coleccion", "ligas", "amigos", "tienda"]:
		pantallas["p_" + k].visible = k == t
	for b in pantallas.nav.get_children():
		(b.get_meta("l") as Label).label_settings.font_color = AMARILLO if b.get_meta("t") == t else Color("d9ccea")
	boton_jugar.visible = t == "jugar"
	if t == "coleccion":
		_llenar_coleccion()
	if t == "ligas":
		_llenar_liga()

func _refrescar() -> void:
	var pasos_total := int(prog.get_value("p", "pasos_total", 0))
	lbl_yo.text = ("Pies · %d pasos bailados" % pasos_total) if modo == "pies" else ("Dedos · puerta %d · %d vecinos" % [_nivel(), _vecinos().size()])
	lbl_monedas.text = str(_monedas())
	for b in pantallas.mundos.get_children():
		var on: bool = b.get_meta("m") == modo
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := _caja(TURQUESA if on else Color(1, 1, 1, 0.12), 999, MORADO.darkened(0.3), 5)
			b.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, MORADO if on else Color.WHITE)
	_llenar_mapa()

# ---------------------------------------------------------------- pestaña Jugar: el mapa
func _pest_jugar(cont: Control) -> void:
	var p := Control.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.add_child(p)
	pantallas.p_jugar = p
	mapa_scroll = ScrollContainer.new()
	mapa_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	mapa_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mapa_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	p.add_child(mapa_scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mapa_scroll.add_child(v)
	pantallas.mapa = v
	# botones flotantes: reto, cofre y pase
	var f := VBoxContainer.new()
	f.add_theme_constant_override("separation", 18)
	f.position = Vector2(16, 300)
	p.add_child(f)
	for d in [["Reto", "i_reloj"], ["Cofre", "i_cofre"], ["Pase", "i_entrada"]]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(104, 104)
		var sb := _caja(Color(0.1, 0.05, 0.23, 0.88), 999, AMARILLO, 5)
		sb.content_margin_top = 4; sb.content_margin_bottom = 4
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		var vv := VBoxContainer.new(); vv.alignment = BoxContainer.ALIGNMENT_CENTER; vv.set_anchors_preset(Control.PRESET_FULL_RECT); vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vv.add_theme_constant_override("separation", 0)
		vv.add_child(_icono(d[1], 54))
		var l := _lbl(d[0], 18, Color.WHITE, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vv.add_child(l)
		b.add_child(vv)
		b.pressed.connect(func(): _flotante(d[0]))
		f.add_child(b)

func _flotante(q: String) -> void:
	if q == "Reto":
		_abrir_ficha(max(1, _nivel() - 1))
		_toast("Reto del día: sin ninguna nota mala")
	elif q == "Cofre":
		var hoy := Time.get_date_string_from_system()
		if prog.get_value("p", "cofre", "") == hoy:
			_toast("Vuelve mañana a por otro cofre")
		else:
			prog.set_value("p", "cofre", hoy)
			prog.set_value("p", "monedas", _monedas() + 50)
			_guardar(); _refrescar()
			_toast("¡+50 monedas!")
	else:
		_pestana("tienda")

func _llenar_mapa() -> void:
	var v: VBoxContainer = pantallas.mapa
	for c in v.get_children():
		c.queue_free()
	var ancho: float = get_viewport().get_visible_rect().size.x
	var alto := ancho * 1344.0 / 756.0
	var nivel := _nivel()
	var actual: Control = null
	for w in [2, 1, 0]:
		var abierto: bool = w * 12 < nivel
		var mundo := Control.new()
		mundo.custom_minimum_size = Vector2(ancho, alto)
		v.add_child(mundo)
		var img := TextureRect.new()
		img.texture = load("res://arte/mapa.jpg")
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_SCALE
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not abierto:
			img.modulate = Color(0.5, 0.45, 0.6)
		mundo.add_child(img)
		if abierto:
			for i in PUERTAS.size():
				var k: int = w * 12 + i + 1
				var b := _puerta(k, nivel)
				var tam: float = 110.0 if i == 11 else 88.0
				b.position = Vector2(PUERTAS[i][0] * ancho - tam / 2, PUERTAS[i][1] * alto - tam / 2)
				b.size = Vector2(tam, tam)
				mundo.add_child(b)
				if k == nivel:
					actual = b
					var yo := _icono("p_ola" if modo == "pies" else "t_ola", 100)
					yo.position = Vector2(tam / 2 - 50, -92)
					b.add_child(yo)
					var tw := yo.create_tween().set_loops()
					tw.tween_property(yo, "position:y", -108.0, 0.35).set_trans(Tween.TRANS_SINE)
					tw.tween_property(yo, "position:y", -92.0, 0.35).set_trans(Tween.TRANS_SINE)
		else:
			var cerr := PanelContainer.new()
			cerr.add_theme_stylebox_override("panel", _caja(Color(0.1, 0.05, 0.23, 0.92), 34, AMARILLO, 5))
			cerr.set_anchors_preset(Control.PRESET_CENTER)
			cerr.offset_left = -250; cerr.offset_right = 250; cerr.offset_top = -130; cerr.offset_bottom = 130
			var cv := VBoxContainer.new(); cv.alignment = BoxContainer.ALIGNMENT_CENTER
			cv.add_child(_icono("i_candado", 90))
			var t := _lbl(MUNDOS[modo][w], 40, Color.WHITE, true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(t)
			var s := _lbl("Se abre al pasar la puerta %d" % (w * 12), 24, Color(1, 1, 1, 0.8)); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(s)
			cerr.add_child(cv)
			mundo.add_child(cerr)
		# cinta con el nombre del mundo
		var cinta := TextureRect.new()
		cinta.texture = load("res://arte/k_cinta.png")
		cinta.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cinta.stretch_mode = TextureRect.STRETCH_SCALE
		cinta.size = Vector2(ancho * 0.8, 110)
		cinta.position = Vector2(ancho * 0.1, alto * 0.015)
		cinta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mundo.add_child(cinta)
		var nt := _lbl("Mundo %d · %s" % [w + 1, MUNDOS[modo][w]], 30, Color.WHITE, true, 6)
		nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nt.size = Vector2(ancho * 0.8, 70); nt.position = Vector2(ancho * 0.1, alto * 0.015 + 7)
		mundo.add_child(nt)
	# hueco para el botón y las pestañas
	var hueco := Control.new(); hueco.custom_minimum_size = Vector2(0, 330)
	v.add_child(hueco)
	if actual:
		await get_tree().process_frame
		await get_tree().process_frame
		var y: float = actual.get_parent().position.y + actual.position.y
		mapa_scroll.scroll_vertical = int(y - get_viewport().get_visible_rect().size.y * 0.55)

func _puerta(k: int, nivel: int) -> Button:
	var b := Button.new()
	var hecha := k < nivel
	var ahora := k == nivel
	var color := CREMA if hecha else (ROSA if ahora else Color(1, 1, 1, 0.85))
	var borde := Color("ff4f5e") if k % 4 == 0 else Color("0b0520")
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := _caja(color, 999, borde, 7)
		sb.content_margin_left = 0; sb.content_margin_right = 0; sb.content_margin_top = 0; sb.content_margin_bottom = 0
		sb.shadow_color = Color(0.04, 0.02, 0.12, 0.8); sb.shadow_offset = Vector2(0, 6); sb.shadow_size = 1
		b.add_theme_stylebox_override(st, sb)
	if hecha or k > nivel:
		var ic := _icono("i_estrella" if hecha else "i_candado", 54)
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(ic)
	else:
		b.text = str(k)
		b.add_theme_font_override("font", f_titulo)
		b.add_theme_font_size_override("font_size", 40)
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", Color("8a1050"))
		b.add_theme_constant_override("outline_size", 8)
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.5)
		tw.tween_property(b, "scale", Vector2.ONE, 0.5)
		b.pivot_offset = Vector2(44, 44)
	if k % 4 == 0:
		var j := _lbl("JEFE", 22, Color.WHITE, true, 6)
		j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		j.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); j.offset_left = -50; j.offset_right = 50; j.offset_top = 0; j.offset_bottom = 34
		j.position.y += 26
		b.add_child(j)
	b.disabled = k > nivel
	b.pressed.connect(func(): _abrir_ficha(k))
	return b

# ---------------------------------------------------------------- otras pestañas
func _pagina(nombre: String, titulo: String) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.offset_top = 230; s.offset_bottom = -150
	s.visible = false
	pantallas.contenido.add_child(s)
	pantallas["p_" + nombre] = s
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for lado in ["left", "right"]:
		m.add_theme_constant_override("margin_" + lado, 28)
	m.add_theme_constant_override("margin_bottom", 40)
	s.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	m.add_child(v)
	var t := _lbl(titulo, 64, Color.WHITE, true, 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	return v

func _pest_coleccion(_c: Control) -> void:
	var v := _pagina("coleccion", "Colección")
	pantallas.col = v

func _llenar_coleccion() -> void:
	var v: VBoxContainer = pantallas.col
	for i in range(1, v.get_child_count()):
		v.get_child(i).queue_free()
	var mios := _vecinos()
	var sub := _lbl("%d de %d vecinos rescatados" % [mios.size(), VECINOS.size()], 28, Color(1, 1, 1, 0.8))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var g := GridContainer.new(); g.columns = 4
	g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	for i in VECINOS.size():
		var p := PanelContainer.new()
		var sb := _caja(Color(1, 1, 1, 0.08), 26); sb.content_margin_left = 6; sb.content_margin_right = 6; sb.content_margin_top = 8; sb.content_margin_bottom = 8
		p.add_theme_stylebox_override("panel", sb)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vv := VBoxContainer.new()
		var ic := _icono(VECINOS[i][1], 130)
		var tengo: bool = i in mios
		if not tengo:
			ic.modulate = Color(0, 0, 0, 0.4)
		vv.add_child(ic)
		var n := _lbl(VECINOS[i][0] if tengo else "?", 20, Color.WHITE, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vv.add_child(n)
		p.add_child(vv)
		g.add_child(p)
	var t := _tarjeta("Trajes de Pasolandia")
	var h := HBoxContainer.new()
	for n in ["tr_p", "tr_t", "tr_p_duerme", "tr_t_duerme"]:
		var ic := _icono(n, 140); ic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(ic)
	t.add_child(h)
	t.add_child(_nota("El pijama de Pinrel y Talón: se lo ponen solos en Pasolandia."))
	v.add_child(t.get_meta("panel"))
	var mt := _tarjeta("Marcos de perfil")
	var gm := GridContainer.new(); gm.columns = 4
	var marcos := ["estrellas", "flores", "amor", "nieve", "fuego", "rayo", "musica", "rey"]
	for i in marcos.size():
		var ic := _icono("marco_" + marcos[i], 130); ic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i > 1:
			ic.modulate = Color(0, 0, 0, 0.4)
		gm.add_child(ic)
	mt.add_child(gm)
	mt.add_child(_nota("Los 2 primeros son gratis; el resto sale en el pase de temporada y en las ligas."))
	v.add_child(mt.get_meta("panel"))

func _pest_ligas(_c: Control) -> void:
	var v := _pagina("ligas", "Liga Plata")
	pantallas.liga = v

func _llenar_liga() -> void:
	var v: VBoxContainer = pantallas.liga
	for i in range(1, v.get_child_count()):
		v.get_child(i).queue_free()
	var big := _icono("liga2", 170)
	v.add_child(big)
	v.move_child(big, 0)
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 10)
	var nombres := ["Bronce", "Plata", "Oro", "Rubí", "Diamante"]
	for i in 5:
		var vv := VBoxContainer.new()
		var ic := _icono("liga%d" % (i + 1), 76)
		if i != 1:
			ic.modulate = Color(1, 1, 1, 0.45)
		vv.add_child(ic)
		var l := _lbl(nombres[i], 18, Color(1, 1, 1, 1.0 if i == 1 else 0.5), true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vv.add_child(l)
		h.add_child(vv)
	v.add_child(h)
	v.add_child(_nota("30 jugadores · los 10 primeros suben cada domingo · rivales de ejemplo en esta versión"))
	var t := _tarjeta("Esta semana")
	if modo == "pies":
		t.add_child(_nota("Las ligas son de los mundos de dedos, donde se puede fallar. En los mundos de pies llevas %d pasos bailados." % int(prog.get_value("p", "pasos_total", 0))))
	else:
		var yo := int(prog.get_value("p", "semana", 0))
		var filas := [["Marta", Color("ff9f45"), 4820], ["Pies Veloces", Color("a98bff"), 4410], ["Laura", AMARILLO, 3105], ["Dani", Color("a98bff"), 1520], ["Uñita99", TURQUESA, 820], ["Tú", ROSA, yo]]
		filas.sort_custom(func(a, b): return a[2] > b[2])
		for i in filas.size():
			var r := PanelContainer.new()
			r.add_theme_stylebox_override("panel", _caja(AMARILLO if filas[i][0] == "Tú" else Color(0, 0, 0, 0), 18))
			var rh := HBoxContainer.new(); rh.add_theme_constant_override("separation", 14)
			var c: Color = MORADO if filas[i][0] == "Tú" else Color.WHITE
			rh.add_child(_lbl(str(i + 1), 28, c, true))
			var bola := PanelContainer.new(); bola.add_theme_stylebox_override("panel", _caja(filas[i][1], 99)); bola.custom_minimum_size = Vector2(36, 36)
			rh.add_child(bola)
			var n := _lbl(filas[i][0], 28, c, true); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rh.add_child(n)
			rh.add_child(_lbl(str(filas[i][2]), 28, c, true))
			r.add_child(rh)
			t.add_child(r)
	v.add_child(t.get_meta("panel"))

func _pest_amigos(_c: Control) -> void:
	var v := _pagina("amigos", "Amigos")
	var t := _tarjeta("Invita y ganáis los dos 200 monedas", "i_regalo")
	var b := _boton("Invitar por WhatsApp", AMARILLO, MORADO, 34, 90)
	b.pressed.connect(func(): DisplayServer.clipboard_set("¡Juega conmigo a Toc Toc! Mi código: PIES-7K2 · " + WEB + "descargar/"); _toast("Invitación copiada: pégala en WhatsApp"))
	t.add_child(b)
	t.add_child(_nota("Tu código: PIES-7K2"))
	v.add_child(t.get_meta("panel"))
	var r := _tarjeta("Retos", "i_trofeo")
	var h := HBoxContainer.new()
	var l := _lbl("Laura te reta: 14.200 puntos", 28, Color.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_WORD
	h.add_child(l)
	var acc := _boton("Aceptar", Color(1, 1, 1, 0.15), Color.WHITE, 28, 70)
	acc.custom_minimum_size = Vector2(170, 70)
	acc.pressed.connect(func(): _abrir_ficha(max(1, _nivel() - 1)); _toast("Reto de Laura: supera 14.200 puntos"))
	h.add_child(acc)
	r.add_child(h)
	r.add_child(_nota("Amigos de ejemplo en esta versión."))
	v.add_child(r.get_meta("panel"))
	var bd := _tarjeta("Bandas (próximamente)", "b_pie")
	bd.add_child(_nota("Elige la bandera de tu banda: hasta 5 amigos que suman pasos y notas juntos."))
	var g := GridContainer.new(); g.columns = 6
	for n in ["pie", "estrella", "rayo", "corazon", "corona", "fuego", "luna", "sol", "nota", "calcetin", "puerta", "candado"]:
		var ic := _icono("b_" + n, 90); ic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(ic)
	bd.add_child(g)
	v.add_child(bd.get_meta("panel"))

func _pest_tienda(_c: Control) -> void:
	var v := _pagina("tienda", "Tienda")
	for d in [["Pase de temporada", "i_entrada", "30 niveles: fila gratis para todos y fila de pago (2,99 €) con los trajes de la temporada."],
			["Quitar anuncios · 3,99 €", "i_estrella", "Pago único. En esta versión no se puede comprar nada."],
			["Cofre de vecinos · 500 monedas", "i_cofre_abierto", "Trae un vecino al azar o un marco de perfil."]]:
		var t := _tarjeta(d[0], d[1])
		t.add_child(_nota(d[2]))
		v.add_child(t.get_meta("panel"))

# ---------------------------------------------------------------- ficha de la canción
func _ficha() -> void:
	ficha = Control.new()
	ficha.set_anchors_preset(Control.PRESET_FULL_RECT)
	ficha.visible = false
	raiz.add_child(ficha)
	var velo := ColorRect.new(); velo.color = Color(0, 0, 0, 0.55); velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(_cerrar_ficha)
	ficha.add_child(velo)
	var p := PanelContainer.new()
	var sb := _caja(CREMA, 44); sb.corner_radius_bottom_left = 0; sb.corner_radius_bottom_right = 0
	sb.content_margin_left = 36; sb.content_margin_right = 36; sb.content_margin_top = 34; sb.content_margin_bottom = 50
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ficha.add_child(p)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 20)
	p.add_child(v)
	ficha.set_meta("v", v)

func _cerrar_ficha(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
		ficha.visible = false

func _abrir_ficha(k: int) -> void:
	puerta = k
	var v: VBoxContainer = ficha.get_meta("v")
	for c in v.get_children():
		c.queue_free()
	var arriba := HBoxContainer.new()
	var pt := _lbl("PUERTA %d" % k + (" · JEFE: EL GRAN CERROJO" if k % 4 == 0 else ""), 26, Color("b8245a"), true)
	pt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(pt)
	var x := _boton("✕", Color.WHITE, Color("5a4a6b"), 30, 70)
	x.custom_minimum_size = Vector2(80, 70)
	x.pressed.connect(func(): ficha.visible = false)
	arriba.add_child(x)
	v.add_child(arriba)
	var cancion: Array = CANCIONES[(k - 1) % CANCIONES.size()]
	v.add_child(_lbl(cancion[0], 52, MORADO, true))
	v.add_child(_lbl(cancion[1], 24, Color("5a4a6b")))
	var m := _lbl("Mundo de pies: no toques la pantalla. Deja el móvil delante y sigue a los pies con los tuyos." if modo == "pies" else "Mundo de dedos: toca las tiras a tiempo. Si fallas una nota, se acaba.", 28, MORADO)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(m)
	v.add_child(_lbl("Dificultad", 26, Color("5a4a6b"), true))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14)
	for i in 3:
		var b := _boton(["Fácil", "Normal", "Difícil"][i], TURQUESA if i == dif else Color.WHITE, MORADO, 30, 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): dif = i; _abrir_ficha(k))
		h.add_child(b)
	v.add_child(h)
	var j := _boton("¡JUGAR!", ROSA, Color.WHITE, 58, 120)
	j.add_theme_color_override("font_outline_color", Color("8a1050")); j.add_theme_constant_override("outline_size", 10)
	j.pressed.connect(func(): _jugar(k))
	v.add_child(j)
	ficha.visible = true

# ---------------------------------------------------------------- partida y final
func _jugar(k: int) -> void:
	puerta = k
	ficha.visible = false
	pantallas.app.visible = false
	pantallas.carga.visible = false
	if pantallas.has("final"):
		pantallas.final.visible = false
	var c: Array = CANCIONES[(k - 1) % CANCIONES.size()]
	juego.titulo = (c[0] + " · " + c[1].split(" · ")[0]).to_upper()
	juego.empezar(modo, k, dif)

func _final(ganado: bool, info: Dictionary) -> void:
	var nivel := _nivel()
	var sube := false
	var premio := -1
	var monedas := int(info.puntos / 100)
	if ganado:
		monedas += 20
		if puerta == nivel:
			prog.set_value("p", "nivel_" + modo, nivel + 1)
			sube = true
		var mios := _vecinos()
		var libres := []
		for i in VECINOS.size():
			if not i in mios:
				libres.append(i)
		if libres and (sube or randf() < 0.3):
			premio = libres[randi() % libres.size()]
			mios.append(premio)
			prog.set_value("p", "vecinos", mios)
	prog.set_value("p", "monedas", _monedas() + monedas)
	if modo == "pies":
		prog.set_value("p", "pasos_total", int(prog.get_value("p", "pasos_total", 0)) + int(info.pasos))
	else:
		prog.set_value("p", "semana", int(prog.get_value("p", "semana", 0)) + int(info.puntos))
	_guardar()
	if pantallas.has("final"):
		pantallas.final.queue_free()
	var f := Control.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(f)
	pantallas.final = f
	var fondo := TextureRect.new()
	fondo.texture = load("res://arte/fondo_puerta.jpg")
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	f.add_child(fondo)
	var velo := ColorRect.new(); velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.color = Color(0.1, 0.05, 0.23, 0.45 if ganado else 0.85)
	f.add_child(velo)
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 50; v.offset_right = -50
	v.add_theme_constant_override("separation", 22)
	f.add_child(v)
	var titulo_fin := "¡PUERTA ABIERTA!" if ganado else "¡Has fallado!"
	if ganado and info.modo == "pies":
		titulo_fin = "¡LO LOGRASTE!\n%d PASOS\n¿CUÁNTOS HAS HECHO TÚ?" % info.pasos
	var t := _lbl(titulo_fin, 72 if ganado and info.modo == "pies" else 84, AMARILLO if ganado else Color("ff4f5e"), true, 16)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(t)
	var estrellas := 0
	if ganado:
		var n: Array = info.notas
		var buenas: int = n[0] + n[1]
		estrellas = 3 if buenas >= int(info.total * 0.9) else (2 if buenas >= int(info.total * 0.6) else 1)
	var st := _lbl("★".repeat(estrellas) + "☆".repeat(3 - estrellas), 80, AMARILLO, true, 10)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	if premio >= 0:
		var ic := _icono(VECINOS[premio][1], 220)
		v.add_child(ic)
	var txt := ""
	if info.modo == "pies":
		txt = "Has bailado %d pasos · llevas %d en total" % [info.pasos, int(prog.get_value("p", "pasos_total", 0))]
	else:
		txt = "%d de %d notas · combo máximo %d" % [info.pasos, info.total, info.combo]
	if premio >= 0:
		txt += "\n¡Nuevo vecino: %s!" % VECINOS[premio][0]
	if sube:
		txt += "\n¡Puerta %d desbloqueada!" % (puerta + 1)
	if not ganado:
		txt += "\nPara abrir la puerta hay que llegar al final sin fallar ninguna nota."
	txt += "\n+%d monedas" % monedas
	var tl := _lbl(txt, 30, Color.WHITE, false, 0)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tl.autowrap_mode = TextServer.AUTOWRAP_WORD
	var tp := PanelContainer.new(); tp.add_theme_stylebox_override("panel", _caja(Color(0.1, 0.05, 0.23, 0.85), 30))
	tp.add_child(tl)
	v.add_child(tp)
	var sig := _boton("Siguiente puerta" if ganado else "Volver al mapa", AMARILLO, MORADO, 42, 110)
	sig.pressed.connect(func(): f.visible = false; _ir_app())
	v.add_child(sig)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16)
	var otra := _boton("Otra vez", Color(1, 1, 1, 0.18), Color.WHITE, 32, 90)
	otra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	otra.pressed.connect(func(): _jugar(puerta))
	h.add_child(otra)
	var comp := _boton("Compartir", Color(1, 1, 1, 0.18), Color.WHITE, 32, 90)
	comp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comp.pressed.connect(func(): DisplayServer.clipboard_set("He abierto la puerta %d de Toc Toc · %s" % [puerta, WEB + "descargar/"]); _toast("Resultado copiado"))
	h.add_child(comp)
	v.add_child(h)

# ---------------------------------------------------------------- ajustes, avisos y versión
func _ajustes() -> void:
	var a := Control.new(); a.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(a)
	a.add_child(_fondo_morado())
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 60; v.offset_right = -60
	v.add_theme_constant_override("separation", 26)
	a.add_child(v)
	var t := _lbl("Ajustes", 70, Color.WHITE, true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var n := _nota("Pies: deja el móvil delante y pisa al ritmo, sin tocar la pantalla. Dedos: 4 tiras (también teclas D F J K). Música original.")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var r := _boton("Borrar mi progreso", Color(1, 1, 1, 0.15), Color.WHITE, 30, 84)
	r.pressed.connect(func(): prog = ConfigFile.new(); prog.set_value("p", "visto", true); _guardar(); _refrescar(); _toast("Progreso borrado"))
	v.add_child(r)
	var ver := _nota("Versión %d · Bictorious Games" % _mi_version())
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ver)
	var b := _boton("Volver", AMARILLO, MORADO, 40, 100)
	b.pressed.connect(func(): a.queue_free())
	v.add_child(b)

func _aviso() -> void:
	aviso = _lbl("", 26, MORADO, true)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _caja(CREMA, 99))
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.offset_left = -310; p.offset_right = 310; p.offset_top = -360; p.offset_bottom = -280
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(aviso)
	p.visible = false
	capa.add_child(p)
	aviso.set_meta("p", p)

func _toast(t: String) -> void:
	var p: PanelContainer = aviso.get_meta("p")
	aviso.text = t
	p.visible = true
	p.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): p.visible = false)

func _mi_version() -> int:
	var v = JSON.parse_string(FileAccess.get_file_as_string("res://version.json"))
	return int(v.get("build", 0)) if v is Dictionary else 0

func _buscar_version() -> void:
	var mia := _mi_version()
	if mia <= 0:
		return
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, codigo, _h, cuerpo):
		if codigo != 200:
			return
		var w = JSON.parse_string(cuerpo.get_string_from_utf8())
		if w is Dictionary and int(w.get("build", 0)) > mia:
			var b := _boton("¡ACTUALIZAR!", Color("34a853"), Color.WHITE, 36, 90)
			b.set_anchors_preset(Control.PRESET_CENTER_TOP)
			b.offset_left = -200; b.offset_right = 200; b.offset_top = 250; b.offset_bottom = 340
			b.pressed.connect(func(): OS.shell_open(WEB + "descargar/"))
			raiz.add_child(b))
	http.request(WEB + "version.json?n=%d" % Time.get_ticks_msec())
