extends CharacterBody2D
## Ennemis du chapitre 1 : Braise (poursuite) et Etincelle (tir droit).

const TIR := preload("res://scripts/tir.gd")

signal vaincu

var type := "Braise"
var pv := 8.0
var vitesse := 45.0
var degats_contact := 1
var rayon := 6.0
var couleur := Color.ORANGE
var cible: Node2D
var _recharge := 1.0
var _flash := 0.0
var _temps := 0.0
var _doses_poison: Array[float] = []  # temps restant de chaque dose
var _brulure := 0.0
var _tic := 0.0


func _ready() -> void:
	add_to_group("ennemis")
	var s: Dictionary = Jeu.reglages["ennemis"][type]
	pv = float(s["pv"])
	vitesse = float(s["vitesse"])
	degats_contact = int(s["degats_contact"])
	couleur = Color(s["couleur"])
	rayon = float(s.get("rayon", 10.0 if type == "Braise" else 8.5))
	collision_layer = Jeu.COUCHE_ENNEMIS
	collision_mask = Jeu.COUCHE_MURS
	var forme := CollisionShape2D.new()
	var cercle := CircleShape2D.new()
	cercle.radius = rayon
	forme.shape = cercle
	add_child(forme)
	_recharge = randf_range(0.8, 1.6)


func _physics_process(delta: float) -> void:
	_temps += delta
	_flash = max(0.0, _flash - delta)
	_mettre_a_jour_etats(delta)
	if pv <= 0.0:
		return
	if cible == null or not is_instance_valid(cible) or cible.pv <= 0:
		queue_redraw()
		return
	match type:
		"Braise":
			velocity = (cible.position - position).normalized() * vitesse
			move_and_slide()
		"Etincelle":
			_recharge -= delta
			if _recharge <= 0.0:
				_tirer()
				_recharge = 1.0 / float(Jeu.reglages["ennemis"]["Etincelle"]["cadence_tir"])
	queue_redraw()


func _tirer() -> void:
	var s: Dictionary = Jeu.reglages["ennemis"]["Etincelle"]
	var t := TIR.new()
	t.direction = (cible.position - position).normalized()
	t.vitesse = float(s["vitesse_tir"])
	t.portee = 400.0
	t.degats = float(s["degats_tir"])
	t.couleur = Color("#ff4a3a")
	t.rayon = 4.5
	t.du_joueur = false
	t.position = position + t.direction * 11.0
	get_parent().add_child(t)


func empoisonner() -> void:
	_doses_poison.append(float(Jeu.reglages["etats"]["poison_duree"]))


func enflammer() -> void:
	_brulure = float(Jeu.reglages["etats"]["brulure_duree"])


## Poison (cumulable) et brulure : degats sur la duree, appliques 4 fois par seconde.
func _mettre_a_jour_etats(delta: float) -> void:
	if _doses_poison.is_empty() and _brulure <= 0.0:
		return
	var e: Dictionary = Jeu.reglages["etats"]
	_tic += delta
	if _tic < 0.25:
		return
	var dt := _tic
	_tic = 0.0
	var degats_t := 0.0
	for i in range(_doses_poison.size() - 1, -1, -1):
		_doses_poison[i] -= dt
		degats_t += float(e["poison_degats_par_seconde"]) * dt
		if _doses_poison[i] <= 0.0:
			_doses_poison.remove_at(i)
	if _brulure > 0.0:
		_brulure -= dt
		degats_t += float(e["brulure_degats_par_seconde"]) * dt
	if degats_t > 0.0:
		_infliger(degats_t, false)


func recevoir_degats(quantite: float) -> void:
	_infliger(quantite, true)


func _infliger(quantite: float, flash: bool) -> void:
	if pv <= 0.0:
		return
	pv -= quantite
	if flash:
		_flash = 0.08
	if pv <= 0.0:
		remove_from_group("ennemis")
		vaincu.emit()
		queue_free()


func _draw() -> void:
	var c := Color.WHITE if _flash > 0.0 else couleur
	if _flash <= 0.0 and not _doses_poison.is_empty():
		c = c.lerp(Color("#7ac83a"), 0.6)
	elif _flash <= 0.0 and _brulure > 0.0:
		c = c.lerp(Color("#ff3a10"), 0.5)
	draw_circle(Vector2(0, 5), rayon * 0.8, Color(0, 0, 0, 0.35))
	if type == "Braise":
		var pulse := 1.0 + sin(_temps * 8.0) * 0.12
		draw_circle(Vector2.ZERO, rayon * pulse, c)
		draw_circle(Vector2(0, -1), rayon * 0.5 * pulse, Color("#ffe08a") if _flash <= 0.0 else c)
	else:
		var pts := PackedVector2Array()
		for i in 8:
			var r := rayon if i % 2 == 0 else rayon * 0.45
			var a := _temps * 2.0 + i * TAU / 8.0
			pts.append(Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, c)
