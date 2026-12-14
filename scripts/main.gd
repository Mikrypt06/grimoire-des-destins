extends Node2D
## Une salle du chapitre 1 (Feu, variante Belier).
## Les portes se ferment tant qu'il reste des ennemis ; une porte ouverte mene a la salle suivante.

const JOUEUR := preload("res://scripts/joueur.gd")
const ENNEMI := preload("res://scripts/ennemi.gd")
const HUD := preload("res://scripts/hud.gd")

const T := 16  # taille d'une case
const COLONNES := 26
const LIGNES := 13
const ORIGINE := Vector2(32, 40)  # coin haut-gauche de l'interieur de la salle

var joueur: CharacterBody2D
var hud: Node2D
var numero_salle := 1
var portes_ouvertes := false
var ennemis_vaincus := 0
var _roches: Array[Vector2i] = []
var _corps_roches: Array[Node] = []
var _portes := {}  # nom -> position (bord interieur)
var _graine_sol := 0


func _ready() -> void:
	randomize()
	var interieur := Rect2(ORIGINE, Vector2(COLONNES * T, LIGNES * T))
	_portes = {
		"haut": Vector2(interieur.get_center().x, interieur.position.y),
		"bas": Vector2(interieur.get_center().x, interieur.end.y),
		"gauche": Vector2(interieur.position.x, interieur.get_center().y),
		"droite": Vector2(interieur.end.x, interieur.get_center().y),
	}
	_creer_murs(interieur)

	joueur = JOUEUR.new()
	joueur.position = interieur.get_center()
	add_child(joueur)
	joueur.mort.connect(_sur_mort)

	var couche := CanvasLayer.new()
	add_child(couche)
	hud = HUD.new()
	hud.jeu = self
	couche.add_child(hud)
	joueur.pv_changes.connect(hud.queue_redraw)

	_nouvelle_salle()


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


func _nouvelle_salle() -> void:
	_graine_sol = randi()
	for c in _corps_roches:
		c.queue_free()
	_corps_roches.clear()
	_roches.clear()
	for n in get_children():
		if n is Area2D:  # tirs restants
			n.queue_free()

	_placer_roches()
	_placer_ennemis()
	portes_ouvertes = get_tree().get_nodes_in_group("ennemis").is_empty()
	queue_redraw()
	hud.queue_redraw()


func _case_libre(c: Vector2i) -> bool:
	# Garde libres le centre et les abords des portes.
	var centre := Vector2i(COLONNES / 2, LIGNES / 2)
	if abs(c.x - centre.x) <= 2 and abs(c.y - centre.y) <= 1:
		return false
	if c.x <= 1 or c.y <= 1 or c.x >= COLONNES - 2 or c.y >= LIGNES - 2:
		return false
	return not _roches.has(c)


func _placer_roches() -> void:
	var nombre := randi_range(4, 9)
	var essais := 0
	while _roches.size() < nombre and essais < 200:
		essais += 1
		var c := Vector2i(randi_range(2, COLONNES - 3), randi_range(2, LIGNES - 3))
		var pos := ORIGINE + Vector2(c) * T + Vector2(T, T) / 2.0
		if not _case_libre(c) or pos.distance_to(joueur.position) < 40.0:
			continue
		_roches.append(c)
		_corps_roches.append(_ajouter_bloc(Rect2(ORIGINE + Vector2(c) * T, Vector2(T, T))))


func _placer_ennemis() -> void:
	var nombre := mini(2 + numero_salle, 9)
	var places := 0
	var essais := 0
	while places < nombre and essais < 300:
		essais += 1
		var c := Vector2i(randi_range(1, COLONNES - 2), randi_range(1, LIGNES - 2))
		var pos := ORIGINE + Vector2(c) * T + Vector2(T, T) / 2.0
		if _roches.has(c) or pos.distance_to(joueur.position) < 90.0:
			continue
		var e := ENNEMI.new()
		# Les Etincelles arrivent a partir de la deuxieme salle, une sur trois.
		e.type = "Etincelle" if numero_salle >= 2 and places % 3 == 2 else "Braise"
		e.position = pos
		e.cible = joueur
		e.vaincu.connect(_sur_ennemi_vaincu)
		add_child(e)
		places += 1


func _sur_ennemi_vaincu() -> void:
	ennemis_vaincus += 1
	# Le signal part juste avant la suppression : on compte ceux qui restent.
	await get_tree().process_frame
	if get_tree().get_nodes_in_group("ennemis").is_empty():
		portes_ouvertes = true
		queue_redraw()
	hud.queue_redraw()


func _physics_process(_delta: float) -> void:
	if joueur.pv <= 0:
		if Input.is_action_just_pressed("recommencer"):
			get_tree().reload_current_scene()
		return
	if not portes_ouvertes:
		return
	for nom in _portes:
		if joueur.position.distance_to(_portes[nom]) < 14.0:
			_passer_porte(nom)
			return


func _passer_porte(nom: String) -> void:
	numero_salle += 1
	var opposee: String = {"haut": "bas", "bas": "haut", "gauche": "droite", "droite": "gauche"}[nom]
	var entree: Vector2 = _portes[opposee]
	var vers_centre := (ORIGINE + Vector2(COLONNES, LIGNES) * T / 2.0 - entree).normalized()
	joueur.position = entree + vers_centre * 22.0
	_nouvelle_salle()


func _sur_mort() -> void:
	hud.queue_redraw()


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
	# Portes
	for nom in _portes:
		var p: Vector2 = _portes[nom]
		var horizontale: bool = nom == "haut" or nom == "bas"
		var taille := Vector2(28, T) if horizontale else Vector2(T, 28)
		var decal := Vector2.ZERO
		match nom:
			"haut": decal = Vector2(0, -T / 2.0)
			"bas": decal = Vector2(0, T / 2.0)
			"gauche": decal = Vector2(-T / 2.0, 0)
			"droite": decal = Vector2(T / 2.0, 0)
		var r := Rect2(p + decal - taille / 2.0, taille)
		if portes_ouvertes:
			draw_rect(r, Color("#050203"))
			draw_rect(r, Color("#ffb347"), false, 1.0)
		else:
			draw_rect(r, Color("#5a2a1e"))
			draw_rect(r, Color("#8a4a2e"), false, 1.0)
	# Roches
	for c in _roches:
		var p := ORIGINE + Vector2(c) * T
		draw_rect(Rect2(p + Vector2(1, 2), Vector2(T - 2, T - 2)), Color("#140a0a"))
		draw_rect(Rect2(p + Vector2(1, 0), Vector2(T - 2, T - 3)), Color("#5c4a46"))
		draw_rect(Rect2(p + Vector2(3, 2), Vector2(5, 3)), Color("#7a6862"))
