def call(Map config = [:]) {
    validateConfig(config)

    pipeline {
        agent {
            label config.agentLabel ?: 'linux-docker'
        }

        options {
            timestamps()
            ansiColor('xterm')
            disableConcurrentBuilds()
            skipDefaultCheckout(true)
            buildDiscarder(logRotator(numToKeepStr: '30', artifactNumToKeepStr: '10'))
            timeout(time: config.timeoutMinutes ?: 60, unit: 'MINUTES')
        }

        parameters {
            choice(
                name: 'TARGET_ENVIRONMENT',
                choices: ['prod'],
                description: 'Environment whose GitOps Helm values should be updated.'
            )
            string(
                name: 'IMAGE_TAG_OVERRIDE',
                defaultValue: '',
                description: 'Optional image tag override. Leave empty to use branch-commit-build.'
            )
            booleanParam(
                name: 'PUSH_IMAGE',
                defaultValue: false,
                description: 'Push the scanned image to Harbor.'
            )
            booleanParam(
                name: 'UPDATE_GITOPS',
                defaultValue: false,
                description: 'Update Helm values and commit the GitOps repository.'
            )
            booleanParam(
                name: 'ROLLBACK_GITOPS_ON_FAILURE',
                defaultValue: true,
                description: 'Revert the GitOps commit if a later pipeline step fails.'
            )
        }

        environment {
            SERVICE_NAME = "${config.serviceName}"
            SERVICE_PATH = "${config.servicePath}"
            IMAGE_NAME = "${config.imageName ?: config.serviceName}"
            SONAR_PROJECT_KEY = "${config.sonarProjectKey ?: config.serviceName}"
            HARBOR_REGISTRY = "${config.harborRegistry ?: env.ENTERPRISE_HARBOR_REGISTRY ?: 'harbor.example.com'}"
            HARBOR_PROJECT = "${config.harborProject ?: 'enterprise-devops'}"
            HARBOR_CREDENTIALS_ID = "${config.harborCredentialsId ?: 'harbor-robot-account'}"
            SONARQUBE_SERVER = "${config.sonarQubeServer ?: 'sonarqube'}"
            SONAR_TOKEN_CREDENTIALS_ID = "${config.sonarTokenCredentialsId ?: 'sonarqube-token'}"
            GITOPS_REPO_URL = "${config.gitopsRepoUrl ?: 'git@github.com:Thiruselvam80/Enterprise-CICD.git'}"
            GITOPS_BRANCH = "${config.gitopsBranch ?: 'main'}"
            GITOPS_CREDENTIALS_ID = "${config.gitopsCredentialsId ?: 'gitops-ssh-key'}"
            GITOPS_LOCAL_DIR = ".gitops"
            SLACK_CHANNEL = "${config.slackChannel ?: '#devops-alerts'}"
            DOCKER_BUILDKIT = '1'
            GIT_AUTHOR_NAME = 'jenkins-ci'
            GIT_AUTHOR_EMAIL = 'jenkins-ci@example.com'
            GIT_COMMITTER_NAME = 'jenkins-ci'
            GIT_COMMITTER_EMAIL = 'jenkins-ci@example.com'
            COSIGN_KEY_URI = "${config.cosignKeyUri ?: env.ENTERPRISE_COSIGN_KEY_URI ?: ''}"
        }

        stages {
            stage('Checkout') {
                steps {
                    // Pull the application repository that triggered the job.
                    deleteDir()
                    checkout scm

                    // Derive immutable build metadata used by Docker, Harbor,
                    // SonarQube, GitOps commits, and Slack notifications.
                    script {
                        env.GIT_COMMIT_SHORT = sh(
                            script: 'git rev-parse --short=12 HEAD',
                            returnStdout: true
                        ).trim()

                        env.SOURCE_COMMIT = sh(
                            script: 'git rev-parse HEAD',
                            returnStdout: true
                        ).trim()

                        env.REPOSITORY_URL = sh(
                            script: 'git config --get remote.origin.url || echo unknown',
                            returnStdout: true
                        ).trim()

                        def branchName = env.BRANCH_NAME ?: sh(
                            script: 'git rev-parse --abbrev-ref HEAD',
                            returnStdout: true
                        ).trim()

                        env.NORMALIZED_BRANCH = branchName
                            .replaceAll('[^A-Za-z0-9_.-]', '-')
                            .toLowerCase()

                        env.IMAGE_TAG = params.IMAGE_TAG_OVERRIDE?.trim()
                            ? params.IMAGE_TAG_OVERRIDE.trim()
                            : "${env.NORMALIZED_BRANCH}-${env.GIT_COMMIT_SHORT}-${env.BUILD_NUMBER}"

                        if (!(env.IMAGE_TAG ==~ /[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}/)) {
                            error 'Invalid image tag'
                        }
                        if (params.PUSH_IMAGE && (branchName != 'main' || !env.COSIGN_KEY_URI)) {
                            error 'Publishing requires main and a configured KMS signing key'
                        }
                        env.IMAGE_REPOSITORY = "${env.HARBOR_REGISTRY}/${env.HARBOR_PROJECT}/${env.IMAGE_NAME}"
                        env.FULL_IMAGE = "${env.IMAGE_REPOSITORY}:${env.IMAGE_TAG}"
                        env.CI_IMAGE = "${env.IMAGE_NAME}:ci-${env.BUILD_NUMBER}"
                        env.HELM_VALUES_FILE = config.helmValuesFile ?: "gitops/environments/${params.TARGET_ENVIRONMENT}/applications/${config.serviceName}/values.yaml"
                    }
                }
            }

            stage('Install Dependencies') {
                steps {
                    dir(env.SERVICE_PATH) {
                        // Create an isolated Python virtual environment and
                        // install service dependencies before tests/scans run.
                        sh '''
                            set -eu
                            python -m venv .venv
                            . .venv/bin/activate
                            python -m pip install --upgrade pip setuptools wheel
                            python -m pip install -r requirements.txt
                            python -m pip install pytest==9.1.1 httpx==0.28.1
                        '''
                    }
                }
            }

            stage('Unit Tests') {
                steps {
                    dir(env.SERVICE_PATH) {
                        sh '''
                            set -eu
                            . .venv/bin/activate
                            mkdir -p reports
                            python -m pytest tests --junitxml=reports/unit-tests.xml
                        '''
                    }
                }
                post {
                    always {
                        junit allowEmptyResults: true, testResults: "${env.SERVICE_PATH}/reports/unit-tests.xml"
                    }
                }
            }

            stage('SonarQube Scan') {
                steps {
                    // SonarQube provides SAST, maintainability, duplication,
                    // coverage, and quality gate checks before an image can be
                    // published.
                    withSonarQubeEnv(env.SONARQUBE_SERVER) {
                        withCredentials([string(credentialsId: env.SONAR_TOKEN_CREDENTIALS_ID, variable: 'SONAR_TOKEN')]) {
                            sh '''
                                set -eu
                                SONAR_TESTS_ARGUMENT=""
                                if [ -d "${SERVICE_PATH}/tests" ]; then
                                    SONAR_TESTS_ARGUMENT="-Dsonar.tests=${SERVICE_PATH}/tests"
                                fi

                                sonar-scanner \
                                  -Dsonar.projectKey="${SONAR_PROJECT_KEY}" \
                                  -Dsonar.projectName="${SERVICE_NAME}" \
                                  -Dsonar.sources="${SERVICE_PATH}/app" \
                                  ${SONAR_TESTS_ARGUMENT} \
                                  -Dsonar.python.version=3.12 \
                                  -Dsonar.host.url="${SONAR_HOST_URL}" \
                                  -Dsonar.token="${SONAR_TOKEN}" \
                                  -Dsonar.qualitygate.wait=true
                            '''
                        }
                    }
                }
            }

            stage('Docker Build') {
                steps {
                    dir(env.SERVICE_PATH) {
                        // Build the service image from the optimized Dockerfile.
                        // --pull refreshes the base image for patched runtimes,
                        // while labels preserve traceability in Harbor.
                        sh '''
                            set -eu
                            docker build \
                              --pull \
                              --label "org.opencontainers.image.revision=${SOURCE_COMMIT}" \
                              --label "org.opencontainers.image.source=${REPOSITORY_URL}" \
                              --label "org.opencontainers.image.created=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
                              --tag "${CI_IMAGE}" \
                              .
                        '''
                    }
                }
            }

            stage('Docker Tag') {
                steps {
                    sh '''
                        set -eu
                        docker tag "${CI_IMAGE}" "${FULL_IMAGE}"
                    '''
                }
            }

            stage('Trivy Scan') {
                steps {
                    // Block critical/high vulnerabilities before any image is
                    // pushed. Reports are archived for audit and compliance.
                    sh '''
                        set -eu
                        mkdir -p reports/trivy
                        trivy image \
                          --severity HIGH,CRITICAL \
                          --exit-code 1 \
                          --format table \
                          "${FULL_IMAGE}"

                        trivy image \
                          --severity HIGH,CRITICAL,MEDIUM,LOW \
                          --format json \
                          --output "reports/trivy/${SERVICE_NAME}-${IMAGE_TAG}.json" \
                          "${FULL_IMAGE}"
                    '''
                }
                post {
                    always {
                        archiveArtifacts allowEmptyArchive: true, artifacts: "reports/trivy/${env.SERVICE_NAME}-${env.IMAGE_TAG}.json"
                    }
                }
            }

            stage('Push Harbor') {
                when {
                    expression { return params.PUSH_IMAGE }
                }
                steps {
                    // Authenticate with a scoped Harbor robot account, push the
                    // scanned image, and remove credentials from the Docker CLI
                    // session immediately after the push.
                    withCredentials([usernamePassword(
                        credentialsId: env.HARBOR_CREDENTIALS_ID,
                        usernameVariable: 'HARBOR_USERNAME',
                        passwordVariable: 'HARBOR_PASSWORD'
                    )]) {
                        sh '''
                            set -eu
                            set +x
                            export DOCKER_CONFIG="$(mktemp -d)"
                            trap 'docker logout "${HARBOR_REGISTRY}" >/dev/null 2>&1 || true; rm -rf "$DOCKER_CONFIG"' EXIT
                            echo "${HARBOR_PASSWORD}" | docker login "${HARBOR_REGISTRY}" --username "${HARBOR_USERNAME}" --password-stdin
                            docker push "${FULL_IMAGE}"
                            digest="$(crane digest "$FULL_IMAGE")"
                            printf '%s' "$digest" | grep -Eq '^sha256:[a-f0-9]{64}$'
                            signed="$IMAGE_REPOSITORY@$digest"
                            cosign sign --yes --key "$COSIGN_KEY_URI" \
                              -a git.repository="$REPOSITORY_URL" -a git.revision="$SOURCE_COMMIT" \
                              -a ci.pipeline="$JOB_NAME" -a ci.build_url="$BUILD_URL" \
                              -a image.created="$(docker inspect --format '{{.Created}}' "$FULL_IMAGE")" \
                              -a image.digest="$digest" "$signed"
                            cosign verify --key "$COSIGN_KEY_URI" -a git.revision="$SOURCE_COMMIT" "$signed"
                            printf '%s' "$digest" > .verified-digest
                        '''
                    }
                }
            }

            stage('Update Helm Chart') {
                when {
                    allOf {
                        expression { return params.PUSH_IMAGE }
                        expression { return params.UPDATE_GITOPS }
                    }
                }
                steps {
                    // Clone the GitOps repo and update the Helm values file with
                    // the newly published image repository and immutable tag.
                    sshagent(credentials: [env.GITOPS_CREDENTIALS_ID]) {
                        sh '''
                            set -eu
                            rm -rf "${GITOPS_LOCAL_DIR}"
                            git clone --branch "${GITOPS_BRANCH}" "${GITOPS_REPO_URL}" "${GITOPS_LOCAL_DIR}"
                            cd "${GITOPS_LOCAL_DIR}"

                            if [ ! -f "${HELM_VALUES_FILE}" ]; then
                                echo "Missing Helm values file: ${HELM_VALUES_FILE}"
                                exit 1
                            fi

                            export IMAGE_DIGEST="$(cat ../.verified-digest)"
                            test -n "$IMAGE_DIGEST"
                            yq -i '.image.repository = strenv(IMAGE_REPOSITORY) | .image.tag = strenv(IMAGE_TAG) | .image.digest = strenv(IMAGE_DIGEST)' "$HELM_VALUES_FILE"
                            helm lint "helm/charts/applications/$SERVICE_NAME" -f "$HELM_VALUES_FILE"
                        '''
                    }
                }
            }

            stage('Commit GitOps Repository') {
                when {
                    allOf {
                        expression { return params.PUSH_IMAGE }
                        expression { return params.UPDATE_GITOPS }
                    }
                }
                steps {
                    // Commit and push only the Helm values change. ArgoCD will
                    // later detect this Git change and reconcile Kubernetes.
                    sshagent(credentials: [env.GITOPS_CREDENTIALS_ID]) {
                        dir(env.GITOPS_LOCAL_DIR) {
                            sh '''
                                set -eu
                                git config user.name "${GIT_AUTHOR_NAME}"
                                git config user.email "${GIT_AUTHOR_EMAIL}"
                                git add "${HELM_VALUES_FILE}"

                                if git diff --cached --quiet; then
                                    echo "No GitOps changes detected."
                                    exit 0
                                fi

                                git commit -m "[skip ci] Deploy ${SERVICE_NAME} ${IMAGE_TAG} to ${TARGET_ENVIRONMENT}"
                                git rev-parse HEAD > ../.gitops-commit
                                git push origin "HEAD:${GITOPS_BRANCH}"
                            '''
                        }
                    }

                    script {
                        if (fileExists('.gitops-commit')) {
                            env.GITOPS_COMMIT = readFile('.gitops-commit').trim()
                            env.GITOPS_UPDATED = 'true'
                        }
                    }
                }
            }

            stage('Check GitOps Sync') {
                when { expression { env.GITOPS_UPDATED == 'true' } }
                steps {
                    withCredentials([string(credentialsId: 'argocd-read-token', variable: 'ARGOCD_AUTH_TOKEN')]) {
                        sh '''
                            set -eu
                            app="$SERVICE_NAME-$TARGET_ENVIRONMENT"
                            argocd app get "$app" --refresh >/dev/null
                            argocd app wait "$app" --sync --health --timeout 600
                            digest="$(cat .verified-digest)"
                            argocd app get "$app" -o json | jq -e --arg image "$IMAGE_REPOSITORY@$digest" '.status.summary.images | index($image) != null'
                        '''
                    }
                }
            }

            stage('Slack Notification') {
                steps {
                    // Send a final success message after CI, security checks,
                    // image publishing, and GitOps updates complete.
                    script {
                        notifySlack(
                            'SUCCESS',
                            'good',
                            "SUCCESS: ${env.SERVICE_NAME} ${env.IMAGE_TAG} build passed. GitOps updated: ${env.GITOPS_UPDATED ?: false}. Image: ${env.FULL_IMAGE}"
                        )
                    }
                }
            }
        }

        post {
            failure {
                script {
                    // Rollback is intentionally implemented in the failure hook
                    // so it runs even when an earlier stage stops the pipeline.
                    stage('Rollback on Failure') {
                        rollbackGitOpsIfNeeded()
                    }

                    stage('Slack Failure Notification') {
                        notifySlack(
                            'FAILURE',
                            'danger',
                            "FAILURE: ${env.SERVICE_NAME} build ${env.BUILD_NUMBER} failed on ${params.TARGET_ENVIRONMENT}. GitOps rollback attempted: ${params.ROLLBACK_GITOPS_ON_FAILURE}."
                        )
                    }
                }
            }

            always {
                script {
                    currentBuild.description = "${env.SERVICE_NAME} ${env.IMAGE_TAG ?: 'not-tagged'} -> ${params.TARGET_ENVIRONMENT}"
                }
            }
        }
    }
}

private void validateConfig(Map config) {
    ['serviceName', 'servicePath'].each { key ->
        if (!config[key]) {
            error "enterpriseMicroservicePipeline requires config.${key}"
        }
    }
}

private void notifySlack(String status, String color, String message) {
    try {
        slackSend(channel: env.SLACK_CHANNEL, color: color, message: message)
    } catch (Exception ignored) {
        echo "Slack notification skipped. Status=${status}, message=${message}"
    }
}

private void rollbackGitOpsIfNeeded() {
    if (!params.ROLLBACK_GITOPS_ON_FAILURE) {
        echo 'GitOps rollback skipped because ROLLBACK_GITOPS_ON_FAILURE=false.'
        return
    }

    if (env.GITOPS_UPDATED != 'true' || !env.GITOPS_COMMIT?.trim()) {
        echo 'GitOps rollback skipped because no GitOps commit was pushed by this build.'
        return
    }

    sshagent(credentials: [env.GITOPS_CREDENTIALS_ID]) {
        dir(env.GITOPS_LOCAL_DIR) {
            sh '''
                set -eu
                git fetch origin "${GITOPS_BRANCH}"
                git checkout "${GITOPS_BRANCH}"
                git pull --ff-only origin "${GITOPS_BRANCH}"
                git revert --no-edit "${GITOPS_COMMIT}"
                git push origin "HEAD:${GITOPS_BRANCH}"
            '''
        }
    }
}
