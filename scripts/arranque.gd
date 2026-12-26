extends Node
# Arranque con actualización automática (parches PCK de Godot, como los juegos que se actualizan solos):
# 1) mira en la web si hay una versión más nueva del juego;
# 2) si la hay, descarga el parche (todo el contenido y el código del juego) y lo guarda en el móvil;
# 3) carga el parche y abre el juego. Solo hay que reinstalar la APK si cambia algo del motor o permisos.
const WEB := "https://victormoreno172-sys.github.io/Toc-toc/"
const PARCHE := "user://parche.pck"
const PARCHE_BUILD := "user://parche_build.txt"
var lbl: Label
var barra: ProgressBar
var http: HTTPRequest
var base := 0          # versión de la APK instalada
var actual := 0        # versión que tiene ahora (APK o parche)
var web := {}

func _ready() -> void:
	base = _leer_build("res://version.json")
	Engine.set_meta("build_apk", base)
	actual = base
	var guardado := _leer_texto(PARCHE_BUILD).to_int()
	if guardado > base and FileAccess.file_exists(PARCHE):
		actual = guardado
	_pantalla()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captura="):
			_entrar(); return
	http = HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	http.request_completed.connect(_version_web)
	if http.request(WEB + "version.json?n=%d" % Time.get_ticks_msec()) != OK:
		_entrar()

func _pantalla() -> void:
	var fondo := ColorRect.new(); fondo.color = Color("2a1450"); fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	lbl = Label.new(); lbl.text = "TOC TOC"
	var ls := LabelSettings.new(); ls.font = load("res://fuentes/Silkscreen-Bold.ttf"); ls.font_size = 40; ls.font_color = Color("ffd23f")
	lbl.label_settings = ls
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER); lbl.offset_left = -340; lbl.offset_right = 340; lbl.offset_top = -80; lbl.offset_bottom = 0
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	fondo.add_child(lbl)
	barra = ProgressBar.new(); barra.show_percentage = false; barra.visible = false
	barra.set_anchors_preset(Control.PRESET_CENTER); barra.offset_left = -260; barra.offset_right = 260; barra.offset_top = 30; barra.offset_bottom = 60
	fondo.add_child(barra)

func _version_web(r: int, codigo: int, _h: PackedStringArray, cuerpo: PackedByteArray) -> void:
	if r != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		_entrar(); return
	var w = JSON.parse_string(cuerpo.get_string_from_utf8())
	if not (w is Dictionary):
		_entrar(); return
	web = w
	var nuevo := int(w.get("build", 0))
	if int(w.get("apk_min", 0)) > base:
		Engine.set_meta("apk_nueva", true)     # hace falta instalar la APK nueva (el menú lo avisa)
		_entrar(); return
	if nuevo <= actual:
		_entrar(); return
	lbl.text = "ACTUALIZANDO..."
	barra.visible = true
	http.request_completed.disconnect(_version_web)
	http.request_completed.connect(_parche_listo.bind(nuevo))
	http.timeout = 300.0
	http.download_file = PARCHE + ".tmp"
	if http.request(WEB + "parche.pck?v=%d" % nuevo) != OK:
		_entrar()

func _process(_dt: float) -> void:
	if barra and barra.visible and http.get_body_size() > 0:
		barra.value = 100.0 * http.get_downloaded_bytes() / http.get_body_size()

func _parche_listo(r: int, codigo: int, _h: PackedStringArray, _c: PackedByteArray, nuevo: int) -> void:
	if r == HTTPRequest.RESULT_SUCCESS and codigo == 200:
		DirAccess.remove_absolute(PARCHE)
		DirAccess.rename_absolute(PARCHE + ".tmp", PARCHE)
		var f := FileAccess.open(PARCHE_BUILD, FileAccess.WRITE)
		f.store_string(str(nuevo)); f.close()
		actual = nuevo
	else:
		DirAccess.remove_absolute(PARCHE + ".tmp")
	_entrar()

func _entrar() -> void:
	if actual > base and FileAccess.file_exists(PARCHE):
		if not ProjectSettings.load_resource_pack(PARCHE, true):
			DirAccess.remove_absolute(PARCHE)      # parche roto: se borra y se juega con la APK
	set_process(false)
	get_tree().change_scene_to_file.call_deferred("res://escenas/main.tscn")

func _leer_build(ruta: String) -> int:
	var v = JSON.parse_string(_leer_texto(ruta))
	return int(v.get("build", 0)) if v is Dictionary else 0

func _leer_texto(ruta: String) -> String:
	return FileAccess.get_file_as_string(ruta) if FileAccess.file_exists(ruta) else ""
