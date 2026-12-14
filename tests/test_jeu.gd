extends SceneTree
## Test automatique : godot --headless --path . -s tests/test_jeu.gd

var main
var jeu_global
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
	jeu_global = root.get_node("Jeu")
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
		if main.porte_existe(n) and main.salle_voisine(n)["type"] == "combat":
			nom_porte = n
			break
	if nom_porte == "":
		# Etage ou toutes les voisines du depart sont speciales : on en regenere un.
		while nom_porte == "":
			main._nouvel_etage()
			for n in main._portes:
				if main.porte_existe(n) and main.salle_voisine(n)["type"] == "combat":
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
	var boss: Array = main.get_tree().get_nodes_in_group("boss")
	_verifier(boss.size() == 1 and boss[0].nom == "II - La Papesse", "La Papesse attend dans la salle du boss")
	_verifier(not main.portes_ouvertes, "les portes sont scellees pendant le combat")
	var papesse = boss[0]
	j._invincible = 99.0
	var pages := 0
	var vus := {}
	for essai in 12:
		papesse._minuteur = 0.0
		papesse._etat = "pause"
		await _attendre(2)
		vus[papesse._dernier] = true
		for f in 120:
			await physics_frame
			var n_pages := 0
			for n in main.get_children():
				if n is Area2D and n.page:
					n_pages += 1
			pages = max(pages, n_pages)
	_verifier(pages > 0, "La Papesse lance des pages (%d en vol)" % pages)
	_verifier(papesse.pv > 0 and is_instance_valid(papesse) and vus.size() >= 3, "les patterns s'enchainent sans erreur (%s)" % ", ".join(vus.keys()))
	papesse._etat = "pause"
	papesse._alpha = 1.0
	papesse.recevoir_degats(papesse.pv_max * 0.6)
	_verifier(papesse._rythme() == 1.0, "La Papesse garde le meme rythme sous la moitie de ses PV")
	j._invincible = 0.0
	for e in main.get_tree().get_nodes_in_group("ennemis"):
		e.recevoir_degats(999)
	await _attendre(3)
	_verifier(main.trappe_active, "la trappe s'ouvre apres la salle du boss")
	_verifier("papesse" in jeu_global.sauvegarde["objectifs"], "Grimoire : la carte de La Papesse est retournee")
	j.position = main.centre_salle()
	await _attendre(3)
	_verifier(main.numero_etage == 2, "la trappe mene a l'etage II")
	_verifier(main.get_tree().get_nodes_in_group("ennemis").is_empty(), "l'etage II commence aussi dans une salle vide")

	# --- Objets, boutique, Coffre, bombes ---
	main.numero_etage = 1
	main._nouvel_etage()
	await _attendre(2)
	var et = main.etage
	_verifier(et.salles[et.objet]["type"] == "objet" and et.voisins(et.objet).size() == 1, "la salle d'objet est dans un cul-de-sac")
	_verifier(et.salles[et.boutique]["type"] == "boutique" and et.voisins(et.boutique).size() == 1, "la boutique est dans un cul-de-sac")
	_verifier(not et.salles[et.objet]["verrouillee"], "au premier etage, la salle d'objet est ouverte")
	main.numero_etage = 2
	main.objets_sortis.clear()  # le test a deja genere plusieurs etages : on remet la reserve a neuf
	j.objets.clear()
	main._nouvel_etage()
	await _attendre(2)
	et = main.etage
	_verifier(et.salles[et.objet]["verrouillee"], "a l'etage II, la salle d'objet est fermee a cle")
	_verifier(et.salles[et.objet]["sol"].size() == 1 and et.salles[et.objet]["sol"][0]["objet"] != "", "la salle d'objet contient un objet")
	var garantie := false
	for c in et.salles:
		if et.salles[c].get("butin_garanti", "") == "cle":
			garantie = true
	_verifier(garantie, "une salle de combat garantit une cle")

	# Porte doree : sans cle on reste dehors, avec une cle on entre.
	var voisin_objet: Vector2i = et.voisins(et.objet)[0]
	main.salle_actuelle = voisin_objet
	main._charger_salle()
	for en in main.get_tree().get_nodes_in_group("ennemis"):
		en.recevoir_degats(999)
	await _attendre(3)
	var porte_objet := ""
	for n in main._portes:
		if main.porte_existe(n) and voisin_objet + et.DIRECTIONS[n] == et.objet:
			porte_objet = n
	j.cles = 0
	j.position = main._portes[porte_objet] + (main.centre_salle() - main._portes[porte_objet]).normalized() * 6.0
	await _attendre(3)
	_verifier(main.salle_actuelle == voisin_objet, "sans cle, la porte doree reste fermee")
	j.cles = 1
	await _attendre(3)
	_verifier(main.salle_actuelle == et.objet and j.cles == 0, "avec une cle, la porte doree s'ouvre et la cle est utilisee")

	# Ramasser l'objet de la salle d'objet
	var avant_objets: int = j.objets.size()
	j.position = main.centre_salle()
	await _attendre(3)
	_verifier(j.objets.size() == avant_objets + 1, "on ramasse l'objet du piedestal")
	_verifier(main.message_titre != "", "le nom de l'objet s'affiche au ramassage")

	# Pieces : argent 1, or 5, platine 10
	j.pieces = 0
	j.ramasser("piece")
	j.ramasser("piece_or")
	j.ramasser("piece_platine")
	_verifier(j.pieces == 16, "pieces d'argent, d'or et de platine valent 1, 5 et 10")
	main._poser("piece_platine", j.position)
	await _attendre(2)
	_verifier("platine" in jeu_global.sauvegarde["objectifs"], "Grimoire : ramasser une piece de platine retourne sa carte")

	# Grimoire : Tab met le jeu en pause et affiche les cartes
	Input.action_press("grimoire")
	await process_frame
	await process_frame
	Input.action_release("grimoire")
	_verifier(main.hud.grimoire_ouvert and paused, "Tab ouvre le Grimoire et met le jeu en pause")
	Input.action_press("grimoire")
	await process_frame
	await process_frame
	Input.action_release("grimoire")
	await process_frame
	_verifier(not main.hud.grimoire_ouvert and not paused, "Tab referme le Grimoire")
	var relu_g = JSON.parse_string(FileAccess.get_file_as_string(jeu_global.FICHIER_SAUVEGARDE))
	_verifier(relu_g is Dictionary and "platine" in relu_g["objectifs"], "les objectifs sont enregistres")

	# Effets des objets
	var portee_avant: float = j.portee
	j.ajouter_objet("arc")
	_verifier(j.portee > portee_avant and j.effets.has("perforant"), "l'Arc du Sagittaire augmente la portee et rend les tirs perforants")
	for k in 3:
		await process_frame
	_verifier(main.hud._ecarts.has("portee") and main.hud._ecarts["portee"][0] > 0.9 and main.hud._ecarts["cadence"][0] < 0.0, "l'interface affiche +1,00 en portee et une baisse de cadence")
	var pv_max_avant: int = j.pv_max
	j.ajouter_objet("racine")
	_verifier(j.pv_max == pv_max_avant + 2, "la Racine d'argile ajoute un receptacle")

	# Boutique : acheter un article
	main._sauver_sol()
	main.salle_actuelle = et.boutique
	main._charger_salle()
	await _attendre(2)
	var article = null
	for n in main.get_children():
		if n.is_in_group("ramassables") and n.genre == "cle":
			article = n
	j.pieces = 2
	j.cles = 0
	j.position = article.position
	await _attendre(3)
	_verifier(j.cles == 0 and j.pieces == 2, "sans assez de pieces, on ne peut pas acheter")
	j.position = main.centre_salle()
	j.pieces = 10
	await _attendre(2)
	j.position = article.position
	await _attendre(3)
	_verifier(j.cles == 1 and j.pieces == 10 - int(jeu_global.reglages["boutique"]["prix_cle"]), "acheter une cle retire son prix")

	# Coffre : dans un coin ; chaque poussee depose une seule piece, qui est sauvegardee.
	et.salles[et.boutique]["coffre"] = true
	main._charger_salle()
	await _attendre(2)
	_verifier(main.position_coffre().distance_to(main.centre_salle()) > 150.0, "le Coffre est dans un coin de la boutique")
	var abri_avant: int = int(jeu_global.sauvegarde["pieces_abri"])
	j.pieces = 3
	j.position = main.position_coffre() + Vector2(30, 0)
	Input.action_press("gauche")
	await _attendre(10)
	_verifier(j.pieces == 2, "une poussee contre le Coffre depose une seule piece (%d)" % j.pieces)
	await _attendre(60)
	Input.action_release("gauche")
	_verifier(j.pieces == 0 and int(jeu_global.sauvegarde["pieces_abri"]) == abri_avant + 3, "en continuant a pousser, les pieces passent une a une")
	var relu = JSON.parse_string(FileAccess.get_file_as_string(jeu_global.FICHIER_SAUVEGARDE))
	_verifier(relu is Dictionary and int(relu["pieces_abri"]) == abri_avant + 3, "les pieces a l'abri sont enregistrees")

	# Bombe : casse une roche, qui reste cassee
	var salle_roches: Vector2i = voisin_objet
	for c in et.salles:
		if et.salles[c]["type"] == "combat":
			salle_roches = c
	main.salle_actuelle = salle_roches
	main._charger_salle()
	await _attendre(2)
	var nb_roches: int = main._roches.size()
	var roche: Vector2i = main._roches[0]
	var pos_roche: Vector2 = main.ORIGINE + Vector2(roche) * main.T + Vector2(16, 16)
	main._explosion(pos_roche)
	_verifier(main._roches.size() < nb_roches, "une bombe casse les roches proches")
	main._charger_salle()
	_verifier(not main._roches.has(roche), "une roche cassee le reste")
	j.bombes = 1
	Input.action_press("bombe")
	await _attendre(2)
	Input.action_release("bombe")
	_verifier(j.bombes == 0 and main.get_tree().get_nodes_in_group("bombes").size() == 1, "le joueur pose une bombe")

	# Poison : degats sur la duree, cumulables
	var cible = load("res://scripts/ennemi.gd").new()
	cible.type = "Braise"
	cible.position = Vector2(-500, -500)
	main.add_child(cible)
	await _attendre(1)
	var pv_cible: float = cible.pv
	cible.empoisonner()
	cible.empoisonner()
	await _attendre(65)
	_verifier(pv_cible - cible.pv > 1.5, "le poison cumule fait des degats sur la duree (%.1f)" % (pv_cible - cible.pv))
	cible.queue_free()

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
		if e.objet == e.boutique or e.objet == e.boss or e.boutique == e.boss or e.voisins(e.objet).size() != 1 or e.voisins(e.boutique).size() != 1:
			ok = false
			break
		var max_d := 0
		for c in e.salles:
			max_d = max(max_d, e.salles[c]["distance"])
		if e.salles[e.boss]["distance"] != max_d:
			# Le boss est le cul-de-sac le plus loin ; aucune salle n'est plus loin qu'un cul-de-sac.
			ok = false
			break
	_verifier(ok, "500 etages generes : 8 a 10 salles, boss au bout du chemin le plus long, objet et boutique en culs-de-sac")

	print("Termine : %d echec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
