extends Node2D
## Bombe posee par le joueur : meche, puis explosion qui blesse et casse les roches.

signal explose(position: Vector2)

var meche := 1.5
var _temps := 0.0
var _explosee := false


func _process(delta: float) -> void:
	_temps += delta
	if not _explosee and _temps >= meche:
		_explosee = true
		explose.emit(position)
	if _explosee and _temps >= meche + 0.25:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _explosee:
		var k := (_temps - meche) / 0.25
		var rayon := float(Jeu.reglages["bombes"]["rayon"])
		draw_circle(Vector2.ZERO, rayon * (0.5 + k * 0.5), Color(1.0, 0.6, 0.2, 0.7 * (1.0 - k)))
		draw_circle(Vector2.ZERO, rayon * 0.4 * (1.0 - k), Color(1, 1, 0.8, 1.0 - k))
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.6, 1.6))
	var clignote := int(_temps * (4.0 + _temps * 8.0)) % 2 == 0
	draw_circle(Vector2(0, 4), 4.5, Color(0, 0, 0, 0.35))
	draw_circle(Vector2.ZERO, 5.0, Color("#c04030") if clignote else Color("#3a3a46"))
	draw_line(Vector2(2, -5), Vector2(4, -8), Color("#c8a070"), 1.0)
	draw_circle(Vector2(4, -8), 1.2, Color("#ffe060"))
