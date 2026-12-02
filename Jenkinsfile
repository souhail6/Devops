pipeline {
    agent any

    environment {
        // ID du credential GitHub créé dans Jenkins (Manage Jenkins > Credentials)
        GIT_CREDENTIALS = 'github-credentials'
        GIT_URL         = 'https://github.com/souhail6/Devops.git'
        GIT_BRANCH      = 'main'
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
                    sh 'mvn compile'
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

        stage('Package (Génération du JAR)') {
            steps {
                dir('backend') {
                    // Les tests ont déjà été exécutés à l'étape précédente
                    sh 'mvn package -DskipTests'
                }
            }
        }
    }

    post {
        success {
            archiveArtifacts artifacts: 'backend/target/*.jar', fingerprint: true
            echo 'Pipeline CI terminé avec succès : JAR généré et archivé.'
        }
        failure {
            echo 'Le pipeline a échoué : consultez les logs de l’étape en rouge.'
        }
    }
}
