
#!/bin/bash

set -Eeuo pipefail

# Load configuration and email credentials
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/config.env"

if [[ -f "$SCRIPT_DIR/.env" ]]; then
    source "$SCRIPT_DIR/.env"
fi

echo "===================================="
echo " Azure VM Automation Started"
echo "===================================="

# Verify Azure login
az account show >/dev/null

# Create Resource Group only if it does not exist
echo "Checking Resource Group..."

if ! az group exists --name "$RESOURCE_GROUP" --output tsv | grep -q true; then
    echo "Creating Resource Group..."

    az group create \
      --name "$RESOURCE_GROUP" \
      --location "$LOCATION" \
      --output none
else
    echo "Resource Group already exists."
fi

# Check VNet
echo "Checking Virtual Network..."

if ! az network vnet show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VNET_NAME" \
  --output none 2>/dev/null; then

    echo "Creating VNet and subnet..."

    az network vnet create \
      --resource-group "$RESOURCE_GROUP" \
      --name "$VNET_NAME" \
      --location "$LOCATION" \
      --address-prefixes "$VNET_ADDRESS" \
      --subnet-name "$SUBNET_NAME" \
      --subnet-prefixes "$SUBNET_ADDRESS" \
      --output none
else
    echo "VNet already exists. Reusing existing VNet."
fi

# Check NSG
echo "Checking Network Security Group..."

if ! az network nsg show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$NSG_NAME" \
  --output none 2>/dev/null; then

    echo "Creating NSG..."

    az network nsg create \
      --resource-group "$RESOURCE_GROUP" \
      --name "$NSG_NAME" \
      --location "$LOCATION" \
      --output none
else
    echo "NSG already exists. Reusing existing NSG."
fi

# Associate NSG with subnet
echo "Associating NSG with subnet..."

az network vnet subnet update \
  --resource-group "$RESOURCE_GROUP" \
  --vnet-name "$VNET_NAME" \
  --name "$SUBNET_NAME" \
  --network-security-group "$NSG_NAME" \
  --output none

# Check whether VM already exists
if az vm show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --output none 2>/dev/null; then

    echo "VM $VM_NAME already exists."
    echo "Stopping script to avoid duplicate VM creation."
    exit 1
fi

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

# Send VM creation email
echo "Sending VM creation notification..."

python3 "$SCRIPT_DIR/send_mail.py" \
  "Azure VM Created" \
  "VM $VM_NAME was successfully created in $LOCATION. The VM is running and awaiting manual testing and Jenkins approval for deallocation." \
  || echo "WARNING: Creation email failed."

echo "===================================="
echo " Azure VM Creation Completed"
echo " VM is awaiting manual deallocation"
echo "===================================="

