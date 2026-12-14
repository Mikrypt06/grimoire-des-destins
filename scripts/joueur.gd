extends CharacterBody2D
## Le personnage joue : deplacement, tir en 4 directions, PV en demi-coeurs.

signal pv_changes
signal mort
signal touche
signal pose_bombe(position: Vector2)

const TIR := preload("res://scripts/tir.gd")
const RAYON := 10.0
const DESSIN := 1.6  # agrandissement du dessin du personnage

var nom := "Aren"
var couleur := Color("#e0533a")
var vitesse := 150.0
var cadence := 3.0  # tirs par seconde
var portee := 150.0
var degats := 3.0
var vitesse_tirs := 250.0

var chance := 1.0
var pv_max := 6  # en demi-coeurs
var pv := 6

# Inventaire du run
var pieces := 0
var bombes := 1
var cles := 0
var objets: Array[String] = []
var effets := {}  # effets speciaux actifs (comete, poison, perforant...)
var _stats_base := {}
var stats_affichees := {}  # statistiques actuelles sur l'echelle 0-5 (pour l'interface)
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
	_stats_base = s.duplicate()
	pv_max = int(s["pv"]) * 2
	pv = pv_max
	var d: Dictionary = Jeu.reglages.get("depart", {})
	pieces = int(d.get("pieces", 0))
	bombes = int(d.get("bombes", 1))
	cles = int(d.get("cles", 0))
	objets.clear()
	effets.clear()
	recalculer()


## Recalcule les statistiques : base du personnage + bonus des objets, puis conversion en valeurs de jeu.
func recalculer() -> void:
	var st := {}
	for k in ["vitesse", "cadence", "portee", "degats", "vitesse_tirs", "chance"]:
		st[k] = float(_stats_base[k])
	effets.clear()
	for id in objets:
		var o: Dictionary = Jeu.objets[id]
		for k in o["stats"]:
			st[k] += float(o["stats"][k])
		for e in o["effets"]:
			effets[e] = true
	for k in st:
		st[k] = maxf(st[k], 0.1)
	stats_affichees = st
	vitesse = Jeu.convertir("vitesse", st["vitesse"])
	cadence = Jeu.convertir("cadence", st["cadence"])
	portee = Jeu.convertir("portee", st["portee"])
	degats = Jeu.convertir("degats", st["degats"])
	vitesse_tirs = Jeu.convertir("vitesse_tirs", st["vitesse_tirs"])
	chance = st["chance"]
	pv_changes.emit()


func plafond_pieces() -> int:
	var b: Dictionary = Jeu.reglages["butin"]
	return int(b["plafond_bourse"]) if effets.has("bourse") else int(b["plafond_pieces"])


func ajouter_objet(id: String) -> void:
	objets.append(id)
	if "receptacle" in Jeu.objets[id]["effets"]:
		pv_max = mini(pv_max + 2, 24)
		pv = mini(pv + 2, pv_max)
	recalculer()


## Ramasse une piece, une cle, une bombe ou un demi-coeur. Renvoie false si c'est inutile (PV pleins).
func ramasser(genre: String) -> bool:
	match genre:
		"piece", "piece_or", "piece_platine":
			var valeur := int(Jeu.reglages["butin"]["types_pieces"][genre]["valeur"])
			pieces = mini(pieces + valeur, plafond_pieces())
		"cle":
			cles = mini(cles + 1, 99)
		"bombe":
			bombes = mini(bombes + 1, 99)
		"coeur":
			if pv >= pv_max:
				return false
			pv = mini(pv + 1, pv_max)
	pv_changes.emit()
	return true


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
	if Input.is_action_just_pressed("bombe") and bombes > 0:
		bombes -= 1
		pose_bombe.emit(position)
		pv_changes.emit()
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
	t.perforant = effets.has("perforant")
	t.poison = effets.has("poison")
	t.brulure = effets.has("brulure")
	t.comete = effets.has("comete")
	if t.poison:
		t.couleur = Color("#9ad84a")
	elif t.brulure:
		t.couleur = Color("#ff6a20")
	# Les tirs alternent legerement a gauche et a droite, comme deux yeux.
	_main_gauche = not _main_gauche
	var decalage := dir.orthogonal() * (2.0 if _main_gauche else -2.0)
	t.position = position + dir * 10.0 + decalage * 1.6
	get_parent().add_child(t)


func _verifier_contacts() -> void:
	for e in get_tree().get_nodes_in_group("ennemis"):
		if e.position.distance_to(position) < RAYON + e.rayon:
			recevoir_degats(e.degats_contact)


func recevoir_degats(quantite: float) -> void:
	if _invincible > 0.0 or pv <= 0:
		return
	pv = max(0, pv - int(quantite))
	touche.emit()
	_invincible = float(Jeu.reglages.get("invincibilite_apres_coup", 1.0))
	pv_changes.emit()
	if pv <= 0:
		mort.emit()
	queue_redraw()


func _draw() -> void:
	if _invincible > 0.0 and int(_invincible * 12.0) % 2 == 0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(DESSIN, DESSIN))
	var r6 := 6.0
	if pv <= 0:
		draw_circle(Vector2.ZERO, r6, Color(0.3, 0.3, 0.3))
		return
	draw_circle(Vector2(0, 5), r6 * 0.8, Color(0, 0, 0, 0.35))  # ombre
	draw_circle(Vector2.ZERO, r6, couleur)
	draw_arc(Vector2.ZERO, r6, 0, TAU, 16, couleur.darkened(0.5), 1.0)
	# Cornes du Belier
	draw_line(Vector2(-4, -4), Vector2(-7, -7), Color("#f3e6c8"), 2.0)
	draw_line(Vector2(4, -4), Vector2(7, -7), Color("#f3e6c8"), 2.0)
	# Yeux tournes vers la direction du regard
	var o := _regard * 2.0
	draw_circle(o + Vector2(-2, -1), 1.2, Color.WHITE)
	draw_circle(o + Vector2(2, -1), 1.2, Color.WHITE)
