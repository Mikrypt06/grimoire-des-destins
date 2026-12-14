extends Node2D
## Un etage du chapitre 1 (Feu, variante Belier), salle par salle.
## Les portes se ferment tant qu'il reste des ennemis ; une salle videe le reste.

const JOUEUR := preload("res://scripts/joueur.gd")
const ENNEMI := preload("res://scripts/ennemi.gd")
const HUD := preload("res://scripts/hud.gd")
const ETAGE := preload("res://scripts/etage.gd")
const RAMASSABLE := preload("res://scripts/ramassable.gd")
const BOMBE := preload("res://scripts/bombe.gd")
const PAPESSE := preload("res://scripts/papesse.gd")

const T := 32  # taille d'une case
const COLONNES := 13  # comme une salle d'Isaac : 13 x 7 cases
const LIGNES := 7
const ORIGINE := Vector2(48, 32)  # coin haut-gauche de l'interieur de la salle

var joueur: CharacterBody2D
var hud: Node2D
var etage: RefCounted
var numero_etage := 1
var salle_actuelle := Vector2i.ZERO
var portes_ouvertes := false
var trappe_active := false
var victoire := false
var ennemis_vaincus := 0
var _roches: Array[Vector2i] = []
var _corps_roches: Array[Node] = []
var _portes := {}  # nom -> position (bord interieur)
var _graine_sol := 0
var _rng := RandomNumberGenerator.new()
var touche_cet_etage := false
var objets_sortis: Array[String] = []  # objets deja proposes ce run (jamais deux fois)
var message_titre := ""
var message_texte := ""
var message_temps := 0.0
var _rythme_coffre := 0.0
var _anim_coffre := 0.0  # piece qui saute dans le coffre
var _corps_coffre: Node = null


func _ready() -> void:
	_rng.randomize()
	var interieur := Rect2(ORIGINE, Vector2(COLONNES * T, LIGNES * T))
	_portes = {
		"haut": Vector2(interieur.get_center().x, interieur.position.y),
		"bas": Vector2(interieur.get_center().x, interieur.end.y),
		"gauche": Vector2(interieur.position.x, interieur.get_center().y),
		"droite": Vector2(interieur.end.x, interieur.get_center().y),
	}
	_creer_murs(interieur)

	joueur = JOUEUR.new()
	joueur.position = centre_salle()
	add_child(joueur)
	joueur.mort.connect(_sur_mort)
	joueur.pose_bombe.connect(_sur_pose_bombe)
	joueur.touche.connect(func(): touche_cet_etage = true)
	Jeu.objectif_accompli.connect(_sur_objectif)
	Jeu.compter("parties")

	var couche := CanvasLayer.new()
	add_child(couche)
	hud = HUD.new()
	hud.jeu = self
	couche.add_child(hud)
	joueur.pv_changes.connect(hud.queue_redraw)

	_nouvel_etage()


func centre_salle() -> Vector2:
	return ORIGINE + Vector2(COLONNES, LIGNES) * T / 2.0


func nom_etage() -> String:
	return "Chapitre 1 - Étage " + ("I" if numero_etage == 1 else "II")


func _nouvel_etage() -> void:
	var r: Array = Jeu.reglages.get("salles_par_etage", [8, 10])
	etage = ETAGE.generer(int(r[0]), int(r[1]), _rng)
	salle_actuelle = etage.depart
	trappe_active = false
	touche_cet_etage = false
	_preparer_etage()
	joueur.position = centre_salle()
	_charger_salle()


func _creer_murs(r: Rect2) -> void:
	var e := float(T)
	_ajouter_bloc(Rect2(r.position.x - e, r.position.y - e, r.size.x + 2 * e, e))  # haut
	_ajouter_bloc(Rect2(r.position.x - e, r.end.y, r.size.x + 2 * e, e))  # bas
	_ajouter_bloc(Rect2(r.position.x - e, r.position.y, e, r.size.y))  # gauche
	_ajouter_bloc(Rect2(r.end.x, r.position.y, e, r.size.y))  # droite


func _ajouter_bloc(r: Rect2) -> StaticBody2D:
	var corps := StaticBody2D.new()
	corps.collision_layer = Jeu.COUCHE_MURS
	corps.collision_mask = 0
	corps.position = r.get_center()
	var forme := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	forme.shape = rect
	corps.add_child(forme)
	add_child(corps)
	return corps


func salle() -> Dictionary:
	return etage.salles[salle_actuelle]


func porte_existe(nom: String) -> bool:
	return etage.salles.has(salle_actuelle + etage.DIRECTIONS[nom])


func salle_voisine(nom: String) -> Dictionary:
	return etage.salles.get(salle_actuelle + etage.DIRECTIONS[nom], {})


## Remplit la salle d'objet, la boutique et une salle a cle garantie, au debut de l'etage.
func _preparer_etage() -> void:
	var o: Dictionary = etage.salles[etage.objet]
	# Comme dans Isaac : au premier etage, la salle d'objet est toujours ouverte.
	if numero_etage == 1:
		o["verrouillee"] = false
	var id_tresor := tirer_objet("tresor")
	if id_tresor != "":
		o["sol"].append({"genre": "objet", "objet": id_tresor, "prix": 0,
			"x": centre_salle().x, "y": centre_salle().y})
	var b: Dictionary = etage.salles[etage.boutique]
	var reg: Dictionary = Jeu.reglages["boutique"]
	var c := centre_salle()
	var articles := [
		{"genre": "objet", "objet": tirer_objet("boutique"), "prix": int(reg["prix_objet"]), "x": c.x - 96, "y": c.y + 32},
		{"genre": "objet", "objet": tirer_objet("boutique"), "prix": int(reg["prix_objet"]), "x": c.x - 32, "y": c.y + 32},
		{"genre": "cle", "objet": "", "prix": int(reg["prix_cle"]), "x": c.x + 32, "y": c.y + 32},
		{"genre": "coeur", "objet": "", "prix": int(reg["prix_coeur"]), "x": c.x + 96, "y": c.y + 32},
	]
	for art in articles:
		if art["genre"] != "objet" or art["objet"] != "":
			b["sol"].append(art)
	b["coffre"] = _rng.randf() < float(reg["chance_coffre"])
	# Une salle de combat laisse toujours une cle : la salle d'objet ne reste jamais fermee faute de cle.
	var combats: Array = []
	for pos in etage.salles:
		if etage.salles[pos]["type"] == "combat":
			combats.append(pos)
	if not combats.is_empty():
		etage.salles[combats[_rng.randi() % combats.size()]]["butin_garanti"] = "cle"


## Tire un objet d'une reserve. Les objets qui partagent un tag avec ceux du joueur sont un peu favorises.
func tirer_objet(reserve: String) -> String:
	var candidats: Array = []
	var poids: Array = []
	var total := 0.0
	var tags_joueur := {}
	for id in joueur.objets:
		for t in Jeu.objets[id]["tags"]:
			tags_joueur[t] = true
	for id in Jeu.objets:
		var o: Dictionary = Jeu.objets[id]
		if not reserve in o["reserves"] or id in joueur.objets or id in objets_sortis:
			continue
		var w := 1.0
		for t in o["tags"]:
			if tags_joueur.has(t):
				w += 0.5
		candidats.append(id)
		poids.append(w)
		total += w
	if candidats.is_empty():
		# Reserve epuisee : on prend n'importe quel objet pas encore possede ni propose.
		for id in Jeu.objets:
			if not id in joueur.objets and not id in objets_sortis:
				candidats.append(id)
				poids.append(1.0)
				total += 1.0
	if candidats.is_empty():
		return ""
	var r := _rng.randf() * total
	for i in candidats.size():
		r -= poids[i]
		if r <= 0.0:
			objets_sortis.append(candidats[i])
			return candidats[i]
	objets_sortis.append(candidats[-1])
	return candidats[-1]


func _sauver_sol() -> void:
	if etage == null or not etage.salles.has(salle_actuelle):
		return
	var sol: Array = []
	for n in get_children():
		if n.is_in_group("ramassables"):
			sol.append(n.vers_donnees())
	salle()["sol"] = sol


func _poser(genre: String, pos: Vector2, objet_id := "", prix := 0) -> void:
	var r := RAMASSABLE.new()
	r.genre = genre
	r.objet_id = objet_id
	r.prix = prix
	r.position = pos
	r.add_to_group("ramassables")
	add_child(r)


func _charger_salle() -> void:
	var s := salle()
	s["visitee"] = true
	_graine_sol = s["graine"]
	for c in _corps_roches:
		c.queue_free()
	_corps_roches.clear()
	_roches.clear()
	for n in get_children():
		if n is Area2D or n.is_in_group("ennemis") or n.is_in_group("ramassables") or n.is_in_group("bombes") or n.has_method("est_sceau"):
			n.remove_from_group("ennemis")
			n.remove_from_group("ramassables")
			n.queue_free()

	# Les roches dependent de la graine de la salle : elles restent les memes a chaque visite.
	var rng := RandomNumberGenerator.new()
	rng.seed = s["graine"]
	if s["type"] == "combat":
		_placer_roches(rng, s["roches_detruites"])
	for d in s["sol"]:
		_poser(d["genre"], Vector2(d["x"], d["y"]), d["objet"], int(d["prix"]))
	if not s["nettoyee"]:
		_placer_ennemis(s)
	portes_ouvertes = s["nettoyee"]
	trappe_active = s["type"] == "boss" and s["nettoyee"]
	if _corps_coffre:
		_corps_coffre.queue_free()
		_corps_coffre = null
	if s.get("coffre", false):
		_corps_coffre = _ajouter_bloc(Rect2(position_coffre() - Vector2(15, 10), Vector2(30, 20)))
	if s["type"] == "boutique":
		montrer_message("Le Bateleur", "Approche, voyageur. Touche un article pour l'acheter.")
	queue_redraw()
	hud.queue_redraw()


func _case_libre(c: Vector2i) -> bool:
	# Garde libres le centre et l'entree de chaque porte.
	var centre := Vector2i(COLONNES / 2, LIGNES / 2)
	if abs(c.x - centre.x) <= 1 and abs(c.y - centre.y) <= 1:
		return false
	for p in _cases_portes():
		if abs(c.x - p.x) + abs(c.y - p.y) <= 1:
			return false
	return not _roches.has(c)


func _cases_portes() -> Array[Vector2i]:
	return [Vector2i(COLONNES / 2, 0), Vector2i(COLONNES / 2, LIGNES - 1), Vector2i(0, LIGNES / 2), Vector2i(COLONNES - 1, LIGNES / 2)]


## Verifie que toutes les portes restent accessibles depuis le centre malgre les roches.
func _tout_accessible(roches: Array[Vector2i]) -> bool:
	var depart := Vector2i(COLONNES / 2, LIGNES / 2)
	var vu := {depart: true}
	var file: Array[Vector2i] = [depart]
	while not file.is_empty():
		var c: Vector2i = file.pop_front()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= COLONNES or n.y >= LIGNES or vu.has(n) or roches.has(n):
				continue
			vu[n] = true
			file.append(n)
	return vu.size() == COLONNES * LIGNES - roches.size()


func _placer_roches(rng: RandomNumberGenerator, detruites: Array) -> void:
	var nombre := rng.randi_range(3, 7)
	var essais := 0
	var places: Array[Vector2i] = []
	while places.size() < nombre and essais < 200:
		essais += 1
		var c := Vector2i(rng.randi_range(0, COLONNES - 1), rng.randi_range(0, LIGNES - 1))
		if not _case_libre(c) or places.has(c):
			continue
		places.append(c)
		if not _tout_accessible(places):
			places.erase(c)
			continue
	for c in places:
		if [c.x, c.y] in detruites:
			continue
		_roches.append(c)
		_corps_roches.append(_ajouter_bloc(Rect2(ORIGINE + Vector2(c) * T, Vector2(T, T))))


func _placer_boss() -> void:
	var b := PAPESSE.new()
	b.position = centre_salle() + Vector2(0, -50)
	b.cible = joueur
	b.vaincu.connect(_sur_ennemi_vaincu)
	add_child(b)
	if numero_etage >= 2:
		b.pv *= float(Jeu.reglages["ennemis"]["Papesse"].get("pv_etage_2", 1.3))
		b.pv_max = b.pv
	montrer_message(b.nom, "Les portes se scellent.")


func _placer_ennemis(s: Dictionary) -> void:
	if s["type"] == "boss":
		_placer_boss()
		return
	var nombre: int = mini(2 + int(s["distance"]) + numero_etage - 1, 7)
	var etincelles: bool = numero_etage >= 2 or int(s["distance"]) >= 2
	var places := 0
	var essais := 0
	while places < nombre and essais < 300:
		essais += 1
		var c := Vector2i(_rng.randi_range(0, COLONNES - 1), _rng.randi_range(0, LIGNES - 1))
		var pos := ORIGINE + Vector2(c) * T + Vector2(T, T) / 2.0 + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
		if _roches.has(c) or pos.distance_to(joueur.position) < 110.0:
			continue
		var e := ENNEMI.new()
		# Une Etincelle sur trois, a partir des salles eloignees du depart.
		e.type = "Etincelle" if etincelles and places % 3 == 2 else "Braise"
		e.position = pos
		e.cible = joueur
		e.vaincu.connect(_sur_ennemi_vaincu)
		add_child(e)
		places += 1


func _sur_ennemi_vaincu() -> void:
	ennemis_vaincus += 1
	# Le signal part juste avant la suppression : on compte ceux qui restent.
	await get_tree().process_frame
	if get_tree().get_nodes_in_group("ennemis").is_empty() and not portes_ouvertes:
		_salle_videe()
	hud.queue_redraw()


func _salle_videe() -> void:
	var s := salle()
	s["nettoyee"] = true
	portes_ouvertes = true
	trappe_active = s["type"] == "boss"
	var c := centre_salle()
	if s["type"] == "boss":
		Jeu.accomplir("papesse")
		# Chaque boss laisse un objet.
		var id := tirer_objet("boss")
		if id == "":
			id = tirer_objet("tresor")
		if id != "":
			_poser("objet", c + Vector2(0, -64), id)
	elif s.has("butin_garanti"):
		_poser(s["butin_garanti"], c)
		s.erase("butin_garanti")
	else:
		_butin_aleatoire(c)
	queue_redraw()


func _butin_aleatoire(pos: Vector2) -> void:
	var b: Dictionary = Jeu.reglages["butin"]
	if _rng.randf() > float(b["chance"]) + joueur.chance * float(b["bonus_chance"]):
		return
	var total := 0.0
	for k in b["poids"]:
		total += float(b["poids"][k])
	var r := _rng.randf() * total
	for k in b["poids"]:
		r -= float(b["poids"][k])
		if r <= 0.0:
			if k == "piece":
				for i in _rng.randi_range(1, int(b["pieces_max"])):
					_poser(_type_piece(), pos + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-10, 10)))
			else:
				_poser(k, pos)
			return


## Piece d'argent (1), d'or (5) ou de platine (10), selon leurs poids.
func _type_piece() -> String:
	var types: Dictionary = Jeu.reglages["butin"]["types_pieces"]
	var total := 0.0
	for t in types:
		total += float(types[t]["poids"])
	var r := _rng.randf() * total
	for t in types:
		r -= float(types[t]["poids"])
		if r <= 0.0:
			return t
	return "piece"


func montrer_message(titre: String, texte: String) -> void:
	message_titre = titre
	message_texte = texte
	message_temps = 3.5


func _physics_process(delta: float) -> void:
	message_temps = maxf(0.0, message_temps - delta)
	if joueur.pv <= 0 or victoire:
		if Input.is_action_just_pressed("recommencer"):
			get_tree().reload_current_scene()
		return
	_ramasser()
	_coffre(delta)
	if not portes_ouvertes:
		return
	if trappe_active and joueur.position.distance_to(centre_salle()) < 14.0:
		_prendre_trappe()
		return
	for nom in _portes:
		if porte_existe(nom) and joueur.position.distance_to(_portes[nom]) < 14.0:
			var v := salle_voisine(nom)
			if v.get("verrouillee", false):
				if joueur.cles <= 0:
					if message_temps <= 0.0:
						montrer_message("Porte dorée", "Il faut une clé.")
					continue
				joueur.cles -= 1
				v["verrouillee"] = false
				joueur.pv_changes.emit()
			_passer_porte(nom)
			return


func _ramasser() -> void:
	for n in get_children():
		if not n.is_in_group("ramassables") or n.position.distance_to(joueur.position) > 17.0:
			continue
		if n.prix > 0:
			if joueur.pieces < n.prix:
				continue
		if n.genre == "objet":
			if n.prix > 0:
				Jeu.accomplir("client")
			joueur.pieces -= n.prix
			joueur.ajouter_objet(n.objet_id)
			var o: Dictionary = Jeu.objets[n.objet_id]
			montrer_message(o["nom"], o["phrase"])
			var vus: Array = Jeu.sauvegarde["objets_vus"]
			if not n.objet_id in vus:
				vus.append(n.objet_id)
				Jeu.enregistrer()
			if vus.size() >= 5:
				Jeu.accomplir("collection")
		else:
			if not joueur.ramasser(n.genre):
				continue
			if n.genre == "piece_platine":
				Jeu.accomplir("platine")
			joueur.pieces -= n.prix
		joueur.pv_changes.emit()
		n.remove_from_group("ramassables")
		n.queue_free()


## Coffre de depot (boutique), dans un coin. C'est un obstacle : chaque poussee contre lui
## y depose une seule piece, comme la machine a dons d'Isaac.
func position_coffre() -> Vector2:
	return ORIGINE + Vector2(T * 1.5, T * 1.5)


func _coffre(delta: float) -> void:
	_rythme_coffre = maxf(0.0, _rythme_coffre - delta)
	_anim_coffre = maxf(0.0, _anim_coffre - delta)
	if not salle().get("coffre", false):
		return
	var vers_coffre := position_coffre() - joueur.position
	var contre := vers_coffre.length() < 28.0 and joueur.velocity.dot(vers_coffre.normalized()) > -5.0 \
		and Input.get_vector("gauche", "droite", "haut", "bas").dot(vers_coffre.normalized()) > 0.3
	if contre and joueur.pieces > 0 and _rythme_coffre <= 0.0:
		_rythme_coffre = float(Jeu.reglages["boutique"].get("rythme_coffre", 0.4))
		_anim_coffre = 0.35
		joueur.pieces -= 1
		Jeu.sauvegarde["pieces_abri"] = int(Jeu.sauvegarde["pieces_abri"]) + 1
		if int(Jeu.sauvegarde["pieces_abri"]) >= 25:
			Jeu.accomplir("prevoyance")
		Jeu.enregistrer()
		joueur.pv_changes.emit()
		queue_redraw()


func _sur_pose_bombe(pos: Vector2) -> void:
	var b := BOMBE.new()
	b.meche = float(Jeu.reglages["bombes"]["meche"])
	b.position = pos
	b.add_to_group("bombes")
	b.explose.connect(_explosion)
	add_child(b)


func _explosion(pos: Vector2) -> void:
	var reg: Dictionary = Jeu.reglages["bombes"]
	var rayon := float(reg["rayon"])
	for e in get_tree().get_nodes_in_group("ennemis"):
		if e.position.distance_to(pos) < rayon + e.rayon:
			e.recevoir_degats(float(reg["degats_ennemis"]))
	if joueur.position.distance_to(pos) < rayon:
		joueur.recevoir_degats(int(reg["degats_joueur"]))
	# Les roches touchees sont detruites, et le restent.
	for i in range(_roches.size() - 1, -1, -1):
		var c := _roches[i]
		var centre := ORIGINE + Vector2(c) * T + Vector2(T, T) / 2.0
		if centre.distance_to(pos) < rayon + T / 2.0:
			salle()["roches_detruites"].append([c.x, c.y])
			if Jeu.compter("roches_cassees") >= 10:
				Jeu.accomplir("demolisseur")
			_corps_roches[i].queue_free()
			_corps_roches.remove_at(i)
			_roches.remove_at(i)
	queue_redraw()


func _prendre_trappe() -> void:
	if not touche_cet_etage:
		Jeu.accomplir("intouchable")
	if numero_etage >= 2:
		victoire = true
		Jeu.accomplir("chapitre1")
		Jeu.compter("victoires")
		hud.queue_redraw()
		return
	_sauver_sol()
	numero_etage += 1
	_nouvel_etage()


func _passer_porte(nom: String) -> void:
	_sauver_sol()
	salle_actuelle += etage.DIRECTIONS[nom]
	var opposee: String = {"haut": "bas", "bas": "haut", "gauche": "droite", "droite": "gauche"}[nom]
	var entree: Vector2 = _portes[opposee]
	joueur.position = entree + (centre_salle() - entree).normalized() * 34.0
	_charger_salle()


func _sur_mort() -> void:
	Jeu.compter("morts")
	hud.queue_redraw()


func _sur_objectif(id: String) -> void:
	var o: Dictionary = Jeu.objectifs[id]
	montrer_message("Grimoire : carte retournée", "%s - %s" % [o["nom"], o["texte"]])


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _graine_sol
	# Sol : plaines volcaniques (rouge et noir).
	# Murs
	var interieur := Rect2(ORIGINE, Vector2(COLONNES * T, LIGNES * T))
	var exterieur := interieur.grow(T)
	draw_rect(exterieur, Color("#120809"))
	draw_rect(exterieur.grow(-3), Color("#3a1e1a"))
	draw_rect(interieur, Color("#2a1416"))
	for y in LIGNES:
		for x in COLONNES:
			var base := Color("#2a1416") if (x + y) % 2 == 0 else Color("#301719")
			draw_rect(Rect2(ORIGINE + Vector2(x, y) * T, Vector2(T, T)), base)
	for i in 18:
		var p := ORIGINE + Vector2(rng.randf() * COLONNES * T, rng.randf() * LIGNES * T)
		draw_rect(Rect2(p, Vector2(2, 2)), Color("#7a2a1a"))
	# Commandes dessinees au sol de la premiere salle, comme dans Isaac.
	if numero_etage == 1 and salle_actuelle == etage.depart:
		_dessiner_commandes()
	# Portes
	for nom in _portes:
		if not porte_existe(nom):
			continue
		var voisine := salle_voisine(nom)
		var vers_boss: bool = voisine["type"] == "boss" or salle()["type"] == "boss"
		var doree: bool = voisine["type"] == "objet" or salle()["type"] == "objet"
		var p: Vector2 = _portes[nom]
		var horizontale: bool = nom == "haut" or nom == "bas"
		var taille := Vector2(40, 22) if horizontale else Vector2(22, 40)
		var decal := Vector2.ZERO
		match nom:
			"haut": decal = Vector2(0, -11)
			"bas": decal = Vector2(0, 11)
			"gauche": decal = Vector2(-11, 0)
			"droite": decal = Vector2(11, 0)
		var r := Rect2(p + decal - taille / 2.0, taille)
		if vers_boss:
			draw_rect(r.grow(2), Color("#8a1010"))
		elif doree:
			draw_rect(r.grow(2), Color("#d8a820"))
		if voisine.get("verrouillee", false):
			draw_rect(r, Color("#b88a18"))
			draw_circle(r.get_center(), 2.5, Color("#3a2a08"))
			continue
		if portes_ouvertes:
			draw_rect(r, Color("#050203"))
			draw_rect(r, Color("#ff3a2a") if vers_boss else Color("#ffb347"), false, 1.0)
		else:
			draw_rect(r, Color("#5a2a1e"))
			draw_rect(r, Color("#8a4a2e"), false, 1.0)
	# Roches
	for c in _roches:
		var p := ORIGINE + Vector2(c) * T
		draw_rect(Rect2(p + Vector2(2, 5), Vector2(T - 4, T - 5)), Color("#140a0a"))
		draw_rect(Rect2(p + Vector2(2, 1), Vector2(T - 4, T - 6)), Color("#5c4a46"))
		draw_rect(Rect2(p + Vector2(4, 0), Vector2(T - 8, 2)), Color("#5c4a46"))
		draw_rect(Rect2(p + Vector2(5, 4), Vector2(10, 5)), Color("#7a6862"))
		draw_rect(Rect2(p + Vector2(18, 14), Vector2(6, 3)), Color("#4a3a36"))
	# Trappe vers l'etage suivant
	if trappe_active:
		var c := Vector2.ZERO
		draw_set_transform(centre_salle(), 0.0, Vector2(1.6, 1.6))
		draw_rect(Rect2(c - Vector2(11, 9), Vector2(22, 18)), Color("#5a3a1e"))
		draw_rect(Rect2(c - Vector2(9, 7), Vector2(18, 14)), Color("#050203"))
		for i in 3:
			draw_line(c + Vector2(-7, -4 + i * 4), c + Vector2(7, -4 + i * 4), Color("#2a1a10"), 1.0)
		draw_set_transform(Vector2.ZERO)
	# Coffre de depot (boutique)
	if salle().get("coffre", false):
		var p := Vector2.ZERO
		draw_set_transform(position_coffre(), 0.0, Vector2(1.6, 1.6))
		draw_rect(Rect2(p - Vector2(10, 6), Vector2(20, 13)), Color("#3a2410"))
		draw_rect(Rect2(p - Vector2(9, 5), Vector2(18, 5)), Color("#7a4a1e"))
		draw_rect(Rect2(p - Vector2(9, 0), Vector2(18, 6)), Color("#6a3a14"))
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("#e0b030"))
		if _anim_coffre > 0.0:
			var k := 1.0 - _anim_coffre / 0.35
			draw_circle(p + Vector2(0, -8 - sin(k * PI) * 8.0), 2.0, Color("#b8c0c8"))
		draw_set_transform(Vector2.ZERO)
	# Le Bateleur (marchand)
	if salle()["type"] == "boutique":
		var m := Vector2.ZERO
		draw_set_transform(centre_salle() + Vector2(0, -22), 0.0, Vector2(1.6, 1.6))
		draw_circle(m + Vector2(0, 6), 6, Color(0, 0, 0, 0.35))
		draw_circle(m, 7, Color("#6a2a8a"))
		draw_rect(Rect2(m + Vector2(-8, -11), Vector2(16, 3)), Color("#2a1030"))
		draw_rect(Rect2(m + Vector2(-5, -16), Vector2(10, 6)), Color("#2a1030"))
		draw_circle(m + Vector2(-2, -1), 1.2, Color.WHITE)
		draw_circle(m + Vector2(2, -1), 1.2, Color.WHITE)
		draw_set_transform(Vector2.ZERO)


func _touche(centre: Vector2, texte: String) -> void:
	var craie := Color(0.95, 0.85, 0.75, 0.22)
	var r := Rect2(centre - Vector2(8, 8), Vector2(16, 16))
	draw_rect(r, craie, false, 1.0)
	# Fleches dessinees (la police par defaut n'a pas ces caracteres).
	var fleches := {"↑": Vector2.UP, "↓": Vector2.DOWN, "←": Vector2.LEFT, "→": Vector2.RIGHT}
	if fleches.has(texte):
		var d: Vector2 = fleches[texte]
		var o := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([centre + d * 4, centre - d * 2 + o * 4, centre - d * 2 - o * 4]), craie)
		draw_line(centre - d * 2, centre - d * 5, craie, 2.0)
		return
	draw_string(ThemeDB.fallback_font, centre + Vector2(-8, 4), texte, HORIZONTAL_ALIGNMENT_CENTER, 16, 10, craie)


func _dessiner_commandes() -> void:
	var police := ThemeDB.fallback_font
	var craie := Color(0.95, 0.85, 0.75, 0.22)
	var c := centre_salle()
	# Se deplacer : Z Q S D
	var g := c + Vector2(-130, -20)
	_touche(g + Vector2(0, -18), "Z")
	_touche(g + Vector2(-18, 0), "Q")
	_touche(g, "S")
	_touche(g + Vector2(18, 0), "D")
	draw_string(police, g + Vector2(-40, 26), "Se déplacer", HORIZONTAL_ALIGNMENT_CENTER, 80, 8, craie)
	# Tirer : fleches
	var d := c + Vector2(130, -20)
	_touche(d + Vector2(0, -18), "↑")
	_touche(d + Vector2(-18, 0), "←")
	_touche(d, "↓")
	_touche(d + Vector2(18, 0), "→")
	draw_string(police, d + Vector2(-40, 26), "Tirer", HORIZONTAL_ALIGNMENT_CENTER, 80, 8, craie)
	# Bombe
	var b := c + Vector2(0, 50)
	_touche(b, "E")
	draw_string(police, b + Vector2(-40, 20), "Bombe", HORIZONTAL_ALIGNMENT_CENTER, 80, 8, craie)
	draw_string(police, Vector2(ORIGINE.x, c.y + 98), "Tab : Grimoire   ·   Manette : stick gauche, stick droit ou A B X Y, LB bombe, Select Grimoire",
		HORIZONTAL_ALIGNMENT_CENTER, COLONNES * T, 8, craie)
