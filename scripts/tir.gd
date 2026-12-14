extends Area2D
## Projectile du joueur ou d'un ennemi.

var direction := Vector2.RIGHT
var vitesse := 200.0
var portee := 150.0
var degats := 1.0
var couleur := Color.WHITE
var rayon := 3.0
var du_joueur := true
var _parcouru := 0.0


func _ready() -> void:
	var forme := CollisionShape2D.new()
	var cercle := CircleShape2D.new()
	cercle.radius = rayon
	forme.shape = cercle
	add_child(forme)
	collision_layer = Jeu.COUCHE_TIRS_JOUEUR if du_joueur else Jeu.COUCHE_TIRS_ENNEMIS
	collision_mask = Jeu.COUCHE_MURS | (Jeu.COUCHE_ENNEMIS if du_joueur else Jeu.COUCHE_JOUEUR)
	body_entered.connect(_contact)


func _physics_process(delta: float) -> void:
	var pas := vitesse * delta
	position += direction * pas
	_parcouru += pas
	if _parcouru >= portee:
		queue_free()


func _contact(corps: Node) -> void:
	if corps.has_method("recevoir_degats"):
		corps.recevoir_degats(degats)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, rayon, couleur)
	draw_circle(Vector2(-1, -1), rayon * 0.4, Color(1, 1, 1, 0.8))
