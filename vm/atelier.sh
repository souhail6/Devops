#!/bin/bash
# Usage : bash atelier.sh 4|5|7   (lancé par les fichiers atelierN.bat)
set -e
if [ -d ~/Devops/.git ]; then git -C ~/Devops pull -q --ff-only
else git clone -q https://github.com/souhail6/Devops.git ~/Devops; fi
cd ~/Devops
. ateliers/lib.sh

case "$1" in
  4)
    bash ateliers/atelier4-docker/run.sh
    echo; echo "##### Travail à faire : frontend + backend + MySQL #####"
    (cd backend && run mvn -B -ntp clean package)
    run docker compose up -d --build --wait --wait-timeout 300 || {
      docker compose ps -a; docker compose logs --tail 40 backend; exit 1; }
    run docker compose ps
    run curl -s -o /dev/null -w 'API via Nginx : HTTP %{http_code}\n' http://localhost:4200/api/projet/all
    run docker volume ls
    run docker network ls
    pause "Capture : terminal, et http://192.168.33.10:4200"
    ;;
  5) bash ateliers/atelier5-sonarqube/run.sh ;;
  7)
    echo "Arrêt de SonarQube et de l'application pour libérer la RAM"
    docker stop sonarqube 2>/dev/null || true
    docker compose stop || true
    bash ateliers/atelier7-minikube/run.sh
    ;;
  *) echo "Usage : atelier.sh 4|5|7"; exit 1 ;;
esac
echo "=== ATELIER $1 TERMINE ==="
