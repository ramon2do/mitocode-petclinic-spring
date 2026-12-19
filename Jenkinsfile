pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
    }

    environment {
        MAVEN_OPTS = '-Dmaven.repo.local=.m2/repository'
        SONAR_USER_HOME = "${WORKSPACE}/.sonar"
        DOCKER_CONFIG = "${WORKSPACE}/.docker"
    }

    stages {
        stage('Build') {
            agent {
                docker {
                    image 'maven:3.9.16-eclipse-temurin-21'
                    reuseNode true
                }
            }
            steps {
                sh 'mvn -B -ntp clean compile'
            }
        }

        stage('Testing') {
            agent {
                docker {
                    image 'maven:3.9.16-eclipse-temurin-21'
                    reuseNode true
                }
            }
            steps {
                sh 'mvn -B -ntp test'
            }
            post {
                always {
                    junit 'target/surefire-reports/*.xml'
                }
            }
        }

        stage('Coverage') {
            agent {
                docker {
                    image 'maven:3.9.16-eclipse-temurin-21'
                    reuseNode true
                }
            }
            steps {
                sh 'mvn -B -ntp jacoco:report'
            }
            post {
                success {
                    archiveArtifacts artifacts: 'target/site/jacoco/**', fingerprint: true
                }
            }
        }

        stage('SonarQube') {
            agent {
                docker {
                    image 'maven:3.9.16-eclipse-temurin-21'
                    reuseNode true
                }
            }
            steps {
                withSonarQubeEnv('sonarqube') {
                    sh 'mvn -B -ntp org.sonarsource.scanner.maven:sonar-maven-plugin:sonar -Dsonar.host.url="$SONAR_HOST_URL"'
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Package') {
            agent {
                docker {
                    image 'maven:3.9.16-eclipse-temurin-21'
                    reuseNode true
                }
            }
            steps {
                sh 'mvn -B -ntp package -DskipTests'
                script {
                    def pom = readMavenPom file: 'pom.xml'
                    def finalName = pom.build?.finalName
                    if (!finalName) {
                        finalName = "${pom.artifactId}-${pom.version}"
                    }
                    env.APP_ARTIFACT_ID = pom.artifactId
                    env.APP_VERSION = pom.version
                    env.APP_JAR_FILE = "target/${finalName}.jar"
                }
                archiveArtifacts artifacts: env.APP_JAR_FILE, fingerprint: true
            }
        }

        stage('DockerHub') {
            agent {
                docker {
                    image 'docker:29.8.0-cli'
                    args '-u root:root -v /var/run/docker.sock:/var/run/docker.sock'
                    reuseNode true
                }
            }
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-credentials',
                    usernameVariable: 'DOCKERHUB_USERNAME',
                    passwordVariable: 'DOCKERHUB_PASSWORD'
                )]) {
                    sh '''
                        set -eu
                        mkdir -p "$DOCKER_CONFIG"
                        printf '%s' "$DOCKERHUB_PASSWORD" |
                          docker login --username "$DOCKERHUB_USERNAME" --password-stdin
                        docker build --pull \
                          --build-arg APP_JAR="$APP_JAR_FILE" \
                          --tag "$DOCKERHUB_USERNAME/$APP_ARTIFACT_ID:$APP_VERSION" \
                          --tag "$DOCKERHUB_USERNAME/$APP_ARTIFACT_ID:latest" .
                        docker push "$DOCKERHUB_USERNAME/$APP_ARTIFACT_ID:$APP_VERSION"
                        docker push "$DOCKERHUB_USERNAME/$APP_ARTIFACT_ID:latest"
                        docker logout
                    '''
                }
            }
        }
    }

    post {
        cleanup {
            cleanWs()
        }
    }
}
