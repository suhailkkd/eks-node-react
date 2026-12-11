# Node.js + React on AWS EKS via GitHub Actions

```
GitHub push to main
   └─ Actions: test → build 2 images → push to ECR → kubectl apply -k k8s → wait for rollout
                                                         │
                                         EKS cluster (namespace: myapp)
   Internet → ALB (Ingress) → frontend (nginx, React build) ── /api/* ──► backend (Express)
```

| Path | What |
|---|---|
| `backend/` | Express API (`/healthz`, `/api/hello`, `/api/info`), `node --test` tests, Dockerfile |
| `frontend/` | Vite + React app, nginx serves it and proxies `/api` to the `backend` Service |
| `k8s/` | Kustomize: namespace, 2 Deployments + Services, HPA, ALB Ingress |
| `infra/` | `eksctl` cluster config, GitHub OIDC IAM policies, `bootstrap.sh` |
| `.github/workflows/` | `ci.yml` (PRs), `deploy.yml` (push to `main`) |

## Run locally

```bash
docker compose up --build   # http://localhost:8080
```

Or without Docker: `cd backend && npm i && npm run dev`, then `cd frontend && npm i && npm run dev` (http://localhost:5173, `/api` is proxied to :3000).

## One-time AWS setup

Prereqs: `aws` (admin credentials), `eksctl`, `kubectl`, `helm`. Edit region/cluster name in `infra/eksctl-cluster.yaml` if needed.

```bash
./infra/bootstrap.sh   # defaults to suhailkkd/eks-node-react; override with GITHUB_REPO=org/repo
```

This creates: ECR repos `myapp/backend` and `myapp/frontend`, the EKS cluster (~15 min, costs money: EKS control plane + 2 × t3.medium + ALB), the GitHub OIDC provider, an IAM role GitHub Actions assumes (limited to `main` of your repo), an EKS access entry for that role, and the AWS Load Balancer Controller.

## GitHub configuration

Repo **Settings → Secrets and variables → Actions** (values are printed by the bootstrap script):

- Secret `AWS_ROLE_ARN`
- Variables `AWS_REGION`, `EKS_CLUSTER`

Push to `main` and the **Build and deploy to EKS** workflow runs. Find the URL with:

```bash
kubectl -n myapp get ingress app
```

## Notes / next steps

- HTTPS: request an ACM cert and uncomment the annotations in `k8s/ingress.yaml`.
- Images are tagged with the commit SHA; roll back with `kubectl -n myapp rollout undo deployment/backend`.
- The HPA needs metrics-server (`kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml`); the Deployments work without it.
- The deploy role has cluster-admin via EKS access policy for simplicity; scope it to the `myapp` namespace for production.
