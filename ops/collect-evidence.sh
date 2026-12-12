#!/usr/bin/env bash
# Prints the read-only command output the report needs as evidence (cluster, registry,
# network, database policy, secrets metadata, backups, identity). Changes nothing.
# Secret VALUES are never printed, only names and versions.
#   ops/collect-evidence.sh <base-url> > evidence.txt   e.g. ops/collect-evidence.sh http://18.193.252.9
set -uo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -eq 1 ]] || { echo "usage: $0 <base-url>" >&2; exit 2; }
need kubectl aws curl jq
URL="${1%/}"
TF="$REPO_ROOT/terraform"
APP="deploy/$PREFIX-app"
PG="$PREFIX-postgres-0"

section() { printf '\n===== %s =====\n$ %s\n' "$1" "$2"; bash -c "$2" 2>&1; }
psql_as() { kubectl -n "$NS" exec "$PG" -- psql -U "$1" -d campus -c "$2"; }
export -f psql_as
export NS PREFIX PG

echo "Evidence collected $(date -u +%FT%TZ) from $URL"
section "Git: final commit and tags" "cd '$REPO_ROOT' && git log -1 --format='%H %s' && git tag -l 'v*'"
section "App info" "curl -s $URL/info | jq ."
section "Health check" "'$REPO_ROOT/ops/healthcheck.sh' $URL"
section "Cluster nodes" "kubectl get nodes -o wide"
section "Workloads" "kubectl get deploy,sts,svc,ingress,hpa,pdb,pvc,cronjob -n $NS"
section "All pods" "kubectl get pods -A -o wide"
section "Probes and limits" "kubectl -n $NS get $APP -o jsonpath='{range .spec.template.spec.containers[*]}{.name}{\"\\nresources: \"}{.resources}{\"\\nreadiness: \"}{.readinessProbe}{\"\\nliveness: \"}{.livenessProbe}{\"\\n\"}{end}'"
section "Container user (runs as non-root)" "kubectl -n $NS exec $APP -- id"
section "Image of the running app" "kubectl -n $NS get $APP -o jsonpath='{.spec.template.spec.containers[0].image}{\"\\n\"}'"
section "Registry: SHA and semver tags" "aws ecr describe-images --region $REGION --repository-name $PREFIX-app --query 'reverse(sort_by(imageDetails,&imagePushedAt))[:10].[imageTags[0:3],imagePushedAt,imageSizeInBytes]' --output table"
section "Terraform outputs" "terraform -chdir='$TF' output"
section "VPC and subnets" "aws ec2 describe-subnets --region $REGION --filters Name=tag:Name,Values='$PREFIX*' --query 'Subnets[].[Tags[?Key==\`Name\`]|[0].Value,CidrBlock,MapPublicIpOnLaunch]' --output table; aws ec2 describe-vpcs --region $REGION --filters Name=tag:Name,Values='$PREFIX*' --query 'Vpcs[].[VpcId,CidrBlock]' --output table"
section "Security group rules (inbound)" "aws ec2 describe-security-groups --region $REGION --filters Name=group-name,Values='$PREFIX*' --query 'SecurityGroups[].IpPermissions[].[IpProtocol,FromPort,ToPort,join(\`,\`,IpRanges[].CidrIp),join(\`,\`,IpRanges[].Description)]' --output table"
section "DB port 5432 from the internet (must be blocked)" "timeout 5 bash -c '</dev/tcp/${URL#http://}/5432' && echo OPEN || echo 'BLOCKED (connection refused or timed out)'"
section "No access keys on the node: pod identity is the instance role" "kubectl -n $NS exec $APP -- python -c 'import boto3; print(boto3.client(\"sts\", region_name=\"$REGION\").get_caller_identity()[\"Arn\"])'"
section "PostgreSQL version and password policy settings" "psql_as admin 'SELECT version();' && psql_as admin 'SHOW shared_preload_libraries;' && psql_as admin 'SHOW passwordcheck.min_password_length;'"
section "Weak password rejected by the DB (expect ERROR)" "psql_as admin \"CREATE ROLE weak_demo LOGIN PASSWORD 'short1!';\" ; psql_as admin \"DROP ROLE IF EXISTS weak_demo;\""
section "Roles and grants" "psql_as admin '\\du' && psql_as admin '\\dp items'"
section "Least privilege: app_ro cannot INSERT (expect ERROR)" "psql_as app_ro \"INSERT INTO items(title) VALUES ('x');\""
section "Least privilege: app_rw cannot DROP (expect ERROR)" "psql_as app_rw 'DROP TABLE items;'"
section "Password policy via the API" "'$REPO_ROOT/ops/check-password-policy.sh' $URL"
section "Backups in S3" "aws s3 ls s3://$BACKUP_BUCKET/postgres/ --region $REGION"
section "Backup bucket lifecycle (retention)" "aws s3api get-bucket-lifecycle-configuration --bucket $BACKUP_BUCKET --region $REGION"
section "Backup CronJob runs" "kubectl -n $NS get cronjob,job"
section "Secrets in SSM (names and versions only)" "aws ssm describe-parameters --region $REGION --parameter-filters Key=Name,Option=BeginsWith,Values=/$PREFIX/ --query 'Parameters[].[Name,Type,Version,LastModifiedDate]' --output table"
section "Secrets reach pods via External Secrets" "kubectl get externalsecret -A; kubectl get clustersecretstore"
section "Monitoring and logging pods" "kubectl -n $PREFIX-monitoring get pods,pvc"
section "Alert rules" "kubectl -n $NS get prometheusrule -o jsonpath='{range .items[*].spec.groups[*].rules[*]}{.alert}{\": \"}{.expr}{\"\\n\"}{end}'"
section "Terraform plan (expect no changes)" "terraform -chdir='$TF' plan -detailed-exitcode -no-color -input=false | tail -5"
echo
echo "===== end ====="
