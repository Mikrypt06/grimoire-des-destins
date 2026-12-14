extends "res://scripts/ennemi.gd"
## II - La Papesse, boss du chapitre 1. Une phase, 4 patterns (document de conception, section 10) :
## pages en eventail, spirale de pages, sceaux au sol, deplacement puis cercle de pages.
## Sous la moitie de ses PV, elle accelere.

const SCEAU := preload("res://scripts/sceau.gd")
const PATTERNS := ["eventail", "spirale", "sceaux", "deplacement"]

var nom := "II - La Papesse"
var pv_max := 150.0
var _etat := "pause"
var _minuteur := 1.5
var _dernier := ""
var _compteur := 0
var _angle := 0.0
var _destination := Vector2.ZERO
var _alpha := 1.0
var _cadence := 0.0


func _ready() -> void:
	type = "Papesse"
	super._ready()
	add_to_group("boss")
	pv_max = pv
	_destination = position


func enragee() -> bool:
	return pv < pv_max * 0.5


func _rythme() -> float:
	return 0.7 if enragee() else 1.0


func _physics_process(delta: float) -> void:
	_temps += delta
	_flash = max(0.0, _flash - delta)
	_mettre_a_jour_etats(delta)
	if pv <= 0.0 or cible == null or not is_instance_valid(cible) or cible.pv <= 0:
		queue_redraw()
		return
	_minuteur -= delta
	match _etat:
		"pause":
			# Elle derive lentement en flottant.
			velocity = (_destination - position).limit_length(1.0) * vitesse
			move_and_slide()
			if position.distance_to(_destination) < 4.0:
				_destination = _point_aleatoire(60.0)
			if _minuteur <= 0.0:
				_choisir_pattern()
		"eventail":
			if _minuteur <= 0.0:
				_eventail(5, deg_to_rad(55.0))
				_compteur -= 1
				_minuteur = 0.45 * _rythme()
				if _compteur <= 0:
					_pause()
		"spirale":
			_cadence -= delta
			if _cadence <= 0.0:
				_cadence = 0.12 * _rythme()
				for i in 2:
					_page(_angle + i * PI, 95.0)
				_angle += 0.35
			if _minuteur <= 0.0:
				_pause()
		"sceaux":
			if _minuteur <= 0.0:
				var s := SCEAU.new()
				s.position = cible.position
				s.cible = cible
				s.delai = 0.9 * _rythme()
				get_parent().add_child(s)
				_compteur -= 1
				_minuteur = 0.45 * _rythme()
				if _compteur <= 0:
					_pause()
		"disparition":
			_alpha = maxf(0.0, _minuteur / 0.4)
			if _minuteur <= 0.0:
				position = _point_aleatoire(110.0)
				_etat = "apparition"
				_minuteur = 0.4
		"apparition":
			_alpha = 1.0 - maxf(0.0, _minuteur / 0.4)
			if _minuteur <= 0.0:
				_alpha = 1.0
				for i in 12:
					_page(i * TAU / 12.0 + _temps, 85.0)
				_pause()
	queue_redraw()


func _choisir_pattern() -> void:
	var choix: Array = PATTERNS.duplicate()
	choix.erase(_dernier)
	var p: String = choix[randi() % choix.size()]
	_dernier = p
	match p:
		"eventail":
			_etat = "eventail"
			_compteur = 3
			_minuteur = 0.0
		"spirale":
			_etat = "spirale"
			_minuteur = 2.2
			_angle = randf() * TAU
		"sceaux":
			_etat = "sceaux"
			_compteur = 3 if not enragee() else 4
			_minuteur = 0.0
		"deplacement":
			_etat = "disparition"
			_minuteur = 0.4


func _pause() -> void:
	_etat = "pause"
	_minuteur = randf_range(0.9, 1.4) * _rythme()


func _point_aleatoire(loin_du_joueur: float) -> Vector2:
	var main = get_parent()
	for i in 30:
		var p: Vector2 = main.ORIGINE + Vector2(randf_range(60, main.COLONNES * main.T - 60), randf_range(50, main.LIGNES * main.T - 50))
		if p.distance_to(cible.position) >= loin_du_joueur:
			return p
	return main.centre_salle() as Vector2


func _eventail(nombre: int, ouverture: float) -> void:
	var base := (cible.position - position).angle()
	for i in nombre:
		var a := base - ouverture / 2.0 + ouverture * i / float(nombre - 1)
		_page(a, 110.0)


func _page(angle: float, v: float) -> void:
	var t := TIR.new()
	t.direction = Vector2.from_angle(angle)
	t.vitesse = v * (1.15 if enragee() else 1.0)
	t.portee = 380.0
	t.degats = 1
	t.du_joueur = false
	t.page = true
	t.rayon = 4.0
	t.position = position + t.direction * (rayon + 4.0)
	get_parent().add_child(t)


func recevoir_degats(quantite: float) -> void:
	if _etat in ["disparition", "apparition"] and _alpha < 0.5:
		return  # intouchable pendant qu'elle disparait
	super.recevoir_degats(quantite)


func _draw() -> void:
	var c := Color.WHITE if _flash > 0.0 else couleur
	c.a = _alpha
	var flotte := sin(_temps * 2.0) * 2.0
	draw_circle(Vector2(0, rayon * 0.8), rayon * 0.8, Color(0, 0, 0, 0.35 * _alpha))
	draw_set_transform(Vector2(0, flotte), 0.0, Vector2.ONE)
	# Robe
	draw_colored_polygon(PackedVector2Array([Vector2(-rayon, rayon), Vector2(rayon, rayon), Vector2(rayon * 0.5, -rayon * 0.3), Vector2(-rayon * 0.5, -rayon * 0.3)]), c)
	# Tete et tiare
	draw_circle(Vector2(0, -rayon * 0.55), rayon * 0.45, Color(0.95, 0.88, 0.8, _alpha))
	draw_rect(Rect2(-rayon * 0.4, -rayon * 1.25, rayon * 0.8, rayon * 0.45), Color(0.95, 0.8, 0.3, _alpha))
	draw_rect(Rect2(-rayon * 0.25, -rayon * 1.55, rayon * 0.5, rayon * 0.35), Color(0.95, 0.8, 0.3, _alpha))
	# Livre ouvert
	draw_rect(Rect2(-rayon * 0.6, rayon * 0.05, rayon * 1.2, rayon * 0.45), Color(0.95, 0.92, 0.82, _alpha))
	draw_line(Vector2(0, rayon * 0.05), Vector2(0, rayon * 0.5), Color(0.5, 0.1, 0.2, _alpha), 1.0)
	if enragee():
		draw_arc(Vector2(0, -rayon * 0.55), rayon * 0.6, 0, TAU, 16, Color(1, 0.3, 0.4, 0.6 * _alpha), 1.0)
	draw_set_transform(Vector2.ZERO)
