extends RefCounted
## Generation d'un etage sur une grille, a la maniere d'Isaac.
## Une salle de depart au centre, des salles qui s'enchainent, le boss au bout
## du cul-de-sac le plus eloigne du depart.

const LARGEUR := 9
const HAUTEUR := 8
const DIRECTIONS := {
	"haut": Vector2i(0, -1), "bas": Vector2i(0, 1),
	"gauche": Vector2i(-1, 0), "droite": Vector2i(1, 0),
}

var salles := {}  # Vector2i -> Dictionary {type, nettoyee, visitee, graine, distance}
var depart := Vector2i(4, 3)
var boss := Vector2i.ZERO


static func generer(nb_min: int, nb_max: int, rng: RandomNumberGenerator) -> RefCounted:
	var script: GDScript = load("res://scripts/etage.gd")
	for essai in 500:
		var e = script.new()
		if e._essayer(rng.randi_range(nb_min, nb_max), rng):
			return e
	push_error("Generation d'etage impossible")
	return null


func _dans_grille(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < LARGEUR and c.y < HAUTEUR


func voisins(c: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for d in DIRECTIONS.values():
		if salles.has(c + d):
			res.append(c + d)
	return res


func _essayer(nombre: int, rng: RandomNumberGenerator) -> bool:
	salles.clear()
	salles[depart] = {}
	var file: Array[Vector2i] = [depart]
	var tours := 0
	while not file.is_empty() and salles.size() < nombre and tours < 400:
		tours += 1
		var c: Vector2i = file.pop_front()
		var dirs: Array = DIRECTIONS.values()
		dirs.shuffle()
		for d in dirs:
			var n: Vector2i = c + d
			if salles.size() >= nombre or not _dans_grille(n) or salles.has(n):
				continue
			if rng.randf() < 0.5:
				continue
			# Une nouvelle salle ne touche qu'une seule salle existante : cela cree des couloirs et des culs-de-sac.
			if voisins(n).size() > 1:
				continue
			salles[n] = {}
			file.append(n)
		if file.is_empty() and salles.size() < nombre:
			file.append(salles.keys()[rng.randi() % salles.size()])
	if salles.size() < nombre:
		return false

	# Distances depuis le depart (parcours en largeur).
	var dist := {depart: 0}
	var a_voir: Array[Vector2i] = [depart]
	while not a_voir.is_empty():
		var c: Vector2i = a_voir.pop_front()
		for n in voisins(c):
			if not dist.has(n):
				dist[n] = dist[c] + 1
				a_voir.append(n)

	var culs_de_sac: Array = []
	for c in salles:
		if c != depart and voisins(c).size() == 1:
			culs_de_sac.append(c)
	if culs_de_sac.size() < 2:
		return false
	culs_de_sac.sort_custom(func(a, b): return dist[a] > dist[b])
	boss = culs_de_sac[0]
	if dist[boss] < 3:
		return false

	for c in salles:
		salles[c] = {
			"type": "depart" if c == depart else ("boss" if c == boss else "combat"),
			"nettoyee": c == depart,
			"visitee": c == depart,
			"graine": rng.randi(),
			"distance": dist[c],
		}
	return true
