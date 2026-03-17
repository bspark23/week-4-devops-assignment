# Week 4 Assessment — Dockerized WordPress + MySQL on AWS EC2

A two-tier web application deployed using Docker Compose on an AWS EC2 instance,
with persistent MySQL storage on an EBS volume and automated S3 backups.

---

## Architecture

```
User → Internet → EC2 (port 80) → WordPress container → MySQL container → EBS Volume
                                                                        → S3 Backups
```

See [architecture.md](./architecture.md) for a full explanation.

---

## Prerequisites

- AWS EC2 instance running Ubuntu 22.04
- EBS volume attached to the instance (default device: `/dev/xvdf`)
- S3 bucket created for backups
- SSH access to the instance

---

## Deployment Steps

### 1. SSH into your EC2 instance

```bash
ssh -i your-key.pem ubuntu@<EC2_PUBLIC_IP>
```

### 2. Clone the repository

```bash
git clone https://github.com/your-username/week4-assessment.git
cd week4-assessment
```

### 3. Run the provisioning script

This installs Docker, Docker Compose, AWS CLI, mounts the EBS volume, and sets permissions.

```bash
chmod +x provision.sh
./provision.sh
```

> After running, log out and back in (or run `newgrp docker`) so the docker group takes effect.

### 4. Create your .env file

```bash
cp .env.example .env
nano .env   # Replace placeholder values with your real credentials
```

### 5. Start the containers

```bash
docker-compose up -d
```

### 6. Open WordPress in your browser

```
http://<EC2_PUBLIC_IP>
```

Complete the WordPress setup wizard.

### 7. Run a database backup

Edit `backup.sh` and set your S3 bucket name, then:

```bash
chmod +x backup.sh
./backup.sh
```

---

## File Reference

| File | Purpose |
|------|---------|
| `provision.sh` | Prepares the EC2 instance (Docker, Compose, AWS CLI, EBS mount) |
| `docker-compose.yml` | Defines the WordPress and MySQL services |
| `.env.example` | Template for environment variables — copy to `.env` |
| `backup.sh` | Dumps MySQL database and uploads to S3 |
| `architecture.md` | Architecture explanation and scaling discussion |
| `screenshots/` | Assessment evidence screenshots |

---

## Stopping the Application

```bash
docker-compose down
```

To also remove volumes (destructive — deletes container data):

```bash
docker-compose down -v
```

---

## Notes

- Never commit your `.env` file — it is listed in `.gitignore`
- MySQL data is persisted on the EBS volume at `/mnt/mysql-data`
- The EBS volume is added to `/etc/fstab` so it remounts automatically on reboot
