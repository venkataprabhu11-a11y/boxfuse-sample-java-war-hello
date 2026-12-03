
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
            string(credentialsId: 'kind-k8s-ca',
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

                # Start SSH tunnel
                ssh -i "$SSH_KEY" \
                    -o IdentitiesOnly=yes \
                    -o BatchMode=yes \
                    -o StrictHostKeyChecking=yes \
                    -o UserKnownHostsFile=/var/lib/jenkins/.ssh/known_hosts \
                    -o ExitOnForwardFailure=yes \
                    -N -L 16443:127.0.0.1:41313 \
                    "$SSH_USER@172.31.0.245" &

                TUNNEL_PID=$!

                cleanup() {
                    kill "$TUNNEL_PID" 2>/dev/null || true
                }
                trap cleanup EXIT

                # Wait for tunnel
                for i in $(seq 1 20); do
                    if nc -z 127.0.0.1 16443; then
                        break
                    fi
                    sleep 1
                done

                nc -z 127.0.0.1 16443

                # Create temporary kubeconfig
                KCFG=$(mktemp)
                chmod 600 "$KCFG"

                trap 'kill "$TUNNEL_PID" 2>/dev/null || true; rm -f "$KCFG"' EXIT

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

                echo "Checking Kubernetes API..."
                kubectl get nodes

                echo "Checking deployment permissions..."
                kubectl auth can-i create deployments -n dev

                echo "Checking restricted access..."
                kubectl auth can-i get nodes

                echo "Kubernetes connection test completed."
            '''
        }
    }
}

        stage('Deploy') {
            steps {
                echo "Selected environment: ${params.ENVIRONMENT}"
                echo 'ECR push completed. Kubernetes deployment will be configured next.'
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
