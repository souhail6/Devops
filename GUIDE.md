# Guide DevOps : ateliers 1 à 7

VM : `192.168.33.10`. Les commandes marquées **PC** se lancent dans PowerShell, les autres dans la VM (`vagrant ssh`).

| Service | Adresse |
|---|---|
| Jenkins / Blue Ocean | http://192.168.33.10:8080 et `/blue` |
| SonarQube | http://192.168.33.10:9000 |
| Application (Angular) | http://192.168.33.10:4200 |
| API Spring Boot | http://192.168.33.10:8089/projet/all |
| Grafana (admin/admin) | http://192.168.33.10:3000/d/devops-backend |
| Prometheus | http://192.168.33.10:9090/targets |
| Adminer (atelier 4) | http://192.168.33.10:8082 |

## 1. La VM (ateliers 1 et 3)

**D'abord, vérifier si l'ancienne VM existe encore (PC) :**

```powershell
vagrant global-status
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" list vms
```

- **Elle existe et démarre :** la garder. La lancer avec `vagrant up` depuis son dossier d'origine, y copier `vm/setup.sh` et `vm/install_devops_tools.sh`, puis `sudo bash setup.sh`. Le script n'installe que ce qui manque.
- **Elle n'existe plus :** depuis le dossier `vm` de ce projet (PC) :

```powershell
vagrant up
vagrant ssh
```

Ne pas lancer les deux VM ensemble : elles ont la même adresse IP. La VM prend 8 Go de RAM ; si le PC en a peu, `$env:VM_MEMORY=6144` avant `vagrant up`.

Vérifier : `java -version`, `mvn -version`, `docker images`, `systemctl status jenkins`.

## 2. Configurer Jenkins (atelier 3)

1. Ouvrir Jenkins, coller le mot de passe donné par `sudo cat /var/lib/jenkins/secrets/initialAdminPassword`.
2. **Install suggested plugins**, puis changer le mot de passe admin (admin > Security).
3. **Administrer Jenkins > Tools**, décocher « Install automatically » pour les deux :
   - JDK : nom `JAVA_HOME`, chemin `/usr/lib/jvm/java-21-openjdk-amd64/`
   - Maven : nom `M2_HOME`, chemin `/usr/share/maven`
4. **Plugins > Available** : installer `Blue Ocean` et `SonarQube Scanner`, redémarrer.
5. **Credentials > System > Global** :

| ID exact | Type | Contenu |
|---|---|---|
| `github-credentials` | Username with password | utilisateur GitHub + token GitHub |
| `dockerhub-credentials` | Username with password | utilisateur Docker Hub + access token (Read & Write) |
| `sonar-token` | Secret text | token SonarQube (étape 5) |

## 3. Premier job et Blue Ocean (ateliers 2 et 4)

**Atelier 2** : New Item > `MonPremierJob` > Freestyle > Execute shell :

```bash
echo "========================================"
echo "Bonjour depuis Jenkins !"
echo "Date système : $(date)"
echo "Numéro de build : $BUILD_NUMBER"
echo "Nom du job : $JOB_NAME"
echo "Workspace : $WORKSPACE"
echo "========================================"
```

Le lancer de trois façons et comparer la première ligne de Console Output :

| Déclencheur | Réglage | Première ligne |
|---|---|---|
| Manuel | triangle vert | `Started by user` |
| CRON | Build periodically : `* * * * *` | `Started by timer` |
| À distance | Trigger builds remotely, token = prénom, puis ouvrir `/job/MonPremierJob/build?token=souhail` | `Started by remote host` |

Décocher le CRON après le test, sinon un build part chaque minute.

**Blue Ocean** : New Item > `MonPipelineBlueOcean` > Pipeline, coller `ateliers/atelier4-blueocean/Jenkinsfile`, lancer, puis ouvrir `/blue`.

## 4. Docker (atelier 4)

Récupérer le projet dans la VM, puis lancer les commandes de l'atelier (le script s'arrête à chaque capture) :

```bash
git clone https://github.com/souhail6/Devops.git && cd Devops
bash ateliers/atelier4-docker/run.sh
```

**Travail à faire** (frontend + backend + MySQL) :

```bash
(cd backend && mvn clean package)
docker compose up -d --build --wait
docker compose ps
```

| Contrainte | Où dans `docker-compose.yml` |
|---|---|
| Backend après la base | `depends_on: mysql`, `service_healthy` |
| Frontend après le backend | `depends_on: backend`, `service_healthy` |
| Volume persistant | `mysql-data` |
| Réseau dédié | `devops-net` |

Preuve de persistance : ajouter un projet dans l'application, `docker compose down`, `docker compose up -d --wait`, il est toujours là. Ne pas utiliser `down -v`, qui efface le volume.

## 5. SonarQube (atelier 5)

1. `bash ateliers/atelier5-sonarqube/run.sh`, se connecter avec `admin/admin`, changer le mot de passe.
2. Créer un projet **manuellement** : clé `gestion-projets-backend`, nom `Gestion Projets Backend`. Générer un token, choisir Maven.
3. Mettre le token dans Jenkins (credential `sonar-token`).
4. **Administrer Jenkins > System > SonarQube servers** : cocher l'injection des variables, nom `SonarQube` (exactement), URL `http://192.168.33.10:9000`, token `sonar-token`.
5. **Tools > SonarQube Scanner** : ajouter une installation.
6. Dans SonarQube, **Administration > Configuration > Webhooks** : URL `http://192.168.33.10:8080/sonarqube-webhook/` (avec le `/` final). Sans lui, le stage Quality Gate attend puis échoue.
7. New Item > `Pipeline-SonarQube` > Pipeline, coller `Jenkinsfile-sonarqube`, lancer.

Réponses à relever sur le dashboard après l'analyse :

| Question | Résultat |
|---|---|
| Quality Gate | |
| Bugs | |
| Vulnerabilities | |
| Code Smells | |
| Coverage | |
| Duplications | |
| Dette technique | |

Captures : dashboard, projet + token (masquer le token), configuration dans Jenkins, pipeline vert dans Blue Ocean, résultats, Quality Gate.

## 6. Pipeline complet

New Item > `Devops-CI` > Pipeline > *Pipeline script from SCM* > Git, URL du dépôt, `github-credentials`, branche `*/main`, script `Jenkinsfile`.

Checkout → Clean → Compile → Tests → SonarQube → Quality Gate → Package → Docker Build → Docker Push → Deploy → Monitoring → Minikube (option `MINIKUBE`)

A la fin, l'application répond sur http://192.168.33.10:4200.

## 7. Minikube (atelier 7)

Libérer de la RAM, puis lancer l'atelier **sans sudo** :

```bash
docker stop sonarqube; docker compose stop
bash ateliers/atelier7-minikube/run.sh
```

Pour revenir au pipeline : `minikube stop`, `docker start sonarqube`.

## Questions probables

- **Pourquoi le JAR est copié dans l'image, pas recompilé ?** On déploie exactement l'artefact qui a passé les tests et le Quality Gate.
- **Pourquoi H2 dans les tests ?** `contextLoads` démarre Spring et a besoin d'une base. H2 en mémoire évite un MySQL sur Jenkins. L'application, elle, utilise MySQL.
- **Pourquoi le frontend appelle `/api` ?** `localhost:8080` désignerait le PC de l'utilisateur. Nginx reçoit `/api` et le transmet au conteneur `backend`.
- **Pourquoi le port 8089 ?** Jenkins occupe déjà 8080.
- **`depends_on` seul suffit-il ?** Non, il attend le démarrage du conteneur, pas que MySQL soit prêt. D'où les `healthcheck`.
- **Prometheus et Grafana ?** Le backend expose ses métriques sur `/actuator/prometheus`. Prometheus vient les lire toutes les 15 s et les stocke, Grafana les affiche.
- **Image et conteneur ?** L'image est le modèle, le conteneur une instance en exécution.
- **Que se passe-t-il quand on crée un Pod ?** L'apiserver l'enregistre dans etcd, le scheduler choisit le noeud, le kubelet demande au runtime de le lancer.

## Dépannage

| Problème | Solution |
|---|---|
| `permission denied ... docker.sock` (Jenkins) | `sudo usermod -aG docker jenkins && sudo systemctl restart jenkins` |
| Même erreur dans le terminal | se déconnecter puis `vagrant ssh` |
| Quality Gate bloqué | vérifier le webhook et son `/` final |
| SonarQube s'arrête | `docker logs --tail 50 sonarqube`, souvent la RAM |
| Backend `unhealthy` | `docker logs gp-backend` |
| `invalid reference format` | nom Docker Hub en minuscules dans le credential |
