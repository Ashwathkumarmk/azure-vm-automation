pipeline {
    agent any

    stages {
        stage('Verify Jenkins') {
            steps {
                echo 'Jenkins is connected successfully!'
            }
        }

        stage('Verify Azure CLI') {
            steps {
                sh 'az version'
            }
        }

        stage('Verify Git') {
            steps {
                sh 'git --version'
            }
        }
    }
}
