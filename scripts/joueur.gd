extends CharacterBody2D
## Le personnage joue : deplacement, tir en 4 directions, PV en demi-coeurs.

signal pv_changes
signal mort

const TIR := preload("res://scripts/tir.gd")
const RAYON := 6.0

var nom := "Aren"
var couleur := Color("#e0533a")
var vitesse := 150.0
var cadence := 3.0  # tirs par seconde
var portee := 150.0
var degats := 3.0
var vitesse_tirs := 250.0

var pv_max := 6  # en demi-coeurs
var pv := 6
var _invincible := 0.0
var _recharge := 0.0
var _regard := Vector2.DOWN
var _main_gauche := false


func _ready() -> void:
	collision_layer = Jeu.COUCHE_JOUEUR
	collision_mask = Jeu.COUCHE_MURS
	var forme := CollisionShape2D.new()
	var cercle := CircleShape2D.new()
	cercle.radius = RAYON
	forme.shape = cercle
	add_child(forme)
	charger(Jeu.reglages.get("personnage_depart", "Aren"))


func charger(nom_perso: String) -> void:
	var s := Jeu.stats_personnage(nom_perso)
	nom = nom_perso
	couleur = Color(s["couleur"])
	vitesse = Jeu.convertir("vitesse", s["vitesse"])
	cadence = Jeu.convertir("cadence", s["cadence"])
	portee = Jeu.convertir("portee", s["portee"])
	degats = Jeu.convertir("degats", s["degats"])
	vitesse_tirs = Jeu.convertir("vitesse_tirs", s["vitesse_tirs"])
	pv_max = int(s["pv"]) * 2
	pv = pv_max
	pv_changes.emit()


func _physics_process(delta: float) -> void:
	if pv <= 0:
		return
	# Inertie : le personnage accelere et freine au lieu de partir et s'arreter net.
	var dir := Input.get_vector("gauche", "droite", "haut", "bas")
	var r: Dictionary = Jeu.reglages.get("inertie", {})
	var taux: float = float(r.get("acceleration", 9.0)) if dir != Vector2.ZERO else float(r.get("freinage", 7.0))
	velocity = velocity.lerp(dir * vitesse, clampf(taux * delta, 0.0, 1.0))
	if dir == Vector2.ZERO and velocity.length() < 4.0:
		velocity = Vector2.ZERO
	move_and_slide()

	_invincible = max(0.0, _invincible - delta)
	_recharge = max(0.0, _recharge - delta)
	var tir := _direction_tir()
	if tir != Vector2.ZERO:
		_regard = tir
		if _recharge <= 0.0:
			_tirer(tir)
			_recharge = 1.0 / cadence
	_verifier_contacts()
	queue_redraw()


func _direction_tir() -> Vector2:
	var v := Input.get_vector("tir_gauche", "tir_droite", "tir_haut", "tir_bas")
	if v.length() < 0.3:
		return Vector2.ZERO
	# Tir en 4 directions seulement : on garde l'axe dominant.
	if abs(v.x) > abs(v.y):
		return Vector2(sign(v.x), 0)
	return Vector2(0, sign(v.y))


func _tirer(dir: Vector2) -> void:
	var t := TIR.new()
	t.direction = dir
	t.vitesse = vitesse_tirs
	t.portee = portee
	t.degats = degats
	t.couleur = Color("#ffb347")
	t.du_joueur = true
	# Inertie des tirs : le tir garde une partie du mouvement du personnage, comme dans Isaac.
	var r: Dictionary = Jeu.reglages.get("tirs", {})
	var lateral := velocity.project(dir.orthogonal())
	var avant := velocity.project(dir)
	t.elan = lateral * float(r.get("heritage_lateral", 0.7)) + avant * float(r.get("heritage_avant", 0.35))
	t.part_chute = float(r.get("part_chute", 0.3))
	# Les tirs alternent legerement a gauche et a droite, comme deux yeux.
	_main_gauche = not _main_gauche
	var decalage := dir.orthogonal() * (2.0 if _main_gauche else -2.0)
	t.position = position + dir * 6.0 + decalage
	get_parent().add_child(t)


func _verifier_contacts() -> void:
	for e in get_tree().get_nodes_in_group("ennemis"):
		if e.position.distance_to(position) < RAYON + e.rayon:
			recevoir_degats(e.degats_contact)


func recevoir_degats(quantite: float) -> void:
	if _invincible > 0.0 or pv <= 0:
		return
	pv = max(0, pv - int(quantite))
	_invincible = float(Jeu.reglages.get("invincibilite_apres_coup", 1.0))
	pv_changes.emit()
	if pv <= 0:
		mort.emit()
	queue_redraw()


func _draw() -> void:
	if _invincible > 0.0 and int(_invincible * 12.0) % 2 == 0:
		return
	if pv <= 0:
		draw_circle(Vector2.ZERO, RAYON, Color(0.3, 0.3, 0.3))
		return
	draw_circle(Vector2(0, 5), RAYON * 0.8, Color(0, 0, 0, 0.35))  # ombre
	draw_circle(Vector2.ZERO, RAYON, couleur)
	draw_arc(Vector2.ZERO, RAYON, 0, TAU, 16, couleur.darkened(0.5), 1.0)
	# Cornes du Belier
	draw_line(Vector2(-4, -4), Vector2(-7, -7), Color("#f3e6c8"), 2.0)
	draw_line(Vector2(4, -4), Vector2(7, -7), Color("#f3e6c8"), 2.0)
	# Yeux tournes vers la direction du regard
	var o := _regard * 2.0
	draw_circle(o + Vector2(-2, -1), 1.2, Color.WHITE)
	draw_circle(o + Vector2(2, -1), 1.2, Color.WHITE)
