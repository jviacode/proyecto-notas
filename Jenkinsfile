pipeline {
    agent any

    tools {
        nodejs 'NodeJS-24'
    }

    options {
        disableConcurrentBuilds()
        timestamps()
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                sh 'printf "Checked out commit: "; git rev-parse HEAD'
            }
        }

        stage('Install dependencies') {
            steps {
                sh 'npm ci'
            }
        }

        stage('Test and coverage') {
            steps {
                sh 'npm run test:coverage'
            }
        }

        stage('SonarQube analysis') {
            steps {
                script {
                    def scannerHome = tool 'SonarQubeScanner'
                    withSonarQubeEnv('SonarQube') {
                        withEnv(["SONAR_SCANNER_HOME=${scannerHome}"]) {
                            sh '''
                                "$SONAR_SCANNER_HOME/bin/sonar-scanner" \
                                  -Dsonar.host.url="$SONAR_HOST_URL" \
                                  -Dsonar.qualitygate.wait=false
                            '''
                        }
                    }
                }
            }
        }

        stage('SonarQube quality gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    script {
                        def qualityGate = waitForQualityGate()
                        if (qualityGate.status != 'OK') {
                            error "SonarQube quality gate failed: ${qualityGate.status}"
                        }
                    }
                }
            }
        }

        stage('Build Docker image') {
            steps {
                sh 'docker build --tag "api-notas:$(git rev-parse HEAD)" .'
            }
        }

        stage('Smoke test Docker image') {
            steps {
                withEnv(['SMOKE_DOCKER_NETWORK=container:jenkins']) {
                    sh 'sh scripts/docker-smoke-test.sh "api-notas:$(git rev-parse HEAD)"'
                }
            }
        }

        stage('Trivy image scan') {
            steps {
                sh '''
                    set -eu
                    image_tag="$(git rev-parse HEAD)"
                    docker run --rm \
                      --volume /var/run/docker.sock:/var/run/docker.sock \
                      --volume "${HOME}/.cache/trivy:/root/.cache/trivy" \
                      aquasec/trivy:0.77.0 image \
                      --scanners vuln \
                      --pkg-types os,library \
                      --severity HIGH,CRITICAL \
                      --exit-code 1 \
                      "api-notas:${image_tag}"
                '''
            }
        }

        stage('Publish Docker image') {
            when {
                branch 'main'
            }
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'dockerhub-credentials',
                        usernameVariable: 'DOCKERHUB_USERNAME',
                        passwordVariable: 'DOCKERHUB_TOKEN'
                    )
                ]) {
                    sh '''
                        set -eu
                        : "${DOCKERHUB_NAMESPACE:?Set DOCKERHUB_NAMESPACE in Jenkins}"
                        image_tag="$(git rev-parse HEAD)"
                        image="api-notas:${image_tag}"
                        remote_image="${DOCKERHUB_NAMESPACE}/api-notas"

                        printf '%s' "$DOCKERHUB_TOKEN" | docker login \
                          --username "$DOCKERHUB_USERNAME" \
                          --password-stdin
                        trap 'docker logout >/dev/null' EXIT

                        docker tag "$image" "${remote_image}:${image_tag}"
                        docker tag "$image" "${remote_image}:latest"
                        docker push "${remote_image}:${image_tag}"
                        docker push "${remote_image}:latest"

                        docker logout >/dev/null
                        trap - EXIT
                    '''
                }
            }
        }
    }

    post {
        always {
            junit allowEmptyResults: true, testResults: 'reports/junit.xml'
            archiveArtifacts(
                allowEmptyArchive: true,
                artifacts: 'reports/junit.xml,coverage/lcov.info,coverage/lcov-report/**'
            )
        }
    }
}
