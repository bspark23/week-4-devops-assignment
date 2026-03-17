#!/bin/bash
# provision.sh
# This script sets up the EC2 instance for running a Dockerized WordPress + MySQL stack.
# It is safe to run multiple times (idempotent).

set -e  # Exit immediately if any command fails

echo "=== Starting provisioning ==="

# ----------------------------
# Step 1: Update system packages
# ----------------------------
echo "Updating system packages..."
sudo apt-get update -y
sudo apt-get upgrade -y

# ----------------------------
# Step 2: Install Docker
# Only installs if Docker is not already installed
# ----------------------------
if ! command -v docker &> /dev/null; then
    echo "Installing Docker..."
    sudo apt-get install -y docker.io
    sudo systemctl start docker
    sudo systemctl enable docker
    # Add the current user to the docker group so we don't need sudo for docker commands
    sudo usermod -aG docker "$USER"
    echo "Docker installed successfully."
else
    echo "Docker is already installed. Skipping."
fi

# ----------------------------
# Step 3: Install Docker Compose
# Only installs if Docker Compose is not already installed
# ----------------------------
if ! command -v docker-compose &> /dev/null; then
    echo "Installing Docker Compose..."
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" \
        -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
    echo "Docker Compose installed successfully."
else
    echo "Docker Compose is already installed. Skipping."
fi

# ----------------------------
# Step 4: Install AWS CLI
# Only installs if AWS CLI is not already installed
# ----------------------------
if ! command -v aws &> /dev/null; then
    echo "Installing AWS CLI..."
    sudo apt-get install -y unzip curl
    curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "/tmp/awscliv2.zip"
    unzip /tmp/awscliv2.zip -d /tmp
    sudo /tmp/aws/install
    rm -rf /tmp/awscliv2.zip /tmp/aws
    echo "AWS CLI installed successfully."
else
    echo "AWS CLI is already installed. Skipping."
fi

# ----------------------------
# Step 5: Create the MySQL data directory
# This is where the EBS volume will be mounted
# ----------------------------
echo "Creating /mnt/mysql-data directory..."
sudo mkdir -p /mnt/mysql-data

# ----------------------------
# Step 6: Mount the EBS volume to /mnt/mysql-data
# Replace /dev/xvdf with your actual EBS device name (check with: lsblk)
# Only mounts if not already mounted
# ----------------------------
EBS_DEVICE="/dev/xvdf"
MOUNT_POINT="/mnt/mysql-data"

if ! mountpoint -q "$MOUNT_POINT"; then
    echo "Mounting EBS volume $EBS_DEVICE to $MOUNT_POINT..."

    # Format the volume only if it has no filesystem yet
    if ! sudo blkid "$EBS_DEVICE" &> /dev/null; then
        echo "Formatting $EBS_DEVICE with ext4..."
        sudo mkfs.ext4 "$EBS_DEVICE"
    else
        echo "$EBS_DEVICE already has a filesystem. Skipping format."
    fi

    sudo mount "$EBS_DEVICE" "$MOUNT_POINT"

    # Persist the mount across reboots by adding to /etc/fstab
    if ! grep -q "$EBS_DEVICE" /etc/fstab; then
        echo "$EBS_DEVICE $MOUNT_POINT ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
        echo "Added $EBS_DEVICE to /etc/fstab for persistent mounting."
    fi

    echo "EBS volume mounted successfully."
else
    echo "$MOUNT_POINT is already mounted. Skipping."
fi

# ----------------------------
# Step 7: Set permissions on the data directory
# MySQL runs as UID 999 inside the Docker container
# We set ownership so Docker can write to the directory
# ----------------------------
echo "Setting permissions on $MOUNT_POINT..."
sudo chown -R 999:999 "$MOUNT_POINT"
sudo chmod 755 "$MOUNT_POINT"

echo ""
echo "=== Provisioning complete! ==="
echo "Next steps:"
echo "  1. Copy your project files to this server"
echo "  2. Copy .env.example to .env and fill in your values"
echo "  3. Run: docker-compose up -d"
