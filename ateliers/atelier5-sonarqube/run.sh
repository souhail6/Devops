#!/bin/bash
# Atelier 5, partie 1 : lancer SonarQube (ou le relancer s'il existe déjà)
set -e
. "$(dirname "$0")/../lib.sh"
run docker images sonarqube
if docker container inspect sonarqube >/dev/null 2>&1; then
  run docker start sonarqube
else
  run docker run -d --name sonarqube -p 9000:9000 \
    -v sonarqube-data:/opt/sonarqube/data sonarqube
fi
echo "Attente de SonarQube (1 à 3 minutes)..."
for _ in $(seq 60); do
  if curl -s http://localhost:9000/api/system/status | grep -q '"status":"UP"'; then
    echo "SonarQube est prêt : http://192.168.33.10:9000 (admin/admin)"; exit 0
  fi
  sleep 5
done
echo "Toujours pas prêt. Regarder : docker logs --tail 50 sonarqube"; exit 1
