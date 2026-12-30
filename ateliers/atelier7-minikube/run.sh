#!/bin/bash
# Atelier 7 : cluster Minikube. A lancer avec l'utilisateur vagrant, sans sudo.
set -e
cd "$(dirname "$0")"; . ../lib.sh

run docker --version
run kubectl version --client
pause "Capture : prérequis"

run minikube start --driver=docker --cpus=2 --memory=2048 --disk-size=20g
run minikube status
run kubectl get nodes
run kubectl cluster-info
pause "Capture : cluster démarré"

run kubectl get pods -n kube-system
pause "Capture : composants du Control Plane"
run kubectl describe node minikube
pause "Capture : Capacity / Allocatable / Conditions (Ready = True)"
run minikube ssh -- uname -a
pause "Capture : entrée dans le noeud (à la main : minikube ssh, puis exit)"

run kubectl delete pod test-pod --ignore-not-found
run kubectl run test-pod --image=nginx --restart=Never
run kubectl wait --for=condition=Ready pod/test-pod --timeout=180s
run kubectl get pods
run kubectl describe pod test-pod
pause "Capture : PodScheduled = True"
run kubectl delete pod test-pod
echo; echo "Pour libérer la RAM : minikube stop"
