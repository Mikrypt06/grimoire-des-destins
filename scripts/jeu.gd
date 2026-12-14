extends Node
## Singleton global : charge les donnees et configure les controles.

const COUCHE_MURS := 1
const COUCHE_JOUEUR := 2
const COUCHE_ENNEMIS := 4
const COUCHE_TIRS_JOUEUR := 8
const COUCHE_TIRS_ENNEMIS := 16

const FICHIER_SAUVEGARDE := "user://grimoire.json"

var personnages: Dictionary = {}
var reglages: Dictionary = {}
var objets: Dictionary = {}
var objectifs: Dictionary = {}

signal objectif_accompli(id: String)
## Progression permanente (le Grimoire). Dans le navigateur, elle reste dans ce navigateur.
var sauvegarde: Dictionary = {"pieces_abri": 0, "objets_vus": [], "objectifs": [], "compteurs": {}}


func _ready() -> void:
	personnages = _lire_json("res://data/personnages.json")
	reglages = _lire_json("res://data/reglages.json")
	objets = _lire_json("res://data/objets.json")
	objets.erase("_note")
	objectifs = _lire_json("res://data/objectifs.json")
	objectifs.erase("_note")
	_charger_sauvegarde()
	_configurer_controles()


func _charger_sauvegarde() -> void:
	if not FileAccess.file_exists(FICHIER_SAUVEGARDE):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(FICHIER_SAUVEGARDE))
	if d is Dictionary:
		for k in d:
			sauvegarde[k] = d[k]


## Marque un objectif du Grimoire comme accompli (une seule fois) et l'annonce.
func accomplir(id: String) -> void:
	var faits: Array = sauvegarde["objectifs"]
	if id in faits or not objectifs.has(id):
		return
	faits.append(id)
	enregistrer()
	objectif_accompli.emit(id)


## Compteur permanent (roches cassees, parties, victoires...). Renvoie la nouvelle valeur.
func compter(nom: String, n := 1) -> int:
	var c: Dictionary = sauvegarde["compteurs"]
	c[nom] = int(c.get(nom, 0)) + n
	enregistrer()
	return c[nom]


func enregistrer() -> void:
	var f := FileAccess.open(FICHIER_SAUVEGARDE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(sauvegarde))


func _lire_json(chemin: String) -> Dictionary:
	var texte := FileAccess.get_file_as_string(chemin)
	var donnees = JSON.parse_string(texte)
	if donnees is Dictionary:
		return donnees
	push_error("Impossible de lire " + chemin)
	return {}


## Convertit une statistique (echelle 0-5) en valeur de jeu, selon data/reglages.json.
func convertir(stat: String, valeur: float) -> float:
	var c: Dictionary = reglages["conversion"][stat]
	return float(c["base"]) + valeur * float(c["facteur"])


func stats_personnage(nom: String) -> Dictionary:
	return personnages.get(nom, personnages["Aren"])


func _configurer_controles() -> void:
	# Touches physiques : ZQSD sur un clavier AZERTY = WASD sur un clavier QWERTY.
	_action("haut", [KEY_W], [], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_action("bas", [KEY_S], [], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_action("gauche", [KEY_A], [], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_action("droite", [KEY_D], [], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	# Tir : fleches, stick droit, ou A (bas), B (droite), X (gauche), Y (haut).
	_action("tir_haut", [], [KEY_UP], [JOY_BUTTON_Y], JOY_AXIS_RIGHT_Y, -1.0)
	_action("tir_bas", [], [KEY_DOWN], [JOY_BUTTON_A], JOY_AXIS_RIGHT_Y, 1.0)
	_action("tir_gauche", [], [KEY_LEFT], [JOY_BUTTON_X], JOY_AXIS_RIGHT_X, -1.0)
	_action("tir_droite", [], [KEY_RIGHT], [JOY_BUTTON_B], JOY_AXIS_RIGHT_X, 1.0)
	_action("grimoire", [KEY_TAB], [], [JOY_BUTTON_BACK], -1, 0.0)
	_action("bombe", [KEY_E], [], [JOY_BUTTON_LEFT_SHOULDER], -1, 0.0)
	_action("recommencer", [KEY_R], [KEY_ENTER], [JOY_BUTTON_START], -1, 0.0)


func _action(nom: String, touches_physiques: Array, touches: Array, boutons: Array, axe: int, sens: float) -> void:
	if InputMap.has_action(nom):
		InputMap.erase_action(nom)
	InputMap.add_action(nom, 0.3)
	for t in touches_physiques:
		var e := InputEventKey.new()
		e.physical_keycode = t
		InputMap.action_add_event(nom, e)
	for t in touches:
		var e := InputEventKey.new()
		e.keycode = t
		InputMap.action_add_event(nom, e)
	for b in boutons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(nom, e)
	if axe >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axe
		e.axis_value = sens
		InputMap.action_add_event(nom, e)
