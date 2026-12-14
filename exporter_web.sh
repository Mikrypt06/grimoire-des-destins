#!/bin/sh
# Exporte le jeu pour le navigateur dans build/web.
# Usage : GODOT=/chemin/vers/godot ./exporter_web.sh
set -e
GODOT="${GODOT:-godot}"
rm -rf build/web && mkdir -p build/web
"$GODOT" --headless --path . --export-release "Web" build/web/index.html
# Anti-cache : le navigateur recharge les donnees du jeu a chaque nouvelle version.
V=$(date +%s)
sed -i.bak "s#\"executable\":\"index\"#\"executable\":\"index\",\"mainPack\":\"index.pck?v=$V\"#; s#<script src=\"index.js\"#<script src=\"index.js?v=$V\"#" build/web/index.html
rm -f build/web/index.html.bak
echo "Export termine (version $V)"
