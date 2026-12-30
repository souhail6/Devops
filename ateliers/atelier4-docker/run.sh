#!/bin/bash
# Atelier 4 : commandes Docker, Dockerfile, Compose
set -e
cd "$(dirname "$0")"; . ../lib.sh

run docker --version
run systemctl is-active docker
run docker images
pause "Capture : environnement Docker"

run docker run hello-world
run docker run --rm ubuntu bash -c "ls; exit"
docker rm -f demo-nginx >/dev/null 2>&1 || true
run docker run -d --name demo-nginx -p 8081:80 nginx
run docker ps
pause "Capture : docker ps, et http://192.168.33.10:8081"
run docker stop demo-nginx
run docker ps -a
run docker rm demo-nginx
docker ps -aq --filter ancestor=hello-world | xargs -r docker rm >/dev/null
run docker rmi hello-world
pause "Capture : stop, rm, rmi"

run docker build -t mon-image:1.0 mon-image
run docker run --rm mon-image:1.0
pause "Capture : image personnalisée"

run docker compose -f ma-stack/docker-compose.yml up -d
pause "Capture : http://192.168.33.10:8082 (serveur mysql-db, user devops, mdp devops123, base devops_db)"
run docker compose -f ma-stack/docker-compose.yml down
