extends Area2D
## Projectile du joueur ou d'un ennemi.
## Le tir vole a une certaine hauteur, puis retombe au sol en fin de portee et eclate.

var direction := Vector2.RIGHT
var vitesse := 200.0
var portee := 150.0
var degats := 1.0
var couleur := Color.WHITE
var rayon := 4.5
var du_joueur := true
var elan := Vector2.ZERO  # vitesse heritee du tireur (inertie des tirs)
var hauteur_depart := 10.0
var part_chute := 0.3  # derniere part de la portee pendant laquelle le tir retombe
var perforant := false  # traverse les ennemis
var poison := false
var brulure := false
var comete := false  # laisse une trainee d'etoiles qui blesse
var page := false  # dessine une page de grimoire (tirs de La Papesse)
var duree_vie := 0.0  # > 0 : tir immobile qui disparait apres ce delai (etoiles de la Comete)

var _touches := []  # ennemis deja touches (tir perforant)
var _vie := 0.0
var _prochaine_etoile := 0.0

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
	_hauteur = 0.0 if duree_vie > 0.0 else hauteur_depart
	if perforant:
		# Un tir perforant traverse les ennemis : il les detecte comme des zones, pas comme des obstacles.
		collision_mask = Jeu.COUCHE_MURS | Jeu.COUCHE_ENNEMIS


func _physics_process(delta: float) -> void:
	if _eclat >= 0.0:
		_eclat += delta
		if _eclat > 0.18:
			queue_free()
		queue_redraw()
		return
	if duree_vie > 0.0:
		_vie += delta
		if _vie >= duree_vie:
			queue_free()
		queue_redraw()
		return
	if comete:
		_prochaine_etoile -= delta
		if _prochaine_etoile <= 0.0:
			_prochaine_etoile = 0.06
			_semer_etoile()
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


func _semer_etoile() -> void:
	var e = get_script().new()
	e.du_joueur = true
	e.duree_vie = 0.45
	e.degats = degats * 0.25
	e.rayon = 3.0
	e.couleur = Color("#fff2a8")
	e.position = position
	get_parent().add_child(e)


func _contact(corps: Node) -> void:
	if _eclat >= 0.0 or corps in _touches:
		return
	if corps.has_method("recevoir_degats"):
		_touches.append(corps)
		corps.recevoir_degats(degats)
		if poison and corps.has_method("empoisonner"):
			corps.empoisonner()
		if brulure and corps.has_method("enflammer"):
			corps.enflammer()
		if perforant or duree_vie > 0.0:
			return
	if duree_vie > 0.0:
		return
	_eclater()


func _draw() -> void:
	if _eclat >= 0.0:
		# Petite eclaboussure au point d'impact.
		var k := _eclat / 0.18
		for i in 6:
			var a := i * TAU / 6.0
			draw_circle(Vector2(cos(a), sin(a) * 0.6) * (2.0 + k * 5.0), rayon * 0.5 * (1.0 - k), couleur)
		return
	if duree_vie > 0.0:
		var a := 1.0 - _vie / duree_vie
		draw_circle(Vector2.ZERO, rayon * a + 0.5, Color(couleur, a))
		return
	# Ombre au sol, puis le tir au-dessus a sa hauteur.
	draw_circle(Vector2(0, 2), rayon * 0.8, Color(0, 0, 0, 0.35))
	var p := Vector2(0, -_hauteur)
	if page:
		draw_set_transform(p, _velocite.angle() + _parcouru * 0.04, Vector2.ONE)
		draw_rect(Rect2(-4, -3, 8, 6), Color("#f3ead2"))
		draw_rect(Rect2(-4, -3, 8, 6), Color("#7a2030"), false, 1.0)
		draw_line(Vector2(-2, -1), Vector2(2, -1), Color("#7a2030"), 1.0)
		draw_line(Vector2(-2, 1), Vector2(2, 1), Color("#7a2030"), 1.0)
		draw_set_transform(Vector2.ZERO)
		return
	draw_circle(p, rayon, couleur)
	draw_circle(p + Vector2(-1, -1), rayon * 0.4, Color(1, 1, 1, 0.8))
