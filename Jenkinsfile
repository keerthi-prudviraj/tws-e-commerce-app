
@Library('Shared') _

pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        disableConcurrentBuilds()
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '5'))
        timeout(time: 60, unit: 'MINUTES')
    }

    environment {
        DOCKER_IMAGE_NAME = 'prudvirajkeerthi/easyshop-app'
        DOCKER_MIGRATION_IMAGE_NAME = 'prudvirajkeerthi/easyshop-migration'
        DOCKER_IMAGE_TAG = "${BUILD_NUMBER}"
    }

    stages {

        stage('Cleanup Workspace') {
            steps {
                script {
                    cleanupWorkspace()
                }
            }
        }

        stage('Checkout Repository') {
            steps {
                script {
                    checkoutRepo()
                }
            }
        }

        stage('Code Quality Check') {
            steps {
                sh '''
                    docker run --rm \
                        --user "$(id -u):$(id -g)" \
                        -e HOME=/tmp \
                        -e npm_config_cache=/tmp/npm-cache \
                        -v "$WORKSPACE:/app" \
                        -w /app \
                        node:22-alpine \
                        sh -c "npm ci && npm run lint"
                '''
            }
        }

        stage('Build Main Application') {
            steps {
                script {
                    buildDockerImage(
                        imageName: env.DOCKER_IMAGE_NAME,
                        imageTag: env.DOCKER_IMAGE_TAG,
                        dockerfile: 'Dockerfile',
                        context: '.'
                    )
                }
            }
        }

        stage('Build Migration Image') {
            steps {
                script {
                    buildDockerImage(
                        imageName: env.DOCKER_MIGRATION_IMAGE_NAME,
                        imageTag: env.DOCKER_IMAGE_TAG,
                        dockerfile: 'scripts/Dockerfile.migration',
                        context: '.'
                    )
                }
            }
        }

        stage('Trivy Security Scan') {
            steps {
                sh '''
                    mkdir -p trivy-results

                    trivy image \
                        --scanners vuln \
                        --severity HIGH,CRITICAL \
                        --exit-code 0 \
                        --format table \
                        --output trivy-results/app-report.txt \
                        "$DOCKER_IMAGE_NAME:$DOCKER_IMAGE_TAG"

                    trivy image \
                        --scanners vuln \
                        --severity HIGH,CRITICAL \
                        --exit-code 0 \
                        --format table \
                        --output trivy-results/migration-report.txt \
                        "$DOCKER_MIGRATION_IMAGE_NAME:$DOCKER_IMAGE_TAG"
                '''

                archiveArtifacts artifacts: 'trivy-results/*.txt'

                sh '''
                    trivy image \
                        --scanners vuln \
                        --severity CRITICAL \
                        --exit-code 1 \
                        "$DOCKER_IMAGE_NAME:$DOCKER_IMAGE_TAG"

                    trivy image \
                        --scanners vuln \
                        --severity CRITICAL \
                        --exit-code 1 \
                        "$DOCKER_MIGRATION_IMAGE_NAME:$DOCKER_IMAGE_TAG"
                '''
            }
        }

        stage('Push Docker Images') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'docker-hub-credentials',
                        usernameVariable: 'DOCKER_USERNAME',
                        passwordVariable: 'DOCKER_PASSWORD'
                    )
                ]) {
                    sh '''
                        set +x
                        export DOCKER_CONFIG=$(mktemp -d)
                        trap 'rm -rf "$DOCKER_CONFIG"' EXIT

                        printf '%s' "$DOCKER_PASSWORD" | \
                            docker login -u "$DOCKER_USERNAME" \
                            --password-stdin

                        docker push "$DOCKER_IMAGE_NAME:$DOCKER_IMAGE_TAG"

                        docker push "$DOCKER_MIGRATION_IMAGE_NAME:$DOCKER_IMAGE_TAG"

                        docker logout
                    '''
                }
            }
        }

        stage('Generate Build Report') {
            steps {
                script {
                    generateReport(
                        projectName: 'EasyShop E-Commerce',
                        imageName: "${env.DOCKER_IMAGE_NAME}, ${env.DOCKER_MIGRATION_IMAGE_NAME}",
                        imageTag: env.DOCKER_IMAGE_TAG
                    )
                }
            }
        }
    }

    post {
        success {
            echo 'CI pipeline completed successfully!'
        }

        failure {
            echo 'CI pipeline failed. Check console output.'
        }

        always {
            echo 'Pipeline execution completed.'
        }
    }
}
