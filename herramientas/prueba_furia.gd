extends SceneTree
# Prueba automática de la energía, el multiplicador, la FURIA y las estrellas por XP del modo dedos.
var j
var bien := true

func _ver(que: String, sale, esperado) -> void:
	var ok: bool = is_equal_approx(float(sale), float(esperado))
	if not ok:
		bien = false
	print("%s  %s: sale %s, tiene que salir %s" % ["ok " if ok else "MAL", que, sale, esperado])

func _nuevo() -> void:
	if j:
		j.free()
	j = load("res://scripts/juego.gd").new()
	j.modo = "dedos"
	j.datos = {"bpm": 120.0}

func _nota(gi: int, t := 1.0) -> void:
	j.combo = 0 if gi >= 3 else j.combo + 1
	j._sumar_dedos(gi, t)

func _init() -> void:
	_nuevo()
	for i in 4: j._escapada({"t": float(i)})
	_ver("energía tras 4 fallos", j.energia, 0.2)
	j._escapada({"t": 9.0})
	_ver("energía tras 5 fallos seguidos", j.energia, 0.0)
	_nuevo()
	j._escapada({"t": 1.0}); j._escapada({"t": 1.0})
	_ver("una doble entera cuenta como un fallo", j.energia, 0.8)
	_nota(0)
	_ver("una buena devuelve 2 %", j.energia, 0.82)
	_nota(3)
	_ver("¡CASI! no da energía", j.energia, 0.82)
	_ver("¡CASI! no carga la FURIA", j.carga, 1)
	_nuevo()
	for i in 9: _nota(0)
	_ver("multiplicador con combo 9", j._multi(1.0), 1)
	_nota(0)
	_ver("con combo 10", j._multi(1.0), 2)
	_ver("XP de 10 perfectos (9x1 + 1x2)", j.xp, 1100)
	for i in 10: _nota(0)
	_ver("con combo 20", j._multi(1.0), 3)
	for i in 19: _nota(0)
	_ver("con combo 39", j._multi(1.0), 4)
	_ver("con 39 buenas no se activa", int(j._activar_furia(1.0)), 0)
	j._escapada({"t": 1.0})
	_ver("un fallo rompe el combo", j._multi(1.0), 1)
	_ver("un fallo no quita la carga", j.carga, 39)
	_nota(0)
	_ver("con 40 buenas se activa", int(j._activar_furia(10.0)), 1)
	_ver("la FURIA dobla", j._multi(17.9), 2)
	_ver("a 120 pulsos dura 8 s", j._multi(18.1), 1)
	_ver("no se activa dos veces", int(j._activar_furia(11.0)), 0)
	_nota(0, 12.0)
	_ver("en FURIA no se recarga", j.carga, 0)
	_nuevo()
	for i in 100: j.notas.append({})
	for c in [[11999, 1], [12000, 2], [27999, 2], [28000, 3]]:
		j.xp = c[0]
		_ver("estrellas con %d XP de base 10000" % c[0], j._estrellas_xp(), c[1])
	print("RESULTADO: ", "TODO BIEN" if bien else "HAY ERRORES")
	j.free()
	quit()
