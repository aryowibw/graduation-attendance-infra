# 🎓 Graduation Attendance System — Hybrid Cloud DevOps Infrastructure

![Terraform](https://img.shields.io/badge/IaC-Terraform-623CE4?logo=terraform&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Orchestration-AWS_EKS-326CE5?logo=kubernetes&logoColor=white)
![Docker](https://img.shields.io/badge/Container-Docker-2496ED?logo=docker&logoColor=white)
![Security](https://img.shields.io/badge/Security-Trivy-1904DA?logo=aquasecurity&logoColor=white)
![Laravel](https://img.shields.io/badge/Target_App-Laravel_13-FF2D20?logo=laravel&logoColor=white)

A production-grade, cloud-agnostic DevOps and Infrastructure-as-Code (IaC) blueprint designed for a **Real-Time Graduation Attendance System (Laravel 13)**. 

This repository demonstrates how to architect, containerize, secure, and deploy a high-concurrency event application capable of handling **pre-event bulk QR email blasting** and **event-day real-time WebSocket check-in monitoring** across two distinct infrastructure targets: **AWS EKS (Enterprise Auto-Scaling)** and **Biznet Gio NEO VPS (Cost-Optimized Local Cloud)**.

---

## 📋 Table of Contents
- [Problem Statement & Workload Characteristics](#-problem-statement--workload-characteristics)
- [System Architecture & CI/CD Flow](#-system-architecture--cicd-flow)
- [Key Engineering Decisions & Trade-offs](#-key-engineering-decisions--trade-offs)
- [Tech Stack](#-tech-stack)
- [Repository Structure](#-repository-structure)
- [Quick Start & Deployment Guide](#-quick-start--deployment-guide)
- [Security & DevSecOps Practices](#-security--devsecops-practices)

---

## 🎯 Problem Statement & Workload Characteristics

A graduation attendance system exhibits two drastically different traffic patterns that require specialized infrastructure design:
1. **Pre-Event Phase (I/O & Queue Heavy):** Bulk generation and SMTP/API blasting of thousands of personalized QR code invitations. If unisolated, email workers can exhaust memory and block web requests.
2. **Event-Day Phase (Burst Traffic & Real-Time Low Latency):** Thousands of attendees scanning QR codes simultaneously at check-in counters, requiring sub-second API responses and persistent WebSocket connections (via **Laravel Reverb**) to update the admin monitoring dashboard in real time.

---

## 🏗 System Architecture & CI/CD Flow

```mermaid
flowchart TB
    subgraph DevSecOps["1. CI/CD & DevSecOps Pipeline (GitHub Actions)"]
        Git[Git Push to Main] --> Build[Build Multi-Stage Docker Image]
        Build --> Trivy{Trivy Security Scan}
        Trivy -- Critical Vuln Found --> Fail[Block Pipeline]
        Trivy -- Passed --> GHCR[(GitHub Container Registry)]
    end

    subgraph CloudInfra["2. Hybrid Deployment Targets (Terraform IaC)"]
        GHCR -.-> EKS[AWS EKS Cluster - ap-southeast-3 Jakarta]
        GHCR -.-> VPS[Biznet Gio NEO VPS - Docker Compose]
    end

    subgraph AppRuntime["3. Production Runtime Architecture (Laravel 13)"]
        UserScanner[Check-in Scanner App] -- HTTPS POST --> Nginx[Nginx Reverse Proxy]
        AdminDash[Admin Realtime Monitor] <-- WSS WebSocket --> Nginx

        Nginx -- HTTP /api --> WebApp[Laravel 13 Web Container]
        Nginx -- WS /app --> Reverb[Laravel Reverb Server]

        WebApp -- Push Check-in Job --> Redis[(Redis Queue & Pub/Sub)]
        WebApp -- Push Email Job --> Redis

        Redis -- High Priority --> WorkerCheckin[Worker: Check-in Processor]
        Redis -- Low Priority --> WorkerEmail[Worker: QR Email Blasting]

        WorkerCheckin -- Broadcast Event --> Reverb
        WorkerCheckin -- Write Attendance --> DB[(MySQL 8.4 Database)]
        WorkerEmail -- Send SMTP/SES --> EmailService[External Email Provider]
    end

    EKS --- AppRuntime
    VPS --- AppRuntime
```

---

## ⚖️ Key Engineering Decisions & Trade-offs

| Decision Area | Chosen Approach | Trade-offs & Justification |
| :--- | :--- | :--- |
| **Hybrid Cloud Strategy** | **AWS EKS** + **Biznet Gio VPS** (OpenStack) | **Trade-off:** Maintaining two IaC modules adds slight operational overhead.<br>**Justification:** Enables cost-efficiency for smaller university events using local Indonesian VPS (`<15ms` latency, predictable billing) while providing seamless horizontal auto-scaling on AWS EKS (`ap-southeast-3`) for massive graduation ceremonies. |
| **Container Packaging** | **Single Immutable Image** with Role-Based Entrypoint | **Trade-off:** Slightly larger image size compared to separate micro-images.<br>**Justification:** Guarantees 100% environment parity across Web, Reverb WebSocket, Scheduler, and Queue Workers. Reduces CI build times and simplifies image vulnerability scanning. |
| **Queue Isolation** | Separate `emails` & `high/checkin` Workers | **Trade-off:** Higher baseline RAM allocation for separate worker processes.<br>**Justification:** Prevents heavy pre-event email blasting jobs from starving CPU/memory needed by real-time QR check-in validation during peak arrival hours. |
| **WebSocket Routing** | Nginx Reverse Proxy with Path-Based Upgrade (`/app`) | **Trade-off:** Requires careful tuning of `proxy_read_timeout` (set to `600s`).<br>**Justification:** Allows HTTP API traffic and persistent WebSocket connections to share a single domain and SSL certificate cleanly without port conflicts. |

---

## 🛠 Tech Stack

* **Application Runtime:** Laravel 13, PHP 8.4-FPM (Alpine), Nginx, Laravel Reverb (WebSockets)
* **Data & Queue Broker:** MySQL 8.4 LTS, Redis 7.4 (Queue & Reverb Pub/Sub)
* **Containerization:** Docker (Multi-stage builds), Docker Compose v2
* **Orchestration:** Kubernetes (AWS EKS v1.31) with Horizontal Pod Autoscaler (HPA)
* **Infrastructure as Code:** Terraform (AWS Provider & OpenStack Provider for Biznet Gio NEO)
* **CI/CD & DevSecOps:** GitHub Actions, GitHub Container Registry (GHCR), Aqua Trivy

---

## 📂 Repository Structure

```text
graduation-attendance-infra/
├── .github/workflows/       # Automated CI build/scan & multi-target CD pipelines
├── docker/
│   ├── Dockerfile           # Multi-stage build (Node Vite + Composer + PHP 8.4 Alpine)
│   ├── entrypoint.sh        # Dynamic role switcher (app, worker-email, worker-checkin, reverb)
│   ├── nginx/default.conf   # HTTP & WebSocket reverse proxy configuration
│   └── php/php.ini          # Production OPcache & memory tuning
├── terraform/
│   ├── aws-eks/             # VPC, Subnets, NAT Gateway, and EKS Cluster provisioning
│   └── biznet-gio-vps/      # OpenStack compute instance & security group provisioning
├── k8s/base/                # Kubernetes Deployments, Services, Ingress, and HPA manifests
└── deploy-vps/              # Production Docker Compose stack for single-node VPS deployment
```

---

## 🚀 Quick Start & Deployment Guide

### Option A: Provision & Deploy to Biznet Gio VPS (Docker Compose)
1. **Provision Infrastructure via Terraform:**
   ```bash
   cd terraform/biznet-gio-vps
   export OS_USERNAME="your-neo-username"
   export OS_PASSWORD="your-neo-password"
   terraform init && terraform apply
   ```
2. **Configure Environment & Start Stack on VPS:**
   ```bash
   ssh ubuntu@<VPS_PUBLIC_IP>
   git clone https://github.com /opt/graduation-app
   cd /opt/graduation-app/deploy-vps
   cp .env.example .env.production # Update DB, Redis, and Reverb credentials
   docker compose -f docker-compose.prod.yml up -d
   ```

### Option B: Provision & Deploy to AWS EKS (Kubernetes)
1. **Provision VPC & EKS Cluster (Jakarta Region):**
   ```bash
   cd terraform/aws-eks
   terraform init && terraform apply
   aws eks update-kubeconfig --name graduation-eks-cluster --region ap-southeast-3
   ```
2. **Deploy Workloads & Enable Auto-Scaling:**
   ```bash
   kubectl create secret generic laravel-env-secret --from-env-file=deploy-vps/.env.production
   kubectl apply -f k8s/base/
   ```
3. **Manual Scale-Up Example (Pre-Event Email Blasting):**
   ```bash
   kubectl scale deployment/laravel-worker-email --replicas=10
   ```

---

## 🔒 Security & DevSecOps Practices

* **Non-Root Container Execution:** The production runtime container drops root privileges and executes strictly as `www-data` to mitigate container breakout risks.
* **Automated Vulnerability Gatekeeping:** Every commit triggers **Trivy** in GitHub Actions to scan OS packages and dependencies. Any `CRITICAL` CVE automatically fails the build before pushing to GHCR.
* **Network Segmentation (AWS):** EKS worker nodes are isolated inside private subnets behind a NAT Gateway, exposing only the Application Load Balancer / Ingress Controller to public traffic.
* **Secret Management:** Zero hardcoded credentials in Git; environment secrets are injected dynamically via GitHub Secrets, Kubernetes `Secret` objects, or host-level `.env.production` files.
