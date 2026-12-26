extends SceneTree
# Prueba automática del ritmo: simula toques adelantados y atrasados en las 3 dificultades y comprueba
# que ninguna nota se da por fallada antes de que acabe su margen, y qué palabra sale en cada caso.
func _init() -> void:
	var j = load("res://scripts/juego.gd").new()
	var bien := true
	for dif in 3:
		j.ventana = [1.25, 1.0, 0.85][dif]
		var linea := "%s:" % ["Fácil", "Normal", "Difícil"][dif]
		for ms in [-260, -200, -150, -100, -60, -30, 0, 30, 60, 100, 150, 200, 260]:
			var o: float = ms / 1000.0
			var n := {"t": 10.0, "hit": 0}
			# el juego comprueba fallos cada fotograma hasta que llega el toque
			var fallada := false
			var t := 9.5
			while t < 10.0 + o:
				if j._vencida(n, t):
					fallada = true
					break
				t += 1.0 / 60.0
			var g: int = j._grado(o)
			var dentro: bool = abs(o) <= j.NOTAS[4][1] * j.ventana
			var palabra: String = "FALLO" if (fallada or g < 0) else j.NOTAS[g][0]
			linea += "  %+d ms %s" % [ms, palabra]
			if dentro and fallada:
				bien = false
				linea += " <-- ¡ERROR: fallada antes de tiempo!"
		print(linea)
	# ajuste automático: con un móvil que suena 150 ms tarde y toques con ±30 ms de pulso humano, a partir del
	# toque 30 el ajuste tiene que quedarse quieto y cerca del valor bueno (sin pasarse al otro lado)
	seed(7)
	for retraso in [-0.15, 0.0, 0.15]:
		j.desfase = 0.0
		j.errores.clear()
		var peor := 0.0
		for i in 120:
			j._ajustar_toque(j.desfase - retraso + randf_range(-0.03, 0.03))
			if i >= 30:
				peor = max(peor, abs(j.desfase - retraso))
		print("Ajuste con %+d ms de retraso: se queda a %d ms como mucho" % [retraso * 1000, round(peor * 1000)])
		if peor > 0.03:
			bien = false
	print("RESULTADO: ", "TODO BIEN" if bien else "HAY ERRORES")
	j.free()
	quit()
