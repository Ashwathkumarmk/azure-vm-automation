

#!/bin/bash

set -Eeuo pipefail

# Load configuration and email credentials
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.env"
#source "$SCRIPT_DIR/.env"
if [[ -f "$SCRIPT_DIR/.env" ]]; then
    source "$SCRIPT_DIR/.env"
fi

echo "===================================="
echo " Azure VM Automation Started"
echo "===================================="

# Verify Azure login
az account show >/dev/null

# Create Resource Group
echo "Creating Resource Group..."
az group create \
  --name "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --output none

# Create VNet and subnet
echo "Creating VNet and subnet..."
az network vnet create \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VNET_NAME" \
  --location "$LOCATION" \
  --address-prefixes "$VNET_ADDRESS" \
  --subnet-prefixes "$SUBNET_ADDRESS" \
  --subnet-prefixes 10.10.1.0/24 \
  --output none

# Create NSG
echo "Creating NSG..."
az network nsg create \
  --resource-group "$RESOURCE_GROUP" \
  --name "$NSG_NAME" \
  --location "$LOCATION" \
  --output none

# Associate NSG with subnet
echo "Associating NSG with subnet..."
az network vnet subnet update \
  --resource-group "$RESOURCE_GROUP" \
  --vnet-name "$VNET_NAME" \
  --name "$SUBNET_NAME" \
  --network-security-group "$NSG_NAME" \
  --output none

# Create VM
echo "Creating Ubuntu VM..."

az vm create \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --location "$LOCATION" \
  --zone "$ZONE" \
  --image Ubuntu2404 \
  --size "$VM_SIZE" \
  --admin-username "$ADMIN_USER" \
  --generate-ssh-keys \
  --vnet-name "$VNET_NAME" \
  --subnet "$SUBNET_NAME" \
  --public-ip-address "" \
  --os-disk-size-gb "$OS_DISK_SIZE" \
  --storage-sku StandardSSD_LRS \
  --output none

echo "VM creation successful."

# Wait 30 seconds
echo "Waiting 30 seconds..."
sleep 30

# Send VM creation email
echo "Sending VM creation notification..."

python3 "$SCRIPT_DIR/send_mail.py" \
  "Azure VM Created" \
  "VM $VM_NAME was successfully created in $LOCATION." \
  || echo "WARNING: Creation email failed. Continuing to deallocate VM."

# Deallocate VM
echo "Deallocating Azure VM..."

if az vm deallocate \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --output none; then

    echo "Checking VM power state..."

    POWER_STATE=$(az vm get-instance-view \
      --resource-group "$RESOURCE_GROUP" \
      --name "$VM_NAME" \
      --query "instanceView.statuses[?starts_with(code, 'PowerState/')].displayStatus | [0]" \
      --output tsv)

    echo "VM state: $POWER_STATE"

    if [[ "$POWER_STATE" == "VM deallocated" ]]; then
        python3 "$SCRIPT_DIR/send_mail.py" \
          "Azure VM Deallocated" \
          "VM $VM_NAME was successfully deallocated. Compute billing has stopped." \
          || echo "WARNING: Deallocation email failed."
    else
        echo "ERROR: VM deallocation could not be verified."
        python3 "$SCRIPT_DIR/send_mail.py" \
          "Azure VM Deallocation Verification Failed" \
          "VM $VM_NAME did not report the expected deallocated state. Current state: $POWER_STATE." \
          || echo "WARNING: Failure notification email also failed."
        exit 1
    fi
else
    echo "ERROR: Azure VM deallocation failed."
    python3 "$SCRIPT_DIR/send_mail.py" \
      "Azure VM Deallocation Failed" \
      "VM $VM_NAME could not be deallocated. Please check Azure immediately." \
      || echo "WARNING: Failure notification email also failed."
    exit 1
fi

echo "===================================="
echo " Azure VM Automation Completed"
echo "===================================="

