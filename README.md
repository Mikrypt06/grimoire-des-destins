# Grimoire des destins

Roguelite en vue de dessus (inspiré de The Binding of Isaac), fait avec **Godot 4.8** et jouable dans le navigateur.

## État actuel : étapes 0 et 1 du plan de prototype

- Aren se déplace et tire dans 4 directions.
- PV en demi-cœurs, avec une invincibilité courte après chaque coup.
- Des salles du chapitre 1 (Feu, Bélier) avec des roches placées au hasard.
- Deux ennemis : la Braise (poursuite) et l'Étincelle (tir droit, à partir de la salle 2).
- Les portes restent fermées tant qu'il reste des ennemis. Une porte ouverte mène à une nouvelle salle, plus difficile.
- Écran de mort, puis on recommence.

## Contrôles

| Action | Clavier | Manette |
| --- | --- | --- |
| Se déplacer | Z Q S D (AZERTY) ou W A S D (QWERTY) | Stick gauche ou croix |
| Tirer | Flèches | Stick droit, ou A (bas), B (droite), X (gauche), Y (haut) |
| Recommencer après la mort | R ou Entrée | Start |

## Régler le jeu sans toucher au code

- `data/personnages.json` : les statistiques des 24 personnages (document de conception, section 2.5).
- `data/reglages.json` : la conversion des statistiques en valeurs de jeu (valeur = base + stat × facteur), le personnage de départ, l'invincibilité et les ennemis.

## Lancer

- Dans l'éditeur Godot 4.8 : ouvrir `project.godot`, puis F5.
- Tests automatiques : `godot --headless --path . -s tests/test_jeu.gd`
- Export web : `godot --headless --path . --export-release "Web" build/web/index.html` (modèles d'export 4.8 requis). L'export est mono-thread, il fonctionne donc dans Safari.
