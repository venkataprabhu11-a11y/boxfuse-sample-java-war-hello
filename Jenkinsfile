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
        stage('git hub') {
            steps {
                echo "Git..."
                git 'https://github.com/venkataprabhu11-a11y/boxfuse-sample-java-war-hello.git'
            }
        }
        stage('build') {
            steps {
                echo 'buidling....'
                sh 'mvn compile'
            }
        }
        stage('SonarQube Analysis') {
    steps {
        withSonarQubeEnv('SonarQube') {
            sh '''
                mvn sonar:sonar \
                -Dsonar.projectKey=springboot-demo \
                -Dsonar.projectName=SpringBoot-Demo
            '''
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
        stage('Deploy') {
            steps {
                script {
                    echo "Selected environment: ${params.ENVIRONMENT}"
                  
                    if (params.ENVIRONMENT == 'DEV') {
                        sh 'echo Deploying to DEV'
                        sh 'mvn clean package"
                    } else if (params.ENVIRONMENT == 'QA') {
                        sh 'echo Deploying to QA'
                        sh 'mvn clean package"
                    } else if (params.ENVIRONMENT == 'STAGING') {
                        sh 'echo Deploying to STAGING'
                        sh 'mvn clean package"
                    } else {
                        error "Invalid environment: ${params.ENVIRONMENT}"
                    }
                }
            }
        }
                    
        stage('test') {
            steps {
                echo 'testing'
                sh 'mvn test'
            }
        }
    }
}
