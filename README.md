# GCP Compute Engine Load Balancing — Declarative Terraform IaC (GSP313)

A modular, reusable **Terraform** implementation of Google Cloud's **Implement Load Balancing on Compute Engine: Challenge Lab (GSP313)**. This repository provisions and contrasts both major external Compute Engine load balancing architectures side by side in a single VPC:

1. **Regional Layer 4 External Passthrough Network Load Balancer** (`modules/network_lb`) — distributes raw TCP:80 traffic across three standalone Debian 12 Apache VMs (`web1`, `web2`, `web3`) using a Target Pool (`www-pool`) and a regional static external IP (`network-lb-ip-1`).
2. **Global Layer 7 External HTTP Application Load Balancer** (`modules/http_lb`) — terminates HTTP at Google Front End (GFE) edge proxies (`http-lb-proxy`), routes through a URL Map (`web-map-http`) and Backend Service (`web-backend-service`), and serves traffic from a Managed Instance Group (`lb-backend-group`) protected by strict Google health-check/proxy firewall rules (`fw-allow-health-check`).

> **Tech Stack:** Terraform (`>= 1.6`), Google Cloud Provider (`~> 6.0`), Compute Engine (`e2-small`, `e2-medium`, `debian-12`), Apache2, VPC Firewall Rules, Target Pools, Managed Instance Groups (MIG), Global HTTP Load Balancing.

---

## Animated Network & Packet Flow

![Animated Network & Packet Flow](docs/packet-flow.svg)

> **Raster `.gif` Export:** Need a portable `.gif` for slide decks or LinkedIn posts? Run `python3 scripts/generate_packet_flow_gif.py` (requires `pillow`) to generate `docs/packet-flow.gif`.

---

## Architecture Overview

### Topology Diagram

```mermaid
flowchart TB
    Client(["🌐 Internet Clients"])
    Prober(["🩺 Google Health Checkers<br/>130.211.0.0/22 · 35.191.0.0/16"])

    subgraph GCP["☁️ Google Cloud Project — default VPC"]
        subgraph L4["⚡ Task 1 & 2: Regional L4 Passthrough Network Load Balancer (us-west1)"]
            NLB_IP["Static Regional IP<br/>network-lb-ip-1"]
            NLB_FR["Forwarding Rule<br/>www-rule :80/TCP"]
            NLB_TP["Target Pool<br/>www-pool"]
            NLB_HC["Legacy HTTP Health Check<br/>basic-check :80"]
            NLB_FW["Firewall Rule<br/>www-firewall-network-lb<br/>allow tcp:80 → network-lb-tag"]
            subgraph NLB_VMS["Compute Engine VMs (us-west1-b · e2-small · debian-12)"]
                W1["web1<br/>Apache :80"]
                W2["web2<br/>Apache :80"]
                W3["web3<br/>Apache :80"]
            end
        end

        subgraph L7["🌍 Task 3: Global L7 External HTTP Application Load Balancer"]
            GLB_IP["Static Global IPv4<br/>lb-ipv4-1"]
            GLB_FR["Global Forwarding Rule<br/>http-content-rule :80"]
            GLB_PX["Target HTTP Proxy<br/>http-lb-proxy"]
            GLB_UM["URL Map<br/>web-map-http"]
            GLB_BS["Backend Service<br/>web-backend-service<br/>named port: http (80)"]
            GLB_HC["Global Health Check<br/>http-basic-check :80"]
            GLB_FW["Firewall Rule<br/>fw-allow-health-check<br/>130.211.0.0/22, 35.191.0.0/16 → allow-health-check"]
            subgraph MIG["Managed Instance Group: lb-backend-group (us-west1-b · e2-medium)"]
                TPL["Instance Template<br/>lb-backend-template"]
                M1["lb-backend-group-xxxx<br/>Apache :80"]
                M2["lb-backend-group-yyyy<br/>Apache :80"]
            end
        end
    end

    Client -->|"Direct L4 TCP:80<br/>(Client IP preserved)"| NLB_IP
    NLB_IP --> NLB_FR --> NLB_TP
    NLB_HC -.->|"HTTP probe :80"| NLB_TP
    NLB_TP --> NLB_FW
    NLB_FW --> W1 & W2 & W3

    Client -->|"L7 HTTP:80<br/>(Terminated at GFE)"| GLB_IP
    GLB_IP --> GLB_FR --> GLB_PX --> GLB_UM --> GLB_BS
    GLB_HC -.->|"Health status"| GLB_BS
    Prober -.->|"GFE Proxy & Probes"| GLB_FW
    GLB_BS --> GLB_FW
    GLB_FW --> M1 & M2
    TPL -.->|"Provisions"| M1 & M2

    classDef client fill:#1e293b,stroke:#38bdf8,stroke-width:2px,color:#f8fafc
    classDef probe fill:#2e1065,stroke:#c084fc,stroke-width:2px,color:#f3e8ff
    classDef l4node fill:#0c4a6e,stroke:#38bdf8,stroke-width:1.5px,color:#e0f2fe
    classDef l7node fill:#064e3b,stroke:#34d399,stroke-width:1.5px,color:#d1fae5
    classDef fw fill:#7c2d12,stroke:#fb923c,stroke-width:1.5px,color:#ffedd5
    classDef vm fill:#1e1b4b,stroke:#818cf8,stroke-width:1.5px,color:#e0e7ff
    classDef tpl fill:#312e81,stroke:#a5b4fc,stroke-dasharray:4 4,color:#e0e7ff

    class Client client
    class Prober probe
    class NLB_IP,NLB_FR,NLB_TP,NLB_HC l4node
    class GLB_IP,GLB_FR,GLB_PX,GLB_UM,GLB_BS,GLB_HC l7node
    class NLB_FW,GLB_FW fw
    class W1,W2,W3,M1,M2 vm
    class TPL tpl
```

### Request Lifecycle: L4 Passthrough vs. L7 Proxy

```mermaid
sequenceDiagram
    autonumber
    participant C as 🌐 Client
    participant NLB as ⚡ L4 Network LB<br/>(Maglev / Andromeda)
    participant W as 🖥️ web1..3<br/>(Target Pool)
    participant GFE as 🌍 L7 HTTP LB<br/>(Global Front End)
    participant MIG as 🖥️ lb-backend-group<br/>(Managed Instance Group)

    rect rgba(56, 189, 248, 0.12)
        note over C,W: Path A — Regional L4 Passthrough Network Load Balancer (Tasks 1 & 2)
        C->>NLB: TCP SYN to network-lb-ip-1:80
        NLB->>W: Passthrough packet (Dst IP = network-lb-ip-1, Src IP = Client)
        W-->>C: Direct Server Return (DSR) / TCP response via Andromeda
    end

    rect rgba(52, 211, 153, 0.12)
        note over C,MIG: Path B — Global L7 Proxy HTTP Load Balancer (Task 3)
        C->>GFE: HTTP GET http://lb-ipv4-1/ (TCP terminated at edge)
        GFE->>GFE: Target HTTP Proxy → URL Map (web-map-http) → Backend Service
        GFE->>MIG: New backend HTTP request (Src IP in 130.211.0.0/22 or 35.191.0.0/16)
        MIG-->>GFE: 200 OK ("Page served from: lb-backend-group-xxxx")
        GFE-->>C: 200 OK HTTP response over edge TCP connection
    end
```

---

## Repository Structure

```text
gcp-compute-load-balancing-iac/
├── .gitignore                          # Excludes Terraform state, real .tfvars, keys, and OS/IDE noise
├── README.md                           # Architecture diagrams, deep-dive analysis, usage, and I/O reference
├── main.tf                             # Root orchestration: Compute API enablement + data sources + module calls
├── outputs.tf                          # Root outputs exposing L4/L7 IPs, URLs, and MIG self-link
├── providers.tf                        # Google provider configuration bound to parameterized project/region/zone
├── terraform.tfvars.example            # Safe template for local deployment variables
├── variables.tf                        # Validated root input variables with GSP313-aligned defaults
├── versions.tf                         # Terraform and hashicorp/google provider version constraints
├── docs/
│   ├── packet-flow.svg                 # Zero-dependency GitHub-native animated SMIL/CSS packet-flow visual
│   └── packet-flow.gif                 # Animated multi-frame raster GIF (auto-built via Pillow script)
├── examples/
│   └── basic/
│       └── main.tf                     # Minimal consumer example calling the root module
├── modules/
│   ├── http_lb/                        # Task 3: Global L7 External HTTP Load Balancer & MIG module
│   │   ├── main.tf                     # Firewall, template, MIG, global IP, HC, backend svc, URL map, proxy, rule
│   │   ├── outputs.tf                  # Global IPv4 address, MIG group self-link, URL map self-link
│   │   └── variables.tf                # Parameterized L7 configuration variables
│   └── network_lb/                     # Tasks 1 & 2: Regional L4 Passthrough Network Load Balancer module
│       ├── main.tf                     # Firewall, web1..3 VMs, regional IP, legacy HC, target pool, forwarding rule
│       ├── outputs.tf                  # Regional static IP, target pool self-link, per-VM external IPs
│       └── variables.tf                # Parameterized L4 configuration variables
└── scripts/
    ├── generate_packet_flow_gif.py     # Pillow script generating the 72-frame docs/packet-flow.gif animation
    └── verify_load_balancers.sh        # Non-declarative runtime curl verification script for both LBs
```

---

## What Really Happens Under the Hood

1. **API Activation & Dependency Graph:**
   Before querying the `default` VPC network or `debian-12` OS image, Terraform enables `compute.googleapis.com` via `google_project_service.compute_api`. Explicit `depends_on` edges prevent race conditions in fresh GCP projects where Compute Engine API calls would otherwise fail with `403 Service Not Enabled`.
2. **L4 Passthrough Mechanics (Maglev + Andromeda):**
   `www-rule` does **not** terminate TCP connections. Google's Maglev distributed load balancers hash packet 5-tuples to select a healthy backend in `www-pool` and forward the original IP packet with the **client's source IP intact** and the load balancer VIP (`network-lb-ip-1`) as the destination IP. The Compute Engine guest OS receives the VIP via a local route programmed by Google's Andromeda SDN and replies directly to the client. Consequently, `www-firewall-network-lb` must permit `0.0.0.0/0` (or the intended client CIDRs) on TCP:80.
3. **L7 Proxy Mechanics (Google Front Ends):**
   `http-content-rule` advertises the global Anycast IP `lb-ipv4-1` from Google edge PoPs worldwide. Client TCP/HTTP connections terminate at the nearest GFE, which evaluates `web-map-http` and opens a **new** backend connection from Google's proxy/prober IP blocks (`130.211.0.0/22` and `35.191.0.0/16`) to the MIG instances on the `http` named port (`80`). Because traffic originates from GFE proxies rather than clients directly, `fw-allow-health-check` safely restricts ingress solely to those two Google ranges—blocking arbitrary direct internet traffic to port 80 on MIG instances.
4. **Named Port Mapping:**
   The Backend Service (`web-backend-service`) does not bind to a raw port number; it targets `port_name = "http"`. The Managed Instance Group (`lb-backend-group`) declares `named_port { name = "http", port = 80 }`, decoupling backend service definitions from instance-level listening ports.

---

## Core Challenges & Pitfalls (Lessons Learned)

| Challenge / Pitfall | Root Cause | How This Module Solves It |
| --- | --- | --- |
| **Target Pool Health Check Mismatch** | Target Pool-based External Network LBs reject modern regional/global `google_compute_health_check` resources and strictly require legacy HTTP health checks. | `modules/network_lb` explicitly provisions `google_compute_http_health_check` (`basic-check`) and binds its name to `www-pool`. |
| **GFE Propagation Delay (502 / Connection Refused)** | Global HTTP Load Balancer programming across edge PoPs + VM Apache startup scripts typically take **3–5 minutes** after `terraform apply` completes. | Runtime `curl` validation is cleanly separated into `scripts/verify_load_balancers.sh` instead of fragile Terraform `local-exec` provisioners. |
| **Firewall Source-Range Confusion** | Opening `fw-allow-health-check` to `0.0.0.0/0` weakens defense-in-depth, while omitting `130.211.0.0/22` and `35.191.0.0/16` causes perpetual `UNHEALTHY` backends and HTTP 502s. | `modules/http_lb` defaults `health_check_source_ranges` strictly to Google's documented GFE & health prober CIDRs. |
| **Instance Template Immutability** | Compute Engine instance templates are immutable; changing the startup script or machine type on an exact-named template (`lb-backend-template`) fails while referenced by a MIG. | Uses the exact GSP313 name (`lb-backend-template`) by default. For production zero-downtime rotations, switch `name` to `name_prefix = "lb-backend-template-"` and add `lifecycle { create_before_destroy = true }`. |
| **Bash Variable Interpolation Inside Terraform Heredocs** | `${vm_hostname}` inside a Terraform `<<-EOT` startup script gets interpreted by Terraform rather than Bash unless escaped. | Escaped as `$${vm_hostname}` so Terraform renders literal `${vm_hostname}` inside the VM's boot script. |

---

## Usage & Deployment

### Prerequisites

* [Terraform](https://developer.hashicorp.com/terraform/install) `>= 1.6.0`
* [Google Cloud SDK (`gcloud`)](https://cloud.google.com/sdk/docs/install)
* A GCP project with billing enabled and a `default` VPC network (or override `network_name`)
* IAM permissions to enable APIs and manage Compute Engine / VPC Firewall / Load Balancing resources (e.g., `roles/compute.admin` and `roles/serviceusage.serviceUsageAdmin`)

### 1. Authenticate & Configure Variables

```bash
gcloud auth application-default login
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and set your sandbox project_id
```

### 2. Provision Infrastructure

```bash
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

### 3. Verify Runtime Traffic Distribution

Wait 3–5 minutes for Apache startup scripts and Global HTTP LB edge propagation, then run:

```bash
chmod +x scripts/verify_load_balancers.sh
./scripts/verify_load_balancers.sh
```

Expected output:
* **Network LB (`network-lb-ip-1`):** Alternating responses across `<h3>Web Server: web1</h3>`, `web2`, and `web3`.
* **HTTP LB (`lb-ipv4-1`):** Responses showing MIG hostnames such as `Page served from: lb-backend-group-xxxx`.

### 4. Clean Up (Avoid Ongoing Charges)

```bash
terraform destroy
```

---

## Inputs Reference

| Name | Description | Type | Default | Required |
| --- | --- | --- | --- | :---: |
| `project_id` | Target Google Cloud Project ID | `string` | n/a | Yes |
| `region` | Primary GCP region for regional resources | `string` | `"us-west1"` | No |
| `zone` | Primary GCP zone for VMs and MIG | `string` | `"us-west1-b"` | No |
| `network_name` | VPC network name | `string` | `"default"` | No |
| `image_family` | Compute Engine OS image family | `string` | `"debian-12"` | No |
| `image_project` | GCP project hosting the OS image | `string` | `"debian-cloud"` | No |
| `nlb_instance_names` | Standalone VM names backing the Network LB | `list(string)` | `["web1", "web2", "web3"]` | No |
| `nlb_machine_type` | Machine type for standalone web VMs | `string` | `"e2-small"` | No |
| `nlb_target_tag` | Network tag for Network LB firewall rule | `string` | `"network-lb-tag"` | No |
| `nlb_allowed_source_ranges` | Allowed ingress CIDRs for Network LB port 80 | `list(string)` | `["0.0.0.0/0"]` | No |
| `http_lb_machine_type` | Machine type for MIG backend instances | `string` | `"e2-medium"` | No |
| `http_lb_target_tag` | Network tag for HTTP LB health-check firewall | `string` | `"allow-health-check"` | No |
| `http_lb_mig_target_size` | Desired instance count in `lb-backend-group` | `number` | `2` | No |
| `health_check_source_ranges` | Google Health Checker / GFE proxy CIDRs | `list(string)` | `["130.211.0.0/22", "35.191.0.0/16"]` | No |
| `labels` | Common labels applied to compute resources | `map(string)` | `{ managed_by = "terraform", scenario = "gsp313-load-balancing" }` | No |

## Outputs Reference

| Name | Description |
| --- | --- |
| `network_lb_ip` | Static regional external IPv4 address (`network-lb-ip-1`) |
| `network_lb_url` | Clickable HTTP URL for the Regional Network Load Balancer |
| `web_instance_external_ips` | Map of `web1`, `web2`, `web3` to their ephemeral external IPs |
| `http_lb_ip` | Static global external IPv4 address (`lb-ipv4-1`) |
| `http_lb_url` | Clickable HTTP URL for the Global External HTTP Load Balancer |
| `http_lb_mig_instance_group` | Self-link of the `lb-backend-group` Managed Instance Group |

---

## Security & Public Portfolio Hygiene

* **Never commit real credentials or state:** `.gitignore` blocks `terraform.tfvars`, `*.tfstate*`, `*.json` keys, and `.env` files.
* **Sanitize identifiers before pushing:** Ensure no personal GCP project IDs, temporary lab credentials, or internal URLs exist in your local overrides before running `git push`.
* **Production Hardening Next Steps:** In production, front the Global HTTP LB with **HTTPS (`google_compute_managed_ssl_certificate` + `google_compute_target_https_proxy`)**, attach **Cloud Armor** security policies, remove external IPs from backend VMs, and route outbound OS updates through **Cloud NAT**.
