extends Node2D
## Interface : coeurs, etage, minimap, messages de mort et de fin.

var jeu: Node2D
var grimoire_ouvert := false


func _ready() -> void:
	# L'interface continue de tourner quand le jeu est en pause (Grimoire ouvert).
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("grimoire") and jeu and jeu.joueur.pv > 0 and not jeu.victoire:
		grimoire_ouvert = not grimoire_ouvert
		get_tree().paused = grimoire_ouvert
	queue_redraw()


func _coeur(pos: Vector2, remplissage: int) -> void:
	# remplissage : 0 vide, 1 moitie, 2 plein
	var pts := PackedVector2Array([
		Vector2(0, 2), Vector2(2, 0), Vector2(4, 0), Vector2(5, 1), Vector2(6, 0), Vector2(8, 0),
		Vector2(10, 2), Vector2(10, 5), Vector2(5, 10), Vector2(0, 5)])
	var contour := PackedVector2Array()
	for p in pts:
		contour.append(pos + p)
	draw_colored_polygon(contour, Color("#2a0a0e"))
	if remplissage == 2:
		draw_colored_polygon(contour, Color("#e0283a"))
	elif remplissage == 1:
		var moitie := PackedVector2Array([pos + Vector2(0, 2), pos + Vector2(2, 0), pos + Vector2(4, 0),
			pos + Vector2(5, 1), pos + Vector2(5, 10), pos + Vector2(0, 5)])
		draw_colored_polygon(moitie, Color("#e0283a"))
	contour.append(contour[0])
	draw_polyline(contour, Color("#120406"), 1.0)


func _draw() -> void:
	if jeu == null or jeu.joueur == null:
		return
	var j = jeu.joueur
	var police := ThemeDB.fallback_font
	for i in j.pv_max / 2:
		var reste: int = j.pv - i * 2
		_coeur(Vector2(8 + i * 12, 6), clampi(reste, 0, 2))
	var nb := get_tree().get_nodes_in_group("ennemis").size()
	var texte := "%s   %s" % [j.nom, jeu.nom_etage()]
	draw_string(police, Vector2(100, 15), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f3e6c8"))
	if jeu.trappe_active and j.pv > 0:
		draw_string(police, Vector2(250, 15), "La trappe est ouverte", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#ffb347"))
	_minimap()
	_ressources(j, police)
	_stats(j, police)
	_barre_boss(police)
	if jeu.message_temps > 0.0 and j.pv > 0:
		var a := clampf(jeu.message_temps / 0.5, 0.0, 1.0)
		draw_rect(Rect2(106, 226, 300, 34), Color(0, 0, 0, 0.7 * a))
		draw_string(police, Vector2(106, 240), jeu.message_titre, HORIZONTAL_ALIGNMENT_CENTER, 300, 10, Color(1, 0.8, 0.4, a))
		draw_string(police, Vector2(106, 254), jeu.message_texte, HORIZONTAL_ALIGNMENT_CENTER, 300, 8, Color(0.95, 0.9, 0.8, a))
	if grimoire_ouvert:
		_dessiner_grimoire(police)
		return
	if j.pv <= 0:
		draw_rect(Rect2(0, 0, 512, 288), Color(0, 0, 0, 0.6))
		draw_string(police, Vector2(0, 128), "Le destin s'est refermé", HORIZONTAL_ALIGNMENT_CENTER, 512, 16, Color("#e0533a"))
		draw_string(police, Vector2(0, 153), "%s  -  %d ennemis vaincus" % [jeu.nom_etage(), jeu.ennemis_vaincus], HORIZONTAL_ALIGNMENT_CENTER, 512, 8, Color("#f3e6c8"))
		draw_string(police, Vector2(0, 173), "R, Entrée ou Start pour recommencer", HORIZONTAL_ALIGNMENT_CENTER, 512, 8, Color("#f3e6c8"))
	if jeu.victoire:
		draw_rect(Rect2(0, 0, 512, 288), Color(0, 0, 0, 0.6))
		draw_string(police, Vector2(0, 128), "Chapitre 1 terminé", HORIZONTAL_ALIGNMENT_CENTER, 512, 16, Color("#ffb347"))
		draw_string(police, Vector2(0, 153), "Fin du prototype  -  %d ennemis vaincus" % jeu.ennemis_vaincus, HORIZONTAL_ALIGNMENT_CENTER, 512, 8, Color("#f3e6c8"))
		draw_string(police, Vector2(0, 173), "R, Entrée ou Start pour recommencer", HORIZONTAL_ALIGNMENT_CENTER, 512, 8, Color("#f3e6c8"))


## Minimap : salles visitees, et salles voisines d'une salle visitee (en gris).
func _minimap() -> void:
	var e = jeu.etage
	if e == null:
		return
	const CW := 12
	const CH := 7
	var origine := Vector2(512 - e.LARGEUR * CW - 6, 3)
	var connues := {}
	for c in e.salles:
		if e.salles[c]["visitee"]:
			connues[c] = true
			for n in e.voisins(c):
				connues[n] = true
	if connues.is_empty():
		return
	var mini := Vector2i(99, 99)
	var maxi := Vector2i(-1, -1)
	for c in connues:
		mini = Vector2i(mini.x if mini.x < c.x else c.x, mini.y if mini.y < c.y else c.y)
		maxi = Vector2i(maxi.x if maxi.x > c.x else c.x, maxi.y if maxi.y > c.y else c.y)
	# Fond derriere la carte
	var fond := Rect2(origine + Vector2(mini.x * CW, mini.y * CH) - Vector2(2, 2),
		Vector2((maxi.x - mini.x + 1) * CW, (maxi.y - mini.y + 1) * CH) + Vector2(3, 3))
	draw_rect(fond, Color(0, 0, 0, 0.45))
	for c in connues:
		var s: Dictionary = e.salles[c]
		var r := Rect2(origine + Vector2(c.x * CW, c.y * CH), Vector2(CW - 1, CH - 1))
		var couleur := Color("#4a3a3a")
		if s["visitee"]:
			couleur = Color("#b8a898")
		if c == jeu.salle_actuelle:
			couleur = Color("#ffffff")
		draw_rect(r, couleur)
		var marque := {"boss": Color("#d02020"), "objet": Color("#e0b030"), "boutique": Color("#40c060")}
		if marque.has(s["type"]):
			draw_rect(Rect2(r.get_center() - Vector2(2, 1.5), Vector2(4, 3)), marque[s["type"]])


## Pieces, bombes et cles sous les coeurs ; pieces a l'abri dans la boutique.
func _ressources(j, police: Font) -> void:
	var y := 24.0
	draw_rect(Rect2(4, y - 2, 30, 32), Color(0, 0, 0, 0.45))
	draw_circle(Vector2(9, y + 2), 2.5, Color("#f2c230"))
	draw_string(police, Vector2(14, y + 5), "%02d" % j.pieces, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f3e6c8"))
	draw_circle(Vector2(9, y + 12), 2.5, Color("#8a8a9a"))
	draw_string(police, Vector2(14, y + 15), "%02d" % j.bombes, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f3e6c8"))
	draw_rect(Rect2(7, y + 21, 5, 2), Color("#e0b030"))
	draw_string(police, Vector2(14, y + 25), "%02d" % j.cles, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f3e6c8"))
	if jeu.salle().get("coffre", false):
		draw_string(police, Vector2(0, 283), "Coffre : %d pièces à l'abri  -  pousse contre lui pour déposer une pièce" % int(Jeu.sauvegarde["pieces_abri"]),
			HORIZONTAL_ALIGNMENT_CENTER, 512, 8, Color("#e0b030"))


## Statistiques du personnage, sur l'echelle du document de conception (reference 3,00).
## Une icone par statistique ; quand un objet la modifie, l'ecart s'affiche un moment a cote.
const STATS := ["vitesse", "cadence", "degats", "portee", "vitesse_tirs", "chance"]
const DUREE_ECART := 3.0
var _stats_precedentes := {}
var _ecarts := {}  # stat -> [ecart, temps restant]


func _suivre_ecarts(j, delta: float) -> void:
	for k in STATS:
		var v: float = j.stats_affichees.get(k, 0.0)
		if _stats_precedentes.has(k) and abs(v - _stats_precedentes[k]) > 0.001:
			_ecarts[k] = [v - _stats_precedentes[k], DUREE_ECART]
		_stats_precedentes[k] = v
	for k in _ecarts.keys():
		_ecarts[k][1] -= delta
		if _ecarts[k][1] <= 0.0:
			_ecarts.erase(k)


func _icone(k: String, p: Vector2) -> void:
	var c := Color("#d8c8b8")
	match k:
		"vitesse":  # botte
			draw_rect(Rect2(p + Vector2(-1, -3), Vector2(3, 5)), c)
			draw_rect(Rect2(p + Vector2(-1, 1), Vector2(5, 2)), c)
		"cadence":  # deux larmes
			draw_circle(p + Vector2(-2, 1), 1.6, c)
			draw_circle(p + Vector2(2, -1), 1.6, c)
			draw_line(p + Vector2(-2, -1), p + Vector2(-2, -3), c, 1.0)
			draw_line(p + Vector2(2, -3), p + Vector2(2, -4), c, 1.0)
		"degats":  # epee
			draw_line(p + Vector2(-3, 3), p + Vector2(3, -3), c, 1.0)
			draw_line(p + Vector2(-3, 0), p + Vector2(0, 3), c, 1.0)
		"portee":  # cible
			draw_arc(p, 3.2, 0, TAU, 12, c, 1.0)
			draw_circle(p, 1.0, c)
		"vitesse_tirs":  # fleche
			draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), c, 1.0)
			draw_line(p + Vector2(3, 0), p + Vector2(1, -2), c, 1.0)
			draw_line(p + Vector2(3, 0), p + Vector2(1, 2), c, 1.0)
		"chance":  # trefle
			draw_circle(p + Vector2(0, -2), 1.5, c)
			draw_circle(p + Vector2(-2, 0), 1.5, c)
			draw_circle(p + Vector2(2, 0), 1.5, c)
			draw_line(p + Vector2(0, 0), p + Vector2(0, 3), c, 1.0)


func _stats(j, police: Font) -> void:
	_suivre_ecarts(j, get_process_delta_time())
	var y := 58.0
	draw_rect(Rect2(4, y - 2, 34, STATS.size() * 9 + 4), Color(0, 0, 0, 0.45))
	for k in STATS:
		var v: float = j.stats_affichees.get(k, 0.0)
		_icone(k, Vector2(10, y + 4))
		draw_string(police, Vector2(16, y + 7), ("%.2f" % v).replace(".", ","), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)
		if _ecarts.has(k):
			var ecart: float = _ecarts[k][0]
			var alpha := clampf(_ecarts[k][1] / 0.8, 0.0, 1.0)
			var couleur := Color("#8ae07a") if ecart > 0.0 else Color("#e07a6a")
			couleur.a = alpha
			var texte := ("%+.2f" % ecart).replace(".", ",")
			draw_string(police, Vector2(40, y + 7), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, couleur)
		y += 9.0


## Barre de vie du boss, en bas de l'ecran.
func _barre_boss(police: Font) -> void:
	var boss := get_tree().get_nodes_in_group("boss")
	if boss.is_empty():
		return
	var b = boss[0]
	if b.pv <= 0.0:
		return
	var r := Rect2(156, 268, 200, 8)
	draw_rect(r.grow(1), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(b.pv / b.pv_max, 0.0, 1.0), r.size.y)), Color("#b02040"))
	draw_string(police, Vector2(156, 264), b.nom, HORIZONTAL_ALIGNMENT_CENTER, 200, 8, Color("#f3e6c8"))


## Le Grimoire : a gauche les objectifs (une carte d'arcane chacun, grisee tant qu'elle n'est pas
## accomplie), a droite les objets decouverts (nom et image seulement, jamais l'effet).
func _dessiner_grimoire(police: Font) -> void:
	draw_rect(Rect2(0, 0, 512, 288), Color(0, 0, 0, 0.75))
	var livre := Rect2(24, 14, 464, 260)
	draw_rect(livre.grow(4), Color("#2a1030"))
	draw_rect(livre, Color("#e8dcc0"))
	draw_line(Vector2(256, 18), Vector2(256, 270), Color("#a89070"), 2.0)
	var encre := Color("#3a2418")
	var pale := Color(0.45, 0.38, 0.3, 0.55)
	draw_string(police, Vector2(24, 32), "Objectifs", HORIZONTAL_ALIGNMENT_CENTER, 232, 12, encre)
	draw_string(police, Vector2(256, 32), "Objets découverts", HORIZONTAL_ALIGNMENT_CENTER, 232, 12, encre)
	# Objectifs
	var faits: Array = Jeu.sauvegarde["objectifs"]
	var y := 44.0
	for id in Jeu.objectifs:
		var o: Dictionary = Jeu.objectifs[id]
		var fait: bool = id in faits
		var carte := Rect2(36, y, 15, 22)
		draw_rect(carte, Color("#d8a830") if fait else Color(0.6, 0.55, 0.5, 0.4))
		draw_rect(carte.grow(-2), Color("#3a1a4a") if fait else Color(0.75, 0.7, 0.62, 0.5))
		draw_string(police, Vector2(36, y + 14), o["arcane"] if fait else "?", HORIZONTAL_ALIGNMENT_CENTER, 15, 7, Color("#f3d880") if fait else pale)
		draw_string(police, Vector2(58, y + 9), o["nom"], HORIZONTAL_ALIGNMENT_LEFT, 190, 9, encre if fait else pale)
		draw_string(police, Vector2(58, y + 19), o["texte"], HORIZONTAL_ALIGNMENT_LEFT, 190, 7, Color(encre, 0.8) if fait else pale)
		y += 27.0
	# Objets : nom et image, jamais l'effet (decouverte totale, comme dans Isaac).
	var vus: Array = Jeu.sauvegarde["objets_vus"]
	var i := 0
	for id in Jeu.objets:
		var col := i % 2
		var lig := i / 2
		var p := Vector2(276 + col * 108, 50 + lig * 40)
		if id in vus:
			var c := Color.from_hsv(float(abs(id.hash()) % 360) / 360.0, 0.6, 1.0)
			draw_circle(p + Vector2(8, 8), 7.0, c.darkened(0.4))
			draw_circle(p + Vector2(8, 8), 5.0, c)
			draw_string(police, p + Vector2(20, 11), Jeu.objets[id]["nom"], HORIZONTAL_ALIGNMENT_LEFT, 86, 7, encre)
		else:
			draw_circle(p + Vector2(8, 8), 7.0, Color(0.6, 0.55, 0.5, 0.35))
			draw_string(police, p + Vector2(5, 11), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, pale)
			draw_string(police, p + Vector2(20, 11), "???", HORIZONTAL_ALIGNMENT_LEFT, 86, 7, pale)
		i += 1
	var c2: Dictionary = Jeu.sauvegarde["compteurs"]
	var bas := "Cartes : %d / %d   ·   Objets : %d / %d   ·   Pièces à l'abri : %d   ·   Parties : %d   ·   Victoires : %d" % [
		faits.size(), Jeu.objectifs.size(), vus.size(), Jeu.objets.size(), int(Jeu.sauvegarde["pieces_abri"]),
		int(c2.get("parties", 0)), int(c2.get("victoires", 0))]
	draw_string(police, Vector2(24, 264), bas, HORIZONTAL_ALIGNMENT_CENTER, 464, 7, encre)
	draw_string(police, Vector2(24, 284), "Tab ou Select pour refermer le Grimoire", HORIZONTAL_ALIGNMENT_CENTER, 464, 7, Color("#e8dcc0"))
