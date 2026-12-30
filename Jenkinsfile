pipeline {
    agent any

    environment {
        // ID du credential GitHub créé dans Jenkins (Manage Jenkins > Credentials)
        GIT_CREDENTIALS = 'github-credentials'
        GIT_URL         = 'https://github.com/souhail6/Devops.git'
        GIT_BRANCH      = 'main'
        // Credential Docker Hub (username + access token) créé dans Jenkins
        DOCKERHUB_CREDENTIALS = 'dockerhub-credentials'
        // Tag des images = numéro du build Jenkins
        IMAGE_TAG             = "${BUILD_NUMBER}"
    }

    parameters {
        booleanParam(name: 'MINIKUBE', defaultValue: false,
                     description: 'Atelier 7 : exécuter aussi le stage Minikube (arrête SonarQube pendant ce temps, pour la RAM)')
    }

    options {
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    stages {

        stage('Checkout (Récupération du code)') {
            steps {
                echo 'Récupération du code source depuis GitHub...'
                git branch: "${GIT_BRANCH}",
                    credentialsId: "${GIT_CREDENTIALS}",
                    url: "${GIT_URL}"
            }
        }

        stage('Clean (Nettoyage)') {
            steps {
                dir('backend') {
                    sh 'mvn clean'
                }
            }
        }

        stage('Compile (Compilation)') {
            steps {
                dir('backend') {
                    retry(3) { sh 'mvn compile' }
                }
            }
        }

        stage('Tests unitaires') {
            steps {
                dir('backend') {
                    sh 'mvn test'
                }
            }
            post {
                always {
                    // Publie les rapports JUnit générés par Surefire
                    junit allowEmptyResults: true,
                          testResults: 'backend/target/surefire-reports/*.xml'
                }
            }
        }

        stage('SonarQube (Analyse qualité)') {
            steps {
                dir('backend') {
                    // 'SonarQube' = nom du serveur dans Administrer Jenkins > System
                    // Le token (credential sonar-token) est injecté par withSonarQubeEnv
                    withSonarQubeEnv('SonarQube') {
                        sh 'mvn sonar:sonar'
                    }
                }
            }
        }

        stage('Quality Gate') {
            steps {
                // Attend le résultat envoyé par le webhook SonarQube -> Jenkins
                // et arrête le pipeline si le Quality Gate échoue
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Package (Génération du JAR)') {
            steps {
                dir('backend') {
                    // Construit le livrable seulement si le Quality Gate est passé
                    // (les tests ont déjà été exécutés plus haut)
                    sh 'mvn package -DskipTests'
                }
            }
        }

        stage('Docker Build (Images)') {
            steps {
                withCredentials([usernamePassword(credentialsId: "${DOCKERHUB_CREDENTIALS}",
                                                  usernameVariable: 'DOCKERHUB_USER',
                                                  passwordVariable: 'DOCKERHUB_TOKEN')]) {
                    // backend : copie le JAR validé ; frontend : build Angular + Nginx
                    retry(3) { sh 'docker compose build' }
                }
            }
        }

        stage('Docker Push (Docker Hub)') {
            steps {
                withCredentials([usernamePassword(credentialsId: "${DOCKERHUB_CREDENTIALS}",
                                                  usernameVariable: 'DOCKERHUB_USER',
                                                  passwordVariable: 'DOCKERHUB_TOKEN')]) {
                    sh 'echo "$DOCKERHUB_TOKEN" | docker login -u "$DOCKERHUB_USER" --password-stdin'
                    // Connexion instable : on réessaie, seules les couches manquantes repartent
                    retry(5) { sh 'docker compose push backend frontend' }
                }
            }
            post {
                always { sh 'docker logout' }
            }
        }

        stage('Deploy (Docker Compose)') {
            steps {
                withCredentials([usernamePassword(credentialsId: "${DOCKERHUB_CREDENTIALS}",
                                                  usernameVariable: 'DOCKERHUB_USER',
                                                  passwordVariable: 'DOCKERHUB_TOKEN')]) {
                    // --wait : le stage échoue si un conteneur ne devient pas "healthy"
                    sh 'docker compose up -d --wait --wait-timeout 300'
                    sh 'docker compose ps'
                }
            }
        }

        stage('Monitoring (Prometheus + Grafana)') {
            steps {
                // Le backend expose ses métriques, Prometheus les collecte, Grafana les affiche
                sh 'curl -fsS -o /dev/null http://localhost:8089/actuator/prometheus'
                sh 'curl -fsS --retry 30 --retry-delay 3 --retry-all-errors http://localhost:9090/-/ready'
                sh 'curl -fsS --retry 40 --retry-delay 3 --retry-all-errors http://localhost:3000/api/health'
            }
        }

        stage('Minikube (Kubernetes)') {
            when { expression { params.MINIKUBE } }
            steps {
                sh 'docker stop sonarqube || true'
                retry(3) { sh 'minikube start --driver=docker --cpus=2 --memory=2048 --disk-size=20g' }
                // Control Plane : etcd, apiserver, scheduler, controller-manager
                sh 'kubectl get nodes'
                sh 'kubectl get pods -n kube-system'
                // Un Pod passe du Control Plane au kubelet du noeud
                sh 'kubectl delete pod test-pod --ignore-not-found'
                sh 'kubectl run test-pod --image=nginx --restart=Never'
                sh 'kubectl wait --for=condition=Ready pod/test-pod --timeout=180s'
                sh 'kubectl get pods -o wide'
                sh 'kubectl delete pod test-pod'
            }
            post {
                always {
                    sh 'minikube stop || true'
                    sh 'docker start sonarqube || true'
                }
            }
        }
    }

    post {
        success {
            archiveArtifacts artifacts: 'backend/target/*.jar', fingerprint: true
            echo 'Pipeline terminé : JAR archivé, images poussées, application sur http://192.168.33.10:4200'
        }
        failure {
            echo 'Le pipeline a échoué : consultez les logs de l’étape en rouge.'
        }
    }
}
