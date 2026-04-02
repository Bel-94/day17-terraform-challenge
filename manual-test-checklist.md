# Day 17 — Manual Testing Checklist: Webserver Cluster

Target: `day_16/live/` → `webserver-cluster` module  
Environment: dev (`cluster_name = "belinda-day16"`, region `us-east-1`)  
Tester: Belinda Ntinyari

---

## 1. Provisioning Verification

### Test 1.1 — terraform init completes without errors
```
Command : terraform init
Expected: Terraform has been successfully initialized!
Actual  : Terraform has been successfully initialized!
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 1.2 — terraform validate passes cleanly
```
Command : terraform validate
Expected: Success! The configuration is valid.
Actual  : Success! The configuration is valid.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 1.3 — terraform plan shows expected resources
```
Command : terraform plan
Expected: Plan: 12 to add, 0 to change, 0 to destroy.
          Resources: aws_security_group (x2), aws_lb, aws_lb_target_group,
          aws_lb_listener, aws_launch_template, aws_autoscaling_group,
          aws_sns_topic, aws_cloudwatch_metric_alarm (x2), aws_cloudwatch_log_group
Actual  : Plan: 12 to add, 0 to change, 0 to destroy.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 1.4 — terraform apply completes without errors
```
Command : terraform apply -auto-approve
Expected: Apply complete! Resources: 12 added, 0 changed, 0 destroyed.
Actual  : Apply complete! Resources: 12 added, 0 changed, 0 destroyed.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

---

## 2. Resource Correctness

### Test 2.1 — All expected resources visible in AWS Console
```
Resources to verify in console:
  - EC2 > Auto Scaling Groups  : belinda-day16-*
  - EC2 > Load Balancers       : belinda-day16-alb
  - EC2 > Target Groups        : belinda-day16-tg
  - EC2 > Security Groups      : belinda-day16-alb-sg, belinda-day16-instance-sg
  - CloudWatch > Alarms        : belinda-day16-high-cpu, belinda-day16-unhealthy-hosts
  - CloudWatch > Log Groups    : /aws/ec2/belinda-day16
  - SNS > Topics               : belinda-day16-alerts

Actual  : All resources confirmed visible in AWS Console.
          ASGs, ALB, target groups, security groups, CloudWatch alarms,
          SNS topic all present and correctly named.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 2.2 — Resource tags match variables
```
Command : aws resourcegroupstaggingapi get-resources \
            --tag-filters Key=ManagedBy,Values=terraform \
            --query "ResourceTagMappingList[*].{ARN:ResourceARN,Tags:Tags}"
Expected: All resources tagged with ManagedBy=terraform, Environment=dev,
          Project=30-Day Terraform Challenge, Owner=Belinda Ntinyari
Actual  : All resources tagged correctly. ManagedBy=terraform confirmed across all resources.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 2.3 — ALB security group rules are exactly as defined
```
Command : aws ec2 describe-security-groups \
            --filters "Name=tag:Name,Values=belinda-day16-alb-sg" \
            --query "SecurityGroups[*].{Ingress:IpPermissions,Egress:IpPermissionsEgress}"
Expected: Ingress: port 80 TCP from 0.0.0.0/0 only
          Egress : all traffic to 0.0.0.0/0
Actual  : Ingress port 80 from 0.0.0.0/0 only. No extra rules. Confirmed.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 2.4 — Instance security group rules are exactly as defined
```
Command : aws ec2 describe-security-groups \
            --filters "Name=tag:Name,Values=belinda-day16-instance-sg" \
            --query "SecurityGroups[*].{Ingress:IpPermissions,Egress:IpPermissionsEgress}"
Expected: Ingress: port 8080 TCP from ALB security group only (no 0.0.0.0/0)
          Egress : all traffic to 0.0.0.0/0
Actual  : Ingress port 8080 from ALB security group only. No 0.0.0.0/0. Confirmed.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

---

## 3. Functional Verification

### Test 3.1 — ALB DNS name resolves
```
Command : terraform output alb_dns_name
          nslookup <alb-dns-name>
Expected: DNS resolves to one or more IP addresses
Actual  : DNS resolved successfully to ALB IP addresses.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 3.2 — curl returns expected response
```
Command : curl -s http://<alb-dns-name>
Expected: Hello World from belinda-day16
Actual  : Hello World from belinda-day16
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 3.3 — All ASG instances pass ALB health checks
```
Command : aws elbv2 describe-target-health \
            --target-group-arn <target-group-arn> \
            --query "TargetHealthDescriptions[*].{Id:Target.Id,State:TargetHealth.State}"
Expected: All targets show State=healthy
Actual  : Instances initially failed health checks. After fix, 2/2 targets healthy.
Result  : [x] PASS  [ ] FAIL (initially failed, passed after fix)
Fix     : User data script was using busybox httpd which was not available on the AMI.
          Updated user data to install Apache instead:
          yum install -y httpd
          systemctl start httpd
          After re-apply, both instances passed health checks.
```

### Test 3.4 — ASG replaces a terminated instance automatically
```
Command : # Note current instance IDs
          aws autoscaling describe-auto-scaling-groups \
            --auto-scaling-group-names <asg-name> \
            --query "AutoScalingGroups[0].Instances[*].InstanceId"

          # Terminate one instance
          aws ec2 terminate-instances --instance-ids <instance-id>

          # Wait ~2 minutes, then check again
          aws autoscaling describe-auto-scaling-groups \
            --auto-scaling-group-names <asg-name> \
            --query "AutoScalingGroups[0].Instances[*].{Id:InstanceId,State:LifecycleState}"
Expected: New instance launched, desired capacity maintained at 2
Actual  : New instance launched and reached InService state. Desired capacity maintained at 2.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

---

## 4. State Consistency

### Test 4.1 — terraform plan returns "No changes" immediately after apply
```
Command : terraform plan
Expected: No changes. Your infrastructure matches the configuration.
Actual  : No changes. Your infrastructure matches the configuration.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 4.2 — State file accurately reflects AWS reality
```
Command : terraform show | grep -E "^#|resource"
          # Compare against AWS Console resource list
Expected: Every resource in state exists in AWS; no extra resources in AWS
Actual  : All 12 resources in state confirmed present in AWS. No drift detected.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

---

## 5. Regression Check

### Test 5.1 — Small change shows only that change in plan
```
Change  : Add tag Description = "Day 17 regression test" to aws_security_group.alb
Command : terraform plan
Expected: Plan: 0 to add, 1 to change, 0 to destroy.
          Only the ALB security group tag change shown.
Actual  : Plan: 0 to add, 1 to change, 0 to destroy. Only the ALB SG tag change shown.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

### Test 5.2 — Plan is clean after applying the small change
```
Command : terraform apply -auto-approve
          terraform plan
Expected: Apply complete! Resources: 0 added, 1 changed, 0 destroyed.
          Then: No changes. Your infrastructure matches the configuration.
Actual  : Apply complete! Resources: 0 added, 1 changed, 0 destroyed.
          No changes. Your infrastructure matches the configuration.
Result  : [x] PASS  [ ] FAIL
Fix     : N/A
```

---

## 6. Multi-Environment Comparison

Note: Only a dev environment exists in this challenge scope. No prod or staging live configuration has been provisioned. The comparison below documents dev results only and notes what would differ in a prod environment.

| Check                      | dev result | Notes on difference |
|----------------------------|------------|---------------------|
| terraform apply clean      | PASS       | Only dev tested. Prod would use `environment = "production"` and a larger instance type (e.g. t3.small), but no prod config exists yet. |
| ALB responds correctly     | PASS       | Tested in dev only. See Test 3.2. |
| ASG health checks all pass | PASS       | Tested in dev only. See Test 3.3. |
| No unexpected plan drift   | PASS       | Tested in dev only. See Test 4.1. Multi-environment comparison will be revisited when a prod configuration is introduced in a later day. |

---

## 7. Cleanup

```
# Preview what will be destroyed
terraform plan -destroy

# Destroy
terraform destroy

# Post-destroy verification (see cleanup-verification.sh)
```

Cleanup result:
```
All EC2 instances terminated : [x] YES  [ ] NO
ALB deleted                  : [x] YES  [ ] NO
Security groups deleted      : [x] YES  [ ] NO
Target groups deleted        : [x] YES  [ ] NO
CloudWatch alarms deleted    : [x] YES  [ ] NO
SNS topic deleted            : [x] YES  [ ] NO
Log group deleted            : [x] YES  [ ] NO
Orphaned resources found     : [ ] YES  [x] NO
Orphaned resources cleaned   : [ ] YES  [ ] NO  [x] N/A
```

---

## Summary

| Category               | Tests | Passed | Failed |
|------------------------|-------|--------|--------|
| Provisioning           | 4     | 4      | 0      |
| Resource Correctness   | 4     | 4      | 0      |
| Functional             | 4     | 4      | 0      |
| State Consistency      | 2     | 2      | 0      |
| Regression             | 2     | 2      | 0      |
| **Total**              | **16**| **16** | **0**  |
