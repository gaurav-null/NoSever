<div align="center">

#  NoSever — StudySync on AWS

**A fully serverless deployment of StudySync using Infrastructure as Code (IaC) with Terraform on AWS.**

[![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-232F3E?style=for-the-badge&logo=amazonaws&logoColor=white)](https://aws.amazon.com/)
[![JavaScript](https://img.shields.io/badge/JavaScript-F7DF1E?style=for-the-badge&logo=javascript&logoColor=black)](https://developer.mozilla.org/en-US/docs/Web/JavaScript)
[![HCL](https://img.shields.io/badge/HCL-5C4EE5?style=for-the-badge&logo=hashicorp&logoColor=white)](https://developer.hashicorp.com/terraform/language)
[![Shell](https://img.shields.io/badge/Shell-121011?style=for-the-badge&logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)

> No servers. No containers. Just cloud-native infrastructure, defined as code.

</div>

---

##  Table of Contents

- [Overview](#-overview)
- [Project Structure](#-project-structure)
- [Tech Stack](#-tech-stack)
- [AWS Architecture](#-aws-architecture)
- [Prerequisites](#-prerequisites)
- [Getting Started](#-getting-started)
- [Terraform Workflow](#-terraform-workflow)
- [Tear Down](#-tear-down)

---

##  Overview

**NoSever** is a serverless deployment project that takes **StudySync** — a JavaScript-based web application — and provisions its entire AWS infrastructure using **Terraform**. There are no EC2 instances, no manually configured services, and no servers to manage. Everything from hosting to compute is defined declaratively and reproducible in a single command.

This project is split into two parts:

| Folder | Purpose |
|---|---|
| `studysync/` | The StudySync web application (JavaScript, CSS, HTML) |
| `studysync-terraform/` | Terraform IaC configuration to deploy it on AWS |

---

##  Project Structure

```
NoSever/
├── studysync/               # StudySync frontend application
│   ├── src/                 # JavaScript source files
│   ├── *.css                # Stylesheets
│   └── *.html               # HTML entry point(s)
│
├── studysync-terraform/     # Terraform infrastructure code
│   ├── main.tf              # Core resource definitions
│   ├── variables.tf         # Input variable declarations
│   ├── outputs.tf           # Output values (e.g. deployed URL)
│   ├── providers.tf         # AWS provider configuration
│   └── *.sh                 # Helper shell scripts
│
└── README.md
```

---

##  Tech Stack

| Layer | Technology |
|---|---|
| **Infrastructure as Code** | Terraform (HCL) |
| **Cloud Provider** | Amazon Web Services (AWS) |
| **Application** | JavaScript, CSS, HTML |
| **Scripting** | Bash / Shell |

---

## ☁️ AWS Architecture

This project provisions a fully serverless architecture on AWS:

```
User
 │
 ▼
Amazon CloudFront (CDN)
 │
 ▼
Amazon S3 (Static Website Hosting)
 │
 └── StudySync App (HTML / CSS / JS)
```

All infrastructure is version-controlled, repeatable, and torn down with a single command — no AWS Console clicks required.

---

##  Prerequisites

Before you begin, make sure you have the following installed and configured:

- [Terraform](https://developer.hashicorp.com/terraform/downloads) `>= 1.0`
- [AWS CLI](https://aws.amazon.com/cli/) configured with appropriate credentials
- An AWS account with permissions to create S3 buckets, CloudFront distributions, and related resources

**Configure your AWS credentials:**
```bash
aws configure
```

---

##  Getting Started

**1. Clone the repository**
```bash
git clone https://github.com/gaurav-null/NoSever.git
cd NoSever/studysync-terraform
```

**2. Initialize Terraform**

Downloads the required AWS provider plugins.
```bash
terraform init
```

**3. Preview the infrastructure plan**

See exactly what resources will be created before applying anything.
```bash
terraform plan
```

**4. Apply the infrastructure**

Provisions all AWS resources and deploys the StudySync app.
```bash
terraform apply
```

Type `yes` when prompted to confirm. Once complete, Terraform will output the deployed URL of the application.

---

##  Terraform Workflow

```
terraform init       # Initialize providers & modules
     │
     ▼
terraform plan       # Preview what will be created/changed
     │
     ▼
terraform apply      # Provision the infrastructure on AWS
     │
     ▼
  App is live ✅
```

---

##  Tear Down

To destroy all provisioned AWS resources and avoid incurring charges:

```bash
terraform destroy
```

Type `yes` when prompted. All resources created by Terraform will be cleanly removed.

---

<div align="center">


</div>
