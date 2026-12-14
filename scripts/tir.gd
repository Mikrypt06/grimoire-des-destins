extends Area2D
## Projectile du joueur ou d'un ennemi.
## Le tir vole a une certaine hauteur, puis retombe au sol en fin de portee et eclate.

var direction := Vector2.RIGHT
var vitesse := 200.0
var portee := 150.0
var degats := 1.0
var couleur := Color.WHITE
var rayon := 3.0
var du_joueur := true
var elan := Vector2.ZERO  # vitesse heritee du tireur (inertie des tirs)
var hauteur_depart := 7.0
var part_chute := 0.3  # derniere part de la portee pendant laquelle le tir retombe

var _velocite := Vector2.ZERO
var _parcouru := 0.0
var _distance_totale := 1.0
var _hauteur := 0.0
var _eclat := -1.0  # > 0 pendant l'animation d'eclatement


func _ready() -> void:
	var forme := CollisionShape2D.new()
	var cercle := CircleShape2D.new()
	cercle.radius = rayon
	forme.shape = cercle
	add_child(forme)
	collision_layer = Jeu.COUCHE_TIRS_JOUEUR if du_joueur else Jeu.COUCHE_TIRS_ENNEMIS
	collision_mask = Jeu.COUCHE_MURS | (Jeu.COUCHE_ENNEMIS if du_joueur else Jeu.COUCHE_JOUEUR)
	body_entered.connect(_contact)
	_velocite = direction.normalized() * vitesse + elan
	# La portee se compte dans le temps de vol : un tir lance en courant va un peu plus loin.
	_distance_totale = portee * (_velocite.length() / max(vitesse, 1.0))
	_hauteur = hauteur_depart


func _physics_process(delta: float) -> void:
	if _eclat >= 0.0:
		_eclat += delta
		if _eclat > 0.18:
			queue_free()
		queue_redraw()
		return
	var pas := _velocite * delta
	position += pas
	_parcouru += pas.length()
	var debut_chute := _distance_totale * (1.0 - part_chute)
	if _parcouru > debut_chute:
		var t := (_parcouru - debut_chute) / (_distance_totale - debut_chute)
		_hauteur = hauteur_depart * (1.0 - t * t)  # chute qui accelere
	if _parcouru >= _distance_totale:
		_eclater()
	queue_redraw()


func _eclater() -> void:
	_eclat = 0.0
	_hauteur = 0.0
	set_deferred("monitoring", false)


func _contact(corps: Node) -> void:
	if _eclat >= 0.0:
		return
	if corps.has_method("recevoir_degats"):
		corps.recevoir_degats(degats)
	_eclater()


func _draw() -> void:
	if _eclat >= 0.0:
		# Petite eclaboussure au point d'impact.
		var k := _eclat / 0.18
		for i in 6:
			var a := i * TAU / 6.0
			draw_circle(Vector2(cos(a), sin(a) * 0.6) * (2.0 + k * 5.0), rayon * 0.5 * (1.0 - k), couleur)
		return
	# Ombre au sol, puis le tir au-dessus a sa hauteur.
	draw_circle(Vector2(0, 2), rayon * 0.8, Color(0, 0, 0, 0.35))
	var p := Vector2(0, -_hauteur)
	draw_circle(p, rayon, couleur)
	draw_circle(p + Vector2(-1, -1), rayon * 0.4, Color(1, 1, 1, 0.8))
