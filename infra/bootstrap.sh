#!/usr/bin/env bash
# One-time AWS setup. Review before running; needs aws, eksctl, kubectl, helm and admin-level credentials.
# Usage: ./infra/bootstrap.sh   (override the repo with GITHUB_REPO=org/repo)
set -euo pipefail

GITHUB_REPO="${GITHUB_REPO:-suhailkkd/eks-node-react}"
REGION="${AWS_REGION:-us-east-1}"
CLUSTER="${CLUSTER_NAME:-myapp-cluster}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
ROLE_NAME="github-actions-myapp-deploy"
HERE="$(cd "$(dirname "$0")" && pwd)"

echo "==> ECR repositories"
for repo in myapp/backend myapp/frontend; do
  aws ecr describe-repositories --repository-names "$repo" --region "$REGION" >/dev/null 2>&1 \
    || aws ecr create-repository --repository-name "$repo" --region "$REGION" \
         --image-scanning-configuration scanOnPush=true >/dev/null
done

echo "==> EKS cluster (skips if it exists)"
if ! aws eks describe-cluster --name "$CLUSTER" --region "$REGION" >/dev/null 2>&1; then
  eksctl create cluster -f "$HERE/eksctl-cluster.yaml"
fi

echo "==> GitHub OIDC provider (skips if it exists)"
OIDC_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$OIDC_ARN" >/dev/null 2>&1 \
  || aws iam create-open-id-connect-provider \
       --url https://token.actions.githubusercontent.com \
       --client-id-list sts.amazonaws.com \
       --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1

echo "==> Deploy role for GitHub Actions"
TMP="$(mktemp -d)"
sed -e "s/<ACCOUNT_ID>/$ACCOUNT_ID/g" -e "s#<GITHUB_ORG>/<GITHUB_REPO>#$GITHUB_REPO#g" \
  "$HERE/github-oidc-trust-policy.json" > "$TMP/trust.json"
sed -e "s/<ACCOUNT_ID>/$ACCOUNT_ID/g" -e "s/<REGION>/$REGION/g" \
  "$HERE/github-deploy-policy.json" > "$TMP/policy.json"
aws iam get-role --role-name "$ROLE_NAME" >/dev/null 2>&1 \
  || aws iam create-role --role-name "$ROLE_NAME" --assume-role-policy-document "file://$TMP/trust.json" >/dev/null
aws iam put-role-policy --role-name "$ROLE_NAME" --policy-name deploy --policy-document "file://$TMP/policy.json"

echo "==> Grant the role access to the cluster (EKS access entry, namespace-scoped admin)"
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}"
aws eks create-access-entry --cluster-name "$CLUSTER" --region "$REGION" --principal-arn "$ROLE_ARN" >/dev/null 2>&1 || true
aws eks associate-access-policy --cluster-name "$CLUSTER" --region "$REGION" --principal-arn "$ROLE_ARN" \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster >/dev/null

echo "==> AWS Load Balancer Controller (needed for the ALB Ingress)"
eksctl utils associate-iam-oidc-provider --cluster "$CLUSTER" --region "$REGION" --approve
curl -fsSL -o "$TMP/lbc-policy.json" \
  https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/main/docs/install/iam_policy.json
aws iam create-policy --policy-name AWSLoadBalancerControllerIAMPolicy \
  --policy-document "file://$TMP/lbc-policy.json" >/dev/null 2>&1 || true
eksctl create iamserviceaccount --cluster "$CLUSTER" --region "$REGION" \
  --namespace kube-system --name aws-load-balancer-controller \
  --attach-policy-arn "arn:aws:iam::${ACCOUNT_ID}:policy/AWSLoadBalancerControllerIAMPolicy" \
  --override-existing-serviceaccounts --approve
helm repo add eks https://aws.github.io/eks-charts >/dev/null
helm repo update >/dev/null
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system --set clusterName="$CLUSTER" \
  --set serviceAccount.create=false --set serviceAccount.name=aws-load-balancer-controller

echo
echo "Done. Add these GitHub repository variables/secrets:"
echo "  AWS_ROLE_ARN = $ROLE_ARN   (repo secret)"
echo "  AWS_REGION   = $REGION     (repo variable)"
echo "  EKS_CLUSTER  = $CLUSTER    (repo variable)"
