extends Node2D
## Sceau de La Papesse : un cercle s'allume au sol, puis explose.

var delai := 0.9
var rayon := 24.0
var cible: Node2D
var _temps := 0.0
var _explose := false


func est_sceau() -> bool:
	return true


func _process(delta: float) -> void:
	_temps += delta
	if not _explose and _temps >= delai:
		_explose = true
		if cible and is_instance_valid(cible) and cible.position.distance_to(position) < rayon + 6.0:
			cible.recevoir_degats(1)
	if _temps >= delai + 0.25:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _explose:
		var k := (_temps - delai) / 0.25
		draw_circle(Vector2.ZERO, rayon, Color(0.9, 0.3, 0.5, 0.7 * (1.0 - k)))
		return
	var k := _temps / delai
	draw_arc(Vector2.ZERO, rayon, 0, TAU, 32, Color(0.8, 0.2, 0.4, 0.4 + 0.5 * k), 1.5)
	draw_arc(Vector2.ZERO, rayon * k, 0, TAU, 32, Color(0.9, 0.4, 0.6, 0.5), 1.0)
	# Croix du sceau qui tourne
	for i in 4:
		var a := _temps * 2.0 + i * PI / 2.0
		draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * rayon * 0.8, Color(0.8, 0.2, 0.4, 0.5), 1.0)
