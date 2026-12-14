# Grimoire des destins

Roguelite en vue de dessus (inspiré de The Binding of Isaac), fait avec **Godot 4.8** et jouable dans le navigateur.

## État actuel : les 7 étapes du plan de prototype (0 à 6)

Salles au format d'Isaac : 13 x 7 cases de 32 pixels. Les statistiques du personnage sont affichées à gauche avec une icône chacune ; quand un objet en modifie une, l'écart s'affiche quelques secondes à côté (vert en hausse, rouge en baisse).

- Aren se déplace (avec inertie) et tire dans 4 directions. Les tirs héritent de son mouvement et retombent au sol.
- Un étage généré au hasard : 8 à 10 salles, salle de départ toujours vide (commandes dessinées au sol au premier étage), boss au bout du chemin le plus long.
- Salle d'objet : ouverte au premier étage, derrière une porte dorée à clé ensuite et boutique du Bateleur, chacune dans un cul-de-sac. Une salle de combat garantit une clé.
- Butin des salles vidées : pièces d'argent (1), d'or (5) et de platine (10), plafond 99 ; bombes, clés, demi-cœurs.
- Bombes posables : elles blessent et cassent les roches, qui restent cassées.
- Boutique : 2 objets, une clé, un demi-cœur. Le Coffre (8 fois sur 10, dans un coin) : chaque poussée contre lui met une pièce à l'abri ; ce total est sauvegardé.
- 8 objets avec leurs tags : Comète, Aiguillon du Scorpion, Arc du Sagittaire, Plume de faucon, Cœur de braise, Racine d'argile, Dé d'ivoire, Bourse sans fond. Le tirage favorise un peu les tags déjà possédés.
- Boss : II - La Papesse (100 PV, 4 patterns : pages en éventail, spirale de pages, sceaux au sol, disparition puis cercle de pages ; même rythme du début à la fin, plus solide à l'étage II). Les portes restent scellées pendant le combat ; elle laisse un objet, puis une trappe mène à l'étage suivant.
- Minimap : boss en rouge, salle d'objet en or, boutique en vert.
- Le Grimoire (Tab ou Select) : 8 objectifs en cartes d'arcane, grisées tant qu'elles ne sont pas accomplies, et les objets découverts (nom et image seulement). Les objectifs, les objets vus, les pièces à l'abri et quelques compteurs sont sauvegardés. Les objectifs sont dans `data/objectifs.json` ; ils ne débloquent encore rien.

## Contrôles

| Action | Clavier | Manette |
| --- | --- | --- |
| Se déplacer | Z Q S D (AZERTY) ou W A S D (QWERTY) | Stick gauche ou croix |
| Tirer | Flèches | Stick droit, ou A (bas), B (droite), X (gauche), Y (haut) |
| Poser une bombe | E | LB |
| Ouvrir le Grimoire (pause) | Tab | Select |
| Recommencer après la mort | R ou Entrée | Start |

## Régler le jeu sans toucher au code

- `data/personnages.json` : les statistiques des 24 personnages (document de conception, section 2.5).
- `data/objets.json` : les objets (bonus de statistiques, effets, tags, réserves, phrase affichée au ramassage).
- `data/reglages.json` : la conversion des statistiques en valeurs de jeu (valeur = base + stat × facteur), le personnage de départ, le nombre de salles par étage, l'inertie, les tirs, le butin, les prix de la boutique, les bombes, le poison et les ennemis.

## Lancer

- Dans l'éditeur Godot 4.8 : ouvrir `project.godot`, puis F5.
- Tests automatiques : `godot --headless --path . -s tests/test_jeu.gd`
- Export web : `GODOT=/chemin/vers/godot ./exporter_web.sh` (modèles d'export 4.8 requis). Le script ajoute un numéro de version aux fichiers pour que le navigateur ne garde pas une ancienne version en cache. L'export est mono-thread, il fonctionne donc dans Safari.
