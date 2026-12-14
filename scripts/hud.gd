extends Node2D
## Interface : coeurs, numero de salle, message de mort.

var jeu: Node2D


func _process(_delta: float) -> void:
	queue_redraw()


func _coeur(pos: Vector2, remplissage: int) -> void:
	# remplissage : 0 vide, 1 moitie, 2 plein
	var pts := PackedVector2Array([
		Vector2(0, 2), Vector2(2, 0), Vector2(4, 0), Vector2(5, 1), Vector2(6, 0), Vector2(8, 0),
		Vector2(10, 2), Vector2(10, 5), Vector2(5, 10), Vector2(0, 5)])
	var contour := PackedVector2Array()
	for p in pts:
		contour.append(pos + p)
	draw_colored_polygon(contour, Color("#2a0a0e"))
	if remplissage == 2:
		draw_colored_polygon(contour, Color("#e0283a"))
	elif remplissage == 1:
		var moitie := PackedVector2Array([pos + Vector2(0, 2), pos + Vector2(2, 0), pos + Vector2(4, 0),
			pos + Vector2(5, 1), pos + Vector2(5, 10), pos + Vector2(0, 5)])
		draw_colored_polygon(moitie, Color("#e0283a"))
	contour.append(contour[0])
	draw_polyline(contour, Color("#120406"), 1.0)


func _draw() -> void:
	if jeu == null or jeu.joueur == null:
		return
	var j = jeu.joueur
	var police := ThemeDB.fallback_font
	for i in j.pv_max / 2:
		var reste: int = j.pv - i * 2
		_coeur(Vector2(8 + i * 12, 6), clampi(reste, 0, 2))
	var nb := get_tree().get_nodes_in_group("ennemis").size()
	var texte := "%s   Salle %d   Ennemis vaincus : %d" % [j.nom, jeu.numero_salle, jeu.ennemis_vaincus]
	draw_string(police, Vector2(100, 15), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f3e6c8"))
	if jeu.portes_ouvertes and nb == 0 and j.pv > 0:
		draw_string(police, Vector2(330, 15), "Portes ouvertes", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#ffb347"))
	if j.pv <= 0:
		draw_rect(Rect2(0, 0, 480, 270), Color(0, 0, 0, 0.6))
		draw_string(police, Vector2(0, 120), "Le destin s'est refermé", HORIZONTAL_ALIGNMENT_CENTER, 480, 16, Color("#e0533a"))
		draw_string(police, Vector2(0, 145), "Salle %d atteinte  -  %d ennemis vaincus" % [jeu.numero_salle, jeu.ennemis_vaincus], HORIZONTAL_ALIGNMENT_CENTER, 480, 8, Color("#f3e6c8"))
		draw_string(police, Vector2(0, 165), "R, Entrée ou Start pour recommencer", HORIZONTAL_ALIGNMENT_CENTER, 480, 8, Color("#f3e6c8"))
