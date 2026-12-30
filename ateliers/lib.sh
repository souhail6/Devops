# Affiche chaque commande avant de l'exécuter, puis attend pour la capture.
run()   { echo; echo "\$ $*"; "$@"; }
pause() { echo; read -rp ">>> $1 [Entrée] " _; }
