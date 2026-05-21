# GitLab Metrics Pipeline — Prometheus to Azure Monitor

## Overview
End-to-end observability pipeline that scrapes Prometheus metrics from a self-hosted GitLab instance and forwards them to Azure Monitor Workspace for PromQL-based querying and dashboarding.

## Architecture
GitLab Exporters (12x) → Telegraf → Azure Monitor Workspace → PromQL queries in Azure portal
## Components

### Metrics Sources
GitLab exposes metrics via multiple exporters running locally:

| Exporter | Port | What it monitors |
|---|---|---|
| Node Exporter | 9100 | CPU, memory, disk, swap |
| PostgreSQL Exporter | 9187 | Database metrics |
| Redis Exporter | 9121 | Cache metrics |
| GitLab Exporter | 9229 | GitLab internals |
| Sidekiq | 9168/sidekiq | Background jobs |
| Gitaly | 9236 | Git RPC service |
| Workhorse | 8080, 8082 | HTTP gateway |
| Puma | 8060 | App server |
| Ruby/Rails | 9168/ruby | Application metrics |
| Database | 9168/database | DB query metrics |
| Prometheus | 9090 | Prometheus internals |

### Telegraf
Scrapes all exporters every 60 seconds and forwards metrics to Azure Monitor Workspace via Prometheus remote_write protocol. Authenticates using Azure AD Service Principal with Bearer token.

### Azure Monitor Workspace
Managed Prometheus-compatible backend. Stores metrics and serves PromQL queries. Created with an auto-generated Data Collection Rule (DCR) for ingestion.

### Authentication
Uses Azure AD Service Principal with `Monitoring Metrics Publisher` role assigned on both the Resource Group and the Data Collection Rule.

## Setup

### Prerequisites
- Self-hosted GitLab CE instance
- Azure subscription
- Azure CLI installed

### Step 1 — Azure Setup
```bash
# Login
az login

# Create resource group
az group create --name gitlab-monitoring-rg --location centralindia

# Create Azure Monitor Workspace (via portal)
# Portal → Azure Monitor Workspaces → Create
# Note down the metrics ingestion endpoint URL
```

### Step 2 — Service Principal
```bash
az ad sp create-for-rbac \
  --name "telegraf-gitlab" \
  --role "Monitoring Metrics Publisher" \
  --scopes /subscriptions/<SUBSCRIPTION_ID>/resourceGroups/gitlab-monitoring-rg
```

Then assign `Monitoring Metrics Publisher` role on the DCR too:
- Portal → Data Collection Rules → IAM → Add role assignment → telegraf-gitlab

### Step 3 — Install Telegraf
```bash
curl -s https://repos.influxdata.com/influxdata-archive.key | gpg --dearmor | sudo tee /etc/apt/trusted.gpg.d/influxdata-archive.gpg > /dev/null
echo 'deb [signed-by=/etc/apt/trusted.gpg.d/influxdata-archive.gpg] https://repos.influxdata.com/debian stable main' | sudo tee /etc/apt/sources.list.d/influxdata.list
sudo apt update && sudo apt install telegraf -y
```

### Step 4 — Configure
```bash
sudo cp telegraf.conf /etc/telegraf/telegraf.conf
# Edit and replace <YOUR_DCR_INGESTION_URL> with your actual endpoint
```

### Step 5 — Run
```bash
# Fill in your credentials in run-telegraf-git.sh first
chmod +x run-telegraf-git.sh
./run-telegraf-git.sh
```

## Key Concepts Learned
- **DCR (Data Collection Rule)** — rulebook that defines what data to accept and where to store it
- **DCE (Data Collection Endpoint)** — the ingestion URL where Telegraf pushes data
- **Service Principal** — Azure AD identity for applications, used when Managed Identity is unavailable
- **Managed Identity** — passwordless Azure-native auth, only available on Azure resources
- **Prometheus remote_write** — standard protocol for pushing metrics to remote storage backends

## Notes
- Token expires every 60 minutes — production use needs a token refresh mechanism
- Tested on WSL2 (Ubuntu) with GitLab CE
- AMA (Azure Monitor Agent) not used as it requires Azure Arc on non-Azure machines
