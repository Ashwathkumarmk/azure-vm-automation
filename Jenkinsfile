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

        stage('Authenticate to Azure') {
            steps {
                script {
                    withCredentials([
                        azureServicePrincipal(
                            '921a0bdf-b86a-4b4d-8f6f-e16f0967ca9d'
                        )
                    ]) {
                        sh '''
                            set +x
                            az login \
                              --service-principal \
                              --username "$AZURE_CLIENT_ID" \
                              --password "$AZURE_CLIENT_SECRET" \
                              --tenant "$AZURE_TENANT_ID" \
                              --output none

                            az account set \
                              --subscription "$AZURE_SUBSCRIPTION_ID"

                            echo "Azure authentication successful"

                            az account show \
                              --query "{name:name,id:id}" \
                              --output table

                            az logout
                        '''
                    }
                }
            }
        }
    }
}
