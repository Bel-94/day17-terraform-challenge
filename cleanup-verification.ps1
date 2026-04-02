# Run this after every terraform destroy to confirm no orphaned resources remain.
# Usage: .\cleanup-verification.ps1

$CLUSTER_NAME = "belinda-day16"
$REGION = "us-east-1"

Write-Host "=== Post-Destroy Cleanup Verification ===" -ForegroundColor Cyan
Write-Host "Cluster : $CLUSTER_NAME"
Write-Host "Region  : $REGION"
Write-Host ""

Write-Host "--- EC2 Instances (ManagedBy=terraform) ---" -ForegroundColor Yellow
aws ec2 describe-instances `
  --region $REGION `
  --filters "Name=tag:ManagedBy,Values=terraform" "Name=instance-state-name,Values=pending,running,stopping,stopped" `
  --query "Reservations[*].Instances[*].InstanceId" `
  --output text
Write-Host "(empty = clean)`n"

Write-Host "--- Load Balancers ---" -ForegroundColor Yellow
aws elbv2 describe-load-balancers `
  --region $REGION `
  --query "LoadBalancers[?contains(LoadBalancerName, '$CLUSTER_NAME')].LoadBalancerArn" `
  --output text
Write-Host "(empty = clean)`n"

Write-Host "--- Target Groups ---" -ForegroundColor Yellow
aws elbv2 describe-target-groups `
  --region $REGION `
  --query "TargetGroups[?contains(TargetGroupName, '$(($CLUSTER_NAME).Substring(0,6))')].TargetGroupArn" `
  --output text
Write-Host "(empty = clean)`n"

Write-Host "--- Security Groups ---" -ForegroundColor Yellow
aws ec2 describe-security-groups `
  --region $REGION `
  --filters "Name=tag:ManagedBy,Values=terraform" `
  --query "SecurityGroups[*].{ID:GroupId,Name:GroupName}" `
  --output table
Write-Host "(empty = clean)`n"

Write-Host "--- Auto Scaling Groups ---" -ForegroundColor Yellow
aws autoscaling describe-auto-scaling-groups `
  --region $REGION `
  --query "AutoScalingGroups[?contains(AutoScalingGroupName, '$CLUSTER_NAME')].AutoScalingGroupName" `
  --output text
Write-Host "(empty = clean)`n"

Write-Host "--- CloudWatch Alarms ---" -ForegroundColor Yellow
aws cloudwatch describe-alarms `
  --region $REGION `
  --alarm-name-prefix $CLUSTER_NAME `
  --query "MetricAlarms[*].AlarmName" `
  --output text
Write-Host "(empty = clean)`n"

Write-Host "--- SNS Topics ---" -ForegroundColor Yellow
aws sns list-topics `
  --region $REGION `
  --query "Topics[*].TopicArn" `
  --output text
Write-Host "(check for '$CLUSTER_NAME' in output above, none = clean)`n"

Write-Host "=== Verification Complete ===" -ForegroundColor Cyan
