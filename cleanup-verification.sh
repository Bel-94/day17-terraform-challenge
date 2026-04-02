# Day 17 — Post-Destroy Cleanup Verification. Run this after every terraform destroy to confirm no orphaned resources remain.

CLUSTER_NAME="belinda-day16"
REGION="us-east-1"

echo "=== Post-Destroy Cleanup Verification ==="
echo "Cluster : $CLUSTER_NAME"
echo "Region  : $REGION"
echo ""

echo "--- EC2 Instances (ManagedBy=terraform) ---"
aws ec2 describe-instances \
  --region "$REGION" \
  --filters "Name=tag:ManagedBy,Values=terraform" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query "Reservations[*].Instances[*].InstanceId" \
  --output text
echo "(empty = clean)"
echo ""

echo "--- Load Balancers ---"
aws elbv2 describe-load-balancers \
  --region "$REGION" \
  --query "LoadBalancers[?contains(LoadBalancerName, '$CLUSTER_NAME')].LoadBalancerArn" \
  --output text
echo "(empty = clean)"
echo ""

echo "--- Target Groups ---"
aws elbv2 describe-target-groups \
  --region "$REGION" \
  --query "TargetGroups[?contains(TargetGroupName, '${CLUSTER_NAME:0:6}')].TargetGroupArn" \
  --output text
echo "(empty = clean)"
echo ""

echo "--- Security Groups ---"
aws ec2 describe-security-groups \
  --region "$REGION" \
  --filters "Name=tag:ManagedBy,Values=terraform" \
  --query "SecurityGroups[*].{ID:GroupId,Name:GroupName}" \
  --output table
echo "(empty = clean)"
echo ""

echo "--- Auto Scaling Groups ---"
aws autoscaling describe-auto-scaling-groups \
  --region "$REGION" \
  --query "AutoScalingGroups[?contains(AutoScalingGroupName, '$CLUSTER_NAME')].AutoScalingGroupName" \
  --output text
echo "(empty = clean)"
echo ""

echo "--- CloudWatch Alarms ---"
aws cloudwatch describe-alarms \
  --region "$REGION" \
  --alarm-name-prefix "$CLUSTER_NAME" \
  --query "MetricAlarms[*].AlarmName" \
  --output text
echo "(empty = clean)"
echo ""

echo "--- SNS Topics ---"
aws sns list-topics \
  --region "$REGION" \
  --query "Topics[*].TopicArn" \
  --output text | tr '\t' '\n' | grep "$CLUSTER_NAME" || echo "(none found)"
echo "(none found = clean)"
echo ""

echo "=== Verification Complete ==="
