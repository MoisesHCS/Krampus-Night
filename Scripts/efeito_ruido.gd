class_name EfeitoRuido
extends Node2D
## Anéis de som que se expandem a partir de onde o barulho aconteceu.

var _aneis: Array = []


func adicionar(pos: Vector2, raio: float) -> void:
	_aneis.append({"pos": pos, "max": raio, "t": 0.0})


func _process(dt: float) -> void:
	for a in _aneis:
		a["t"] += dt
	_aneis = _aneis.filter(func(a): return a["t"] < 0.8)
	queue_redraw()


func _draw() -> void:
	for a in _aneis:
		var r: float = a["max"] * minf(1.0, a["t"] / 0.7)
		var alfa: float = 1.0 - a["t"] / 0.8
		draw_arc(a["pos"], r, 0.0, TAU, 64, Color(1, 0.82, 0.44, alfa * 0.9), 3.0)
		draw_arc(a["pos"], r * 0.7, 0.0, TAU, 64, Color(1, 1, 1, alfa * 0.5), 2.0)
