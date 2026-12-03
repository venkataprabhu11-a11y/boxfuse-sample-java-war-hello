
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

        // 1. Checkout source code
        stage('GitHub Checkout') {
            steps {
                echo 'Checking out source code...'
                git 'https://github.com/venkataprabhu11-a11y/boxfuse-sample-java-war-hello.git'
            }
        }

        // 2. Compile application
        stage('Build') {
            steps {
                echo 'Building application...'
                sh 'mvn clean compile'
            }
        }

        // 3. Run unit tests
        stage('Test') {
            steps {
                echo 'Running unit tests...'
                sh 'mvn test'
            }
        }

        // 4. SonarQube code analysis
        stage('SonarQube Analysis') {
            steps {
                echo 'Starting SonarQube analysis...'

                withSonarQubeEnv('SonarQube') {
                    sh '''
                        mvn org.sonarsource.scanner.maven:sonar-maven-plugin:3.11.0.3922:sonar \
                -Dsonar.projectKey=springboot-demo \
                -Dsonar.projectName=SpringBoot-Demo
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
        stage('Docker Build') {
    steps {
        echo 'Building Docker image...'

        sh '''
            docker build \
            -t my-java-app:${BUILD_NUMBER} .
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
            my-java-app:${BUILD_NUMBER}
        '''
    }
}

        // 5. Check SonarQube Quality Gate
        stage('Quality Gate') {
            steps {
                echo 'Waiting for SonarQube Quality Gate...'

                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        // 6. Package and deploy based on environment
        stage('Deploy') {
            steps {
                script {
                    echo "Selected environment: ${params.ENVIRONMENT}"

                    if (params.ENVIRONMENT == 'DEV') {
                        sh 'mvn package -DskipTests'
                        echo 'Deploying to DEV'

                    } else if (params.ENVIRONMENT == 'QA') {
                        sh 'mvn package -DskipTests'
                        echo 'Deploying to QA'

                    } else if (params.ENVIRONMENT == 'STAGING') {
                        sh 'mvn package -DskipTests'
                        echo 'Deploying to STAGING'

                    } else {
                        error "Invalid environment: ${params.ENVIRONMENT}"
                    }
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
