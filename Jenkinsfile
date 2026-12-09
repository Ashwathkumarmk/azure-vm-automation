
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

                            az group show \
                              --name rg-vm-automation \
                              --query "{name:name,location:location}" \
                              --output table

                            az vm list \
                              --resource-group rg-vm-automation \
                              --show-details \
                              --output table

                            az logout
                        '''
                    }
                }
            }
        }

        stage('Test Email Notification') {
            steps {
                withCredentials([
                    string(credentialsId: 'smtp-host', variable: 'SMTP_HOST'),
                    string(credentialsId: 'smtp-port', variable: 'SMTP_PORT'),
                    string(credentialsId: 'smtp-user', variable: 'SMTP_USER'),
                    string(credentialsId: 'smtp-app-password', variable: 'SMTP_APP_PASSWORD'),
                    string(credentialsId: 'mail-from', variable: 'MAIL_FROM'),
                    string(credentialsId: 'mail-to', variable: 'MAIL_TO')
                ]) {
                    sh '''
                        set +x

                        export SMTP_HOST SMTP_PORT SMTP_USER
                        export SMTP_APP_PASSWORD MAIL_FROM MAIL_TO

                        python3 send_mail.py \
                          "Jenkins Email Test" \
                          "Email notification test from Jenkins was successful."
                    '''
                }
            }
        }
    }
}

