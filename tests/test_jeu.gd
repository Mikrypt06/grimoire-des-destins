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
	if main.get_script() == null or not main.has_method("centre_salle"):
		print("ECHEC chargement de main.gd")
		quit(1)
		return
	root.add_child(main)
	await _attendre(5)
	var j = main.joueur
	_verifier(j.nom == "Aren", "le personnage de depart est Aren")
	_verifier(j.pv == 6, "Aren a 3 coeurs (6 demi-coeurs)")
	_verifier(abs(j.vitesse - (40 + 3.90 * 30)) < 0.01, "vitesse convertie depuis les donnees (%.1f px/s)" % j.vitesse)
	var nb: int = main.get_tree().get_nodes_in_group("ennemis").size()
	_verifier(nb == 0, "aucun ennemi dans la salle de depart (%d)" % nb)
	_verifier(main.portes_ouvertes, "les portes de la salle de depart sont ouvertes")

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

	# Inertie des tirs : en courant vers la droite, un tir vers le haut part en diagonale.
	j.velocity = Vector2(150, 0)
	j._tirer(Vector2.UP)
	var dernier = main.get_child(main.get_child_count() - 1)
	await _attendre(1)
	_verifier(dernier._velocite.x > 50 and dernier._velocite.y < 0, "le tir herite du mouvement du joueur")
	j.velocity = Vector2.ZERO

	# Degats et invincibilite
	j._invincible = 0.0
	j.recevoir_degats(1)
	j.recevoir_degats(1)
	_verifier(j.pv == 5, "un coup retire un demi-coeur, puis invincibilite")

	# Salle de depart toujours vide
	_verifier(main.salle_actuelle == main.etage.depart, "on commence dans la salle de depart")
	_verifier(main.etage.salles[main.etage.depart]["type"] == "depart", "la salle de depart est marquee comme telle")

	# Passer une porte -> salle voisine, puis revenir : la salle de depart reste vide.
	var nom_porte := ""
	for n in main._portes:
		if main.porte_existe(n):
			nom_porte = n
			break
	var salle_depart: Vector2i = main.salle_actuelle
	main._passer_porte(nom_porte)
	await _attendre(3)
	_verifier(main.salle_actuelle != salle_depart, "passer une porte mene a la salle voisine")
	var nb2: int = main.get_tree().get_nodes_in_group("ennemis").size()
	_verifier(nb2 > 0 and not main.portes_ouvertes, "la salle voisine a des ennemis et des portes fermees")
	for e in main.get_tree().get_nodes_in_group("ennemis"):
		e.recevoir_degats(999)
	await _attendre(3)
	var voisine: Vector2i = main.salle_actuelle
	var retour: String = {"haut": "bas", "bas": "haut", "gauche": "droite", "droite": "gauche"}[nom_porte]
	main._passer_porte(retour)
	await _attendre(3)
	_verifier(main.get_tree().get_nodes_in_group("ennemis").is_empty(), "la salle de depart reste sans ennemis")
	main._passer_porte(nom_porte)
	await _attendre(3)
	_verifier(main.salle_actuelle == voisine and main.get_tree().get_nodes_in_group("ennemis").is_empty(), "une salle videe ne se remplit pas a nouveau")
	_verifier(main.portes_ouvertes, "les portes d'une salle videe restent ouvertes")

	# Salle du boss -> trappe -> etage II
	main.salle_actuelle = main.etage.boss
	main._charger_salle()
	await _attendre(2)
	for e in main.get_tree().get_nodes_in_group("ennemis"):
		e.recevoir_degats(999)
	await _attendre(3)
	_verifier(main.trappe_active, "la trappe s'ouvre apres la salle du boss")
	j.position = main.centre_salle()
	await _attendre(3)
	_verifier(main.numero_etage == 2, "la trappe mene a l'etage II")
	_verifier(main.get_tree().get_nodes_in_group("ennemis").is_empty(), "l'etage II commence aussi dans une salle vide")

	# Mort
	j._invincible = 0.0
	j.pv = 1
	j.recevoir_degats(1)
	_verifier(j.pv == 0, "le joueur peut mourir")

	# Generation : 500 etages, les regles tiennent toujours.
	var ETAGE = load("res://scripts/etage.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var ok := true
	for i in 500:
		var e = ETAGE.generer(8, 10, rng)
		if e == null or e.salles.size() < 8 or e.salles.size() > 10:
			ok = false
			break
		if e.voisins(e.boss).size() != 1 or e.salles[e.boss]["distance"] < 3:
			ok = false
			break
		var max_d := 0
		for c in e.salles:
			max_d = max(max_d, e.salles[c]["distance"])
		if e.salles[e.boss]["distance"] != max_d:
			# Le boss est le cul-de-sac le plus loin ; aucune salle n'est plus loin qu'un cul-de-sac.
			ok = false
			break
	_verifier(ok, "500 etages generes : 8 a 10 salles, boss au bout du chemin le plus long")

	print("Termine : %d echec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
