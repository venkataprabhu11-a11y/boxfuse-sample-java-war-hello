
pipeline {
    agent any

    parameters {
        choice(
            name: 'ENVIRONMENT',
            choices: ['DEV', 'QA', 'STAGING'],
            description: 'Select deployment environment'
        )
    }

    stages {
        stage('GitHub Checkout') {
            steps {
                echo 'Checking out source code...'
                git 'https://github.com/venkataprabhu11-a11y/boxfuse-sample-java-war-hello.git'
            }
        }

        stage('Build') {
            steps {
                echo 'Building application...'
                sh 'mvn clean compile'
            }
        }

        stage('Test') {
            steps {
                echo 'Running unit tests...'
                sh 'mvn test'
            }
        }

        stage('SonarQube Analysis') {
            steps {
                echo 'Starting SonarQube analysis...'
                withSonarQubeEnv('SonarQube') {
                    sh '''
                        mvn org.sonarsource.scanner.maven:sonar-maven-plugin:3.11.0.3922:sonar \
                        -Dsonar.projectKey=springboot-demo \
                        -Dsonar.projectName=Java-WAR-Demo
                    '''
                }
            }
        }

        stage('Trivy Security Scan') {
            steps {
                echo 'Scanning project for vulnerabilities...'
                sh '''
                    trivy fs \
                    --scanners vuln,misconfig,secret \
                    --severity HIGH,CRITICAL \
                    --exit-code 0 \
                    .
                '''
            }
        }

        stage('Quality Gate') {
            steps {
                echo 'Waiting for SonarQube Quality Gate...'
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Package') {
            steps {
                echo 'Packaging WAR application...'
                sh 'mvn package -DskipTests'
                sh 'test -f target/hello-1.0.war'
            }
        }

        stage('Docker Build') {
            steps {
                echo 'Building Java WAR Docker image...'
                sh '''
                    docker build -t java-war-app:${BUILD_NUMBER} .
                '''
            }
        }

        stage('Docker Image Scan') {
            steps {
                echo 'Scanning Docker image...'
                sh '''
                    trivy image \
                    --severity HIGH,CRITICAL \
                    --exit-code 0 \
                    java-war-app:${BUILD_NUMBER}
                '''
            }
        }

        stage('Push to AWS ECR') {
            steps {
                echo 'Pushing image to AWS ECR...'
                sh '''
                    set -e
                    set -o pipefail

                    ECR_URL=492715478536.dkr.ecr.ap-south-2.amazonaws.com
                    ECR_REPO=java_springboot_app

                    aws ecr get-login-password --region ap-south-2 |
                    docker login --username AWS --password-stdin "$ECR_URL"

                    docker tag java-war-app:${BUILD_NUMBER} \
                    "$ECR_URL/$ECR_REPO:${BUILD_NUMBER}"

                    docker push "$ECR_URL/$ECR_REPO:${BUILD_NUMBER}"

                    docker logout "$ECR_URL"
                '''
            }
        }


stage('Test Kubernetes Connection') {
    steps {
        withCredentials([
            string(credentialsId: 'kind-k8s-token',
                   variable: 'K8S_TOKEN'),
            string(credentialsId: 'kind-ca',
                   variable: 'K8S_CA'),
            sshUserPrivateKey(
                credentialsId: 'kind-ssh-key',
                keyFileVariable: 'SSH_KEY',
                usernameVariable: 'SSH_USER'
            )
        ]) {
            sh '''
                set +x
                set -eu

                ssh -i "$SSH_KEY" \
                    -o IdentitiesOnly=yes \
                    -o BatchMode=yes \
                    -o StrictHostKeyChecking=yes \
                    -o UserKnownHostsFile=/var/lib/jenkins/.ssh/known_hosts \
                    -o ExitOnForwardFailure=yes \
                    -N -L 16443:127.0.0.1:41313 \
                    "$SSH_USER@172.31.0.245" &

                TUNNEL_PID=$!

                KCFG=$(mktemp)
                trap 'kill "$TUNNEL_PID" 2>/dev/null || true; rm -f "$KCFG"' EXIT
                chmod 600 "$KCFG"

                for i in $(seq 1 20); do
                    if nc -z 127.0.0.1 16443; then
                        break
                    fi
                    sleep 1
                done

                nc -z 127.0.0.1 16443

                cat > "$KCFG" <<EOF
apiVersion: v1
kind: Config
clusters:
- name: mycluster
  cluster:
    server: https://127.0.0.1:16443
    certificate-authority-data: ${K8S_CA}
users:
- name: jenkins-deployer
  user:
    token: ${K8S_TOKEN}
contexts:
- name: jenkins-context
  context:
    cluster: mycluster
    user: jenkins-deployer
    namespace: dev
current-context: jenkins-context
EOF

                export KUBECONFIG="$KCFG"

                echo "Checking deployment permission..."
                test "$(kubectl auth can-i create deployments -n dev)" = "yes"

                echo "Checking service permission..."
                test "$(kubectl auth can-i create services -n dev)" = "yes"

                echo "Checking namespace access..."
                kubectl get pods -n dev

                echo "Kubernetes connection and permissions verified!"
            '''
        }
    }
}


       
stage('Deploy') {
    when {
        expression { params.ENVIRONMENT == 'DEV' }
    }
    steps {
        echo "Deploying application to DEV Kubernetes namespace..."

        withCredentials([
            string(credentialsId: 'kind-k8s-token',
                   variable: 'K8S_TOKEN'),
            string(credentialsId: 'kind-ca',
                   variable: 'K8S_CA'),
            sshUserPrivateKey(
                credentialsId: 'kind-ssh-key',
                keyFileVariable: 'SSH_KEY',
                usernameVariable: 'SSH_USER'
            )
        ]) {
            sh '''
                set +x
                set -eu

                ECR_URL=492715478536.dkr.ecr.ap-south-2.amazonaws.com
                ECR_REPO=java_springboot_app
                IMAGE="$ECR_URL/$ECR_REPO:$BUILD_NUMBER"

                TMP_DIR=$(mktemp -d)
                KCFG="$TMP_DIR/kubeconfig"
                DOCKER_CONFIG="$TMP_DIR/docker"
                mkdir -p "$DOCKER_CONFIG"
                chmod 700 "$TMP_DIR" "$DOCKER_CONFIG"

                TUNNEL_PID=""

                cleanup() {
                    if [ -n "$TUNNEL_PID" ]; then
                        kill "$TUNNEL_PID" 2>/dev/null || true
                        wait "$TUNNEL_PID" 2>/dev/null || true
                    fi
                    rm -rf "$TMP_DIR"
                }
                trap cleanup EXIT

                echo "Starting SSH tunnel..."

                ssh -i "$SSH_KEY" \
                    -o IdentitiesOnly=yes \
                    -o BatchMode=yes \
                    -o StrictHostKeyChecking=yes \
                    -o UserKnownHostsFile=/var/lib/jenkins/.ssh/known_hosts \
                    -o ExitOnForwardFailure=yes \
                    -o ServerAliveInterval=60 \
                    -o ServerAliveCountMax=3 \
                    -N -L 16443:127.0.0.1:41313 \
                    "$SSH_USER@172.31.0.245" &

                TUNNEL_PID=$!

                for i in $(seq 1 30); do
                    if nc -z 127.0.0.1 16443; then
                        break
                    fi

                    if ! kill -0 "$TUNNEL_PID" 2>/dev/null; then
                        echo "SSH tunnel failed to start"
                        exit 1
                    fi

                    sleep 1
                done

                nc -z 127.0.0.1 16443

                echo "Creating temporary Kubernetes configuration..."

                cat > "$KCFG" <<EOF
apiVersion: v1
kind: Config
clusters:
- name: mycluster
  cluster:
    server: https://127.0.0.1:16443
    certificate-authority-data: ${K8S_CA}
users:
- name: jenkins-deployer
  user:
    token: ${K8S_TOKEN}
contexts:
- name: jenkins-context
  context:
    cluster: mycluster
    user: jenkins-deployer
    namespace: dev
current-context: jenkins-context
EOF

                export KUBECONFIG="$KCFG"

                echo "Logging in to AWS ECR..."

                aws ecr get-login-password --region ap-south-2 |
                    docker --config "$DOCKER_CONFIG" login \
                    --username AWS --password-stdin "$ECR_URL"

                echo "Refreshing Kubernetes ECR image pull secret..."

                kubectl delete secret ecr-registry \
                    -n dev --ignore-not-found=true

                kubectl create secret generic ecr-registry \
                    --from-file=.dockerconfigjson="$DOCKER_CONFIG/config.json" \
                    --type=kubernetes.io/dockerconfigjson \
                    -n dev

                docker --config "$DOCKER_CONFIG" logout "$ECR_URL" \
                    >/dev/null 2>&1 || true

                echo "Deploying image: $IMAGE"

                sed "s|IMAGE_PLACEHOLDER|$IMAGE|g" \
                    k8s/deployment.yaml | kubectl apply -f -

                echo "Applying Kubernetes Service..."

                kubectl apply -f k8s/service.yaml

                echo "Waiting for application rollout..."

                kubectl rollout status deployment/java-war-app \
                    -n dev --timeout=180s

                echo "Checking deployed resources..."

                kubectl get deployment,pods,services -n dev -o wide

                echo "DEV deployment completed successfully!"
            '''
        }
    }
}

    }

    post {
        success {
            echo 'CI/CD pipeline completed successfully!'
        }
        failure {
            echo 'Pipeline failed. Check console output.'
        }
    }
}
