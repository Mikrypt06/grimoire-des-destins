extends Node2D
## Objet pose au sol : piece, cle, bombe, demi-coeur, ou objet (sur un piedestal).
## prix > 0 : article de boutique, a payer en pieces.

var genre := "piece"
var objet_id := ""
var prix := 0
var _temps := 0.0


func _process(delta: float) -> void:
	_temps += delta
	queue_redraw()


func vers_donnees() -> Dictionary:
	return {"genre": genre, "objet": objet_id, "prix": prix, "x": position.x, "y": position.y}


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.6, 1.6))
	var police := ThemeDB.fallback_font
	var flotte := sin(_temps * 3.0) * 1.0
	match genre:
		"piece", "piece_or", "piece_platine":
			var teintes := {"piece": [Color("#b8c0c8"), Color("#f4f8ff")], "piece_or": [Color("#f2c230"), Color("#fff2a8")],
				"piece_platine": [Color("#8fe0f0"), Color("#ffffff")]}
			var taille: float = {"piece": 3.0, "piece_or": 3.5, "piece_platine": 4.0}[genre]
			draw_circle(Vector2(0, 3), taille * 0.85, Color(0, 0, 0, 0.35))
			draw_circle(Vector2(0, flotte - 1), taille, teintes[genre][0])
			draw_circle(Vector2(-1, flotte - 2), taille * 0.35, teintes[genre][1])
			if genre == "piece_platine":
				# Petit eclat qui scintille
				var e := (sin(_temps * 6.0) + 1.0) * 0.5
				draw_line(Vector2(3, flotte - 6), Vector2(3, flotte - 6 - 3 * e), Color(1, 1, 1, e), 1.0)
		"cle":
			draw_circle(Vector2(0, 4), 3.0, Color(0, 0, 0, 0.35))
			draw_circle(Vector2(-3, flotte - 1), 2.5, Color("#e0b030"))
			draw_rect(Rect2(-1, flotte - 2, 7, 2), Color("#e0b030"))
			draw_rect(Rect2(4, flotte - 2, 1, 4), Color("#e0b030"))
		"bombe":
			draw_circle(Vector2(0, 4), 3.5, Color(0, 0, 0, 0.35))
			draw_circle(Vector2(0, flotte), 4.0, Color("#3a3a46"))
			draw_line(Vector2(1, flotte - 4), Vector2(3, flotte - 7), Color("#c8a070"), 1.0)
		"coeur":
			draw_circle(Vector2(0, 4), 3.0, Color(0, 0, 0, 0.35))
			var y := flotte - 3
			draw_colored_polygon(PackedVector2Array([Vector2(-4, y + 1), Vector2(-2, y - 1), Vector2(0, y + 1), Vector2(0, y + 6)]), Color("#e0283a"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, y + 1), Vector2(0, y + 6), Vector2(2, y + 4)]), Color("#601018"))
		"objet":
			# Piedestal de pierre et objet qui flotte au-dessus.
			draw_rect(Rect2(-8, 0, 16, 8), Color("#5c4a46"))
			draw_rect(Rect2(-8, 0, 16, 2), Color("#7a6862"))
			var c := Color.from_hsv(float(abs(objet_id.hash()) % 360) / 360.0, 0.6, 1.0)
			var h := -8.0 + flotte * 2.0
			draw_circle(Vector2(0, h), 6.0, c.darkened(0.4))
			draw_circle(Vector2(0, h), 4.5, c)
			draw_circle(Vector2(-1.5, h - 1.5), 1.5, Color(1, 1, 1, 0.8))
	if prix > 0:
		var t := "%d" % prix
		draw_set_transform(Vector2.ZERO)
		draw_string(police, Vector2(-10, 24), t, HORIZONTAL_ALIGNMENT_CENTER, 20, 8, Color("#f2c230"))
