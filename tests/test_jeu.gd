extends SceneTree
## Test automatique : godot --headless --path . -s tests/test_jeu.gd

var main
var echecs := 0


func _verifier(cond: bool, msg: String) -> void:
	print(("OK    " if cond else "ECHEC ") + msg)
	if not cond:
		echecs += 1


func _attendre(images: int) -> void:
	for i in images:
		await physics_frame


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _attendre(5)
	var j = main.joueur
	_verifier(j.nom == "Aren", "le personnage de depart est Aren")
	_verifier(j.pv == 6, "Aren a 3 coeurs (6 demi-coeurs)")
	_verifier(abs(j.vitesse - (40 + 3.90 * 30)) < 0.01, "vitesse convertie depuis les donnees (%.1f px/s)" % j.vitesse)
	var nb: int = main.get_tree().get_nodes_in_group("ennemis").size()
	_verifier(nb == 3, "3 ennemis dans la premiere salle (%d)" % nb)
	_verifier(not main.portes_ouvertes, "portes fermees tant qu'il reste des ennemis")

	# Deplacement
	var depart: Vector2 = j.position
	Input.action_press("droite")
	await _attendre(20)
	Input.action_release("droite")
	_verifier(j.position.x > depart.x + 10, "le joueur se deplace vers la droite")

	# Tir
	Input.action_press("tir_haut")
	await _attendre(3)
	var tirs := 0
	for n in main.get_children():
		if n is Area2D:
			tirs += 1
	Input.action_release("tir_haut")
	_verifier(tirs >= 1, "le joueur tire")

	# Degats et invincibilite
	j._invincible = 0.0
	j.recevoir_degats(1)
	j.recevoir_degats(1)
	_verifier(j.pv == 5, "un coup retire un demi-coeur, puis invincibilite")

	# Vaincre tous les ennemis -> portes ouvertes
	for e in main.get_tree().get_nodes_in_group("ennemis"):
		e.recevoir_degats(999)
	await _attendre(3)
	_verifier(main.portes_ouvertes, "les portes s'ouvrent quand la salle est videe")

	# Passer une porte -> salle 2
	j.position = main._portes["droite"] + Vector2(-8, 0)
	await _attendre(3)
	_verifier(main.numero_salle == 2, "passer une porte mene a la salle 2")
	_verifier(not main.portes_ouvertes, "la nouvelle salle a des ennemis et des portes fermees")

	# Mort
	j._invincible = 0.0
	j.pv = 1
	j.recevoir_degats(1)
	_verifier(j.pv == 0, "le joueur peut mourir")

	print("Termine : %d echec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
