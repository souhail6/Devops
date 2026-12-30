#!/bin/bash
# Finit l'installation si besoin, puis configure Jenkins. Résultat dans ~/etape3.log
exec > >(tee ~/etape3.log) 2>&1
while pgrep -f '[/]setup.sh' >/dev/null; do
  echo "$(date +%H:%M:%S) installation en cours : $(tail -n 1 ~/setup.log | tr -d '\r' | cut -c1-90)"
  sleep 15
done
if ! command -v minikube >/dev/null || ! docker image inspect grafana/grafana >/dev/null 2>&1; then
  echo "=== Installation incomplète : reprise ==="
  sudo bash ~/vm/setup.sh || { echo "ECHEC setup.sh"; exit 1; }
fi
echo "=== Versions ==="
java -version 2>&1 | head -1; mvn -version | head -1; docker --version; minikube version --short
sudo docker images --format '{{.Repository}}:{{.Tag}}  {{.Size}}'
sudo bash ~/vm/jenkins-config.sh || echo "ECHEC jenkins-config.sh"
echo "Jenkins : $(systemctl is-active jenkins)"; free -h | head -2; df -h / | tail -1
echo "=== TERMINE ==="
