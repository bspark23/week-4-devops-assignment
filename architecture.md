# Architecture Overview — Week 4 Assessment
## Dockerized WordPress + MySQL on AWS EC2

---

## Project Directory Structure

```
week4-assessment/
├── provision.sh        # EC2 setup script (Docker, Docker Compose, AWS CLI, EBS mount)
├── docker-compose.yml  # Defines the WordPress and MySQL services
├── .env.example        # Template for environment variables (copy to .env)
├── backup.sh           # Automated MySQL backup script to S3
├── architecture.md     # This file
└── screenshots/        # Evidence screenshots for the assessment
```

---

## Architecture Flow

```
User → Internet → EC2 Instance (port 80)
                      │
                      ▼
                  Docker Engine
                      │
          ┌───────────┴───────────┐
          │                       │
     WordPress               MySQL 8
     (port 80)           (internal only)
          │                       │
          └───────────┬───────────┘
                      │
               wp-network (bridge)
                      │
                      ▼
              EBS Volume (/mnt/mysql-data)
                      │
                      ▼
              S3 Bucket (backups)
```

A user makes an HTTP request over the internet to the EC2 instance's public IP on port 80. The request hits the WordPress container, which connects to the MySQL container over the internal Docker bridge network (`wp-network`). MySQL reads and writes data to the EBS volume mounted at `/mnt/mysql-data`. Periodic backups are taken using `backup.sh`, which dumps the database and uploads it to an S3 bucket.

---

## Why EBS is Used for MySQL Persistence

By default, data written inside a Docker container is stored in the container's writable layer. This data is lost when the container is removed or recreated.

An EBS (Elastic Block Store) volume is a network-attached persistent disk that exists independently of the EC2 instance and its containers. By mounting the EBS volume to `/mnt/mysql-data` and mapping that path into the MySQL container, all database files are written to the EBS volume instead of the container layer.

This means:
- Data survives container restarts and re-deployments
- Data survives if Docker is reinstalled
- The volume can be detached and reattached to a new EC2 instance if needed

---

## Why Ports 22 and 80 Are Opened in the Security Group

| Port | Protocol | Reason |
|------|----------|--------|
| 22   | TCP      | SSH access — allows the engineer to connect to the EC2 instance remotely to run commands, deploy updates, and troubleshoot |
| 80   | TCP      | HTTP access — allows users on the internet to reach the WordPress site served by the Apache web server inside the WordPress container |

Port 3306 (MySQL) is intentionally NOT opened to the internet. MySQL is only accessible internally between containers on the Docker bridge network, which reduces the attack surface.

---

## What Happens if the EC2 Instance Crashes

If the EC2 instance crashes or is terminated unexpectedly:

- The WordPress and MySQL Docker containers stop immediately
- Any in-flight database writes that had not been flushed to disk may be lost
- The EC2 instance's local storage (instance store) is lost if it was a terminated instance

However:
- The EBS volume is detached but **not deleted** — all MySQL data written to `/mnt/mysql-data` is preserved
- S3 backups remain fully intact and accessible

To recover, a new EC2 instance can be launched, the EBS volume reattached, the provisioning script re-run, and `docker-compose up -d` executed to restore the full stack.

---

## What Data Survives vs What is Lost

| Data | Survives Crash? | Reason |
|------|----------------|--------|
| MySQL database files | Yes | Stored on EBS volume |
| S3 backups | Yes | S3 is independent of EC2 |
| WordPress uploads/media | No (unless volume-mapped) | Stored inside the container by default |
| In-flight transactions | No | Not yet written to disk at time of crash |
| EC2 instance configuration | No | Must be re-provisioned using provision.sh |

To also persist WordPress uploads, a second EBS volume or EFS mount could be mapped to `/var/www/html/wp-content/uploads` in the docker-compose.yml.

---

## How the System Could Scale to Support 100x More Users

The current single-instance setup has limits. To handle 100x traffic:

1. **Horizontal scaling with a Load Balancer**
   - Run multiple EC2 instances behind an Application Load Balancer (ALB)
   - Each instance runs the WordPress container
   - The ALB distributes incoming requests across all instances

2. **Managed Database (Amazon RDS)**
   - Replace the MySQL container with Amazon RDS (MySQL or Aurora)
   - RDS supports read replicas to distribute read traffic
   - Removes the database from the application server entirely

3. **Shared File Storage (Amazon EFS)**
   - WordPress uploads must be shared across all instances
   - Mount Amazon EFS to `/var/www/html/wp-content/uploads` on each instance

4. **Caching Layer**
   - Add Amazon ElastiCache (Redis or Memcached) to cache database queries and WordPress object cache
   - Reduces load on the database significantly

5. **CDN (Amazon CloudFront)**
   - Serve static assets (images, CSS, JS) from CloudFront edge locations
   - Reduces load on the EC2 instances and improves global performance

6. **Auto Scaling Group**
   - Use an EC2 Auto Scaling Group to automatically add or remove instances based on CPU or request load

This evolution moves the architecture from a single Docker host to a fully managed, highly available cloud-native deployment.
