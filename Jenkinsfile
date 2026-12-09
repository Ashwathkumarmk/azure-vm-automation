
pipeline {
    agent any

    options {
        timestamps()
    }

parameters {
    choice(
        name: 'ACTION',
        choices: ['DEALLOCATE_ONLY', 'CREATE_AND_DEALLOCATE'],
        description: 'Select the Azure VM operation'
    )
}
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

        stage('Create Azure VM') {
	   when {
        expression { params.ACTION == 'CREATE_AND_DEALLOCATE' }
    }
            steps {
                withCredentials([
                    azureServicePrincipal(
                        '921a0bdf-b86a-4b4d-8f6f-e16f0967ca9d'
                    ),
                    string(credentialsId: 'smtp-host', variable: 'SMTP_HOST'),
                    string(credentialsId: 'smtp-port', variable: 'SMTP_PORT'),
                    string(credentialsId: 'smtp-user', variable: 'SMTP_USER'),
                    string(credentialsId: 'smtp-app-password', variable: 'SMTP_APP_PASSWORD'),
                    string(credentialsId: 'mail-from', variable: 'MAIL_FROM'),
                    string(credentialsId: 'mail-to', variable: 'MAIL_TO')
                ]) {
                    sh '''
                        set +x

                        az login \
                          --service-principal \
                          --username "$AZURE_CLIENT_ID" \
                          --password "$AZURE_CLIENT_SECRET" \
                          --tenant "$AZURE_TENANT_ID" \
                          --output none

                        trap 'az logout >/dev/null 2>&1 || true' EXIT

                        az account set \
                          --subscription "$AZURE_SUBSCRIPTION_ID"

                        export SMTP_HOST SMTP_PORT SMTP_USER
                        export SMTP_APP_PASSWORD MAIL_FROM MAIL_TO

                        echo "Starting Azure VM creation..."

                        bash create_vm.sh
                    '''
                }
            }
        }

        stage('Manual Approval') {
    when {
        expression { params.ACTION == 'CREATE_AND_DEALLOCATE' }
    }
    steps {
        input(
            message: 'VM is running. Have you completed your testing? Approve to deallocate the VM.',
            ok: 'Approve Deallocation'
        )
    }
}

        stage('Deallocate Azure VM') {
            steps {
                withCredentials([
                    azureServicePrincipal(
                        '921a0bdf-b86a-4b4d-8f6f-e16f0967ca9d'
                    ),
                    string(credentialsId: 'smtp-host', variable: 'SMTP_HOST'),
                    string(credentialsId: 'smtp-port', variable: 'SMTP_PORT'),
                    string(credentialsId: 'smtp-user', variable: 'SMTP_USER'),
                    string(credentialsId: 'smtp-app-password', variable: 'SMTP_APP_PASSWORD'),
                    string(credentialsId: 'mail-from', variable: 'MAIL_FROM'),
                    string(credentialsId: 'mail-to', variable: 'MAIL_TO')
                ]) {
                    sh '''
                        set +x

                        az login \
                          --service-principal \
                          --username "$AZURE_CLIENT_ID" \
                          --password "$AZURE_CLIENT_SECRET" \
                          --tenant "$AZURE_TENANT_ID" \
                          --output none

                        trap 'az logout >/dev/null 2>&1 || true' EXIT

                        az account set \
                          --subscription "$AZURE_SUBSCRIPTION_ID"

                        . ./config.env

                        echo "Deallocating Azure VM..."

                        az vm deallocate \
                          --resource-group "$RESOURCE_GROUP" \
                          --name "$VM_NAME" \
                          --output none

                        POWER_STATE=$(az vm get-instance-view \
                          --resource-group "$RESOURCE_GROUP" \
                          --name "$VM_NAME" \
                          --query "instanceView.statuses[?starts_with(code, 'PowerState/')].displayStatus | [0]" \
                          --output tsv)

                        echo "VM Power State: $POWER_STATE"

                         if [ "$POWER_STATE" != "VM deallocated" ]; then
                            echo "ERROR: VM deallocation not verified."
                            exit 1
                        fi

                        export SMTP_HOST SMTP_PORT SMTP_USER
                        export SMTP_APP_PASSWORD MAIL_FROM MAIL_TO

                        python3 send_mail.py \
                          "Azure VM Deallocated" \
                          "VM $VM_NAME was successfully deallocated after manual approval."
                    '''
                }
            }
        }
    }

    post {
        success {
            echo 'Azure VM automation completed successfully.'
        }

        failure {
            echo 'Azure VM automation failed. Check the Jenkins console output.'
        }
    }
}

