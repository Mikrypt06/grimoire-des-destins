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


func _ready() -> void:
	add_to_group("ennemis")
	var s: Dictionary = Jeu.reglages["ennemis"][type]
	pv = float(s["pv"])
	vitesse = float(s["vitesse"])
	degats_contact = int(s["degats_contact"])
	couleur = Color(s["couleur"])
	rayon = 6.0 if type == "Braise" else 5.0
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
	t.rayon = 3.0
	t.du_joueur = false
	t.position = position + t.direction * 7.0
	get_parent().add_child(t)


func recevoir_degats(quantite: float) -> void:
	pv -= quantite
	_flash = 0.08
	if pv <= 0.0:
		vaincu.emit()
		queue_free()


func _draw() -> void:
	var c := Color.WHITE if _flash > 0.0 else couleur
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
