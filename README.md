# Grimoire des destins

Roguelite en vue de dessus (inspiré de The Binding of Isaac), fait avec **Godot 4.8** et jouable dans le navigateur.

## État actuel : étapes 0 à 3 du plan de prototype

- Aren se déplace et tire dans 4 directions. PV en demi-cœurs, invincibilité courte après un coup.
- Un étage généré au hasard : 8 à 10 salles sur une grille, salle de départ toujours vide, salle du boss au bout du chemin le plus long.
- Une salle vidée le reste : ses portes restent ouvertes et les ennemis ne reviennent pas.
- Minimap : salles visitées, salles voisines en gris, salle du boss marquée en rouge.
- Salle du boss (en attendant La Papesse : une salle de gardiens), puis une trappe vers l'étage II. Après l'étage II : fin du prototype.
- Ennemis : Braise (poursuite) et Étincelle (tir droit).

## Contrôles

| Action | Clavier | Manette |
| --- | --- | --- |
| Se déplacer | Z Q S D (AZERTY) ou W A S D (QWERTY) | Stick gauche ou croix |
| Tirer | Flèches | Stick droit, ou A (bas), B (droite), X (gauche), Y (haut) |
| Recommencer après la mort | R ou Entrée | Start |

## Régler le jeu sans toucher au code

- `data/personnages.json` : les statistiques des 24 personnages (document de conception, section 2.5).
- `data/reglages.json` : la conversion des statistiques en valeurs de jeu (valeur = base + stat × facteur), le personnage de départ, le nombre de salles par étage, l'invincibilité et les ennemis.

## Lancer

- Dans l'éditeur Godot 4.8 : ouvrir `project.godot`, puis F5.
- Tests automatiques : `godot --headless --path . -s tests/test_jeu.gd`
- Export web : `godot --headless --path . --export-release "Web" build/web/index.html` (modèles d'export 4.8 requis). L'export est mono-thread, il fonctionne donc dans Safari.
