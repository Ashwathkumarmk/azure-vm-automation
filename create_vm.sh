
#!/bin/bash

set -Eeuo pipefail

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

# Check Resource Group
if ! az group exists --name "$RESOURCE_GROUP" --output tsv | grep -q true; then
    az group create \
      --name "$RESOURCE_GROUP" \
      --location "$LOCATION" \
      --output none
fi

# Check VNet
if ! az network vnet show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VNET_NAME" \
  --output none 2>/dev/null; then

    az network vnet create \
      --resource-group "$RESOURCE_GROUP" \
      --name "$VNET_NAME" \
      --location "$LOCATION" \
      --address-prefixes "$VNET_ADDRESS" \
      --subnet-name "$SUBNET_NAME" \
      --subnet-prefixes "$SUBNET_ADDRESS" \
      --output none
fi

# Check NSG
if ! az network nsg show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$NSG_NAME" \
  --output none 2>/dev/null; then

    az network nsg create \
      --resource-group "$RESOURCE_GROUP" \
      --name "$NSG_NAME" \
      --location "$LOCATION" \
      --output none
fi

# Associate NSG with subnet
az network vnet subnet update \
  --resource-group "$RESOURCE_GROUP" \
  --vnet-name "$VNET_NAME" \
  --name "$SUBNET_NAME" \
  --network-security-group "$NSG_NAME" \
  --output none

# Verify SSH rule exists
az network nsg rule show \
  --resource-group "$RESOURCE_GROUP" \
  --nsg-name "$NSG_NAME" \
  --name Allow-SSH-MyIP \
  --output none

# Prevent duplicate VM creation

# Check whether VM already exists
if az vm show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --output none 2>/dev/null; then

    echo "VM already exists. Checking power state..."

    POWER_STATE=$(az vm get-instance-view \
      --resource-group "$RESOURCE_GROUP" \
      --name "$VM_NAME" \
      --query "instanceView.statuses[?starts_with(code, 'PowerState/')].displayStatus | [0]" \
      --output tsv)

    echo "Current VM State: $POWER_STATE"

    if [[ "$POWER_STATE" == "VM deallocated" || "$POWER_STATE" == "VM stopped" ]]; then
    echo "Starting existing VM..."

    az vm start \
      --resource-group "$RESOURCE_GROUP" \
      --name "$VM_NAME" \
      --output none
fi

az vm wait \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --custom "instanceView.statuses[?code=='PowerState/running'] | length(@) > \`0\`"

echo "VM is running successfully."

    echo "Existing VM is ready. Skipping creation."

else

    # Create Ubuntu VM with public IP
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
      --public-ip-sku Standard \
      --os-disk-size-gb "$OS_DISK_SIZE" \
      --storage-sku StandardSSD_LRS \
      --output none

    echo "VM creation successful."
fi


# Display public IP
PUBLIC_IP=$(az vm show \
  --resource-group "$RESOURCE_GROUP" \
  --name "$VM_NAME" \
  --show-details \
  --query publicIps \
  --output tsv)

echo "VM Public IP: $PUBLIC_IP"

# Send creation email
python3 "$SCRIPT_DIR/send_mail.py" \
  "Azure VM Created" \
  "VM $VM_NAME is ready in $LOCATION. Public IP: $PUBLIC_IP. It is awaiting manual testing and Jenkins approval for deallocation." \
  || echo "WARNING: Creation email failed."

echo "Azure VM Creation Completed."

