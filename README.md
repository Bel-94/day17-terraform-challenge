# Day 17: The Importance of Manual Testing in Terraform

## What I Accomplished Today

- Completed Labs: State Migration and Import Existing Infrastructure
- Built a 16-point structured manual test checklist for my webserver cluster
- Executed the full test suite against the Day 16 dev environment
- Documented every pass, every failure, and every fix
- Established a repeatable cleanup and verification process

All tests were executed against the infrastructure built in the [Day 16 Terraform Challenge](https://github.com/Bel-94/day16-terraform-challenge);  a webserver cluster module featuring an ALB, ASG, CloudWatch alarms, and SNS notifications deployed on AWS.

---

## Why Manual Testing Still Matters

Automated tests are the goal, but they are not the starting point. Before you can write a reliable automated test, you need to know exactly what "correct" looks like. Manual testing is how you build that knowledge.

There are also things manual testing catches that automated tests routinely miss:

- A resource that exists in AWS but is no longer in state (drift)
- A security group rule that was added manually in the console and never codified
- An ALB that provisions successfully but routes to the wrong target group
- An ASG that launches instances but never passes health checks because the user data script has a typo

`terraform validate` only checks syntax. `terraform plan` only checks intent. Neither one tells you whether your infrastructure actually works. Only running it and testing it does.

---

## The Test Checklist Structure

I organised my tests into five categories, each answering a different question:

| Category | Question it answers |
|---|---|
| Provisioning verification | Did Terraform run cleanly? |
| Resource correctness | Did AWS create exactly what I defined? |
| Functional verification | Does the infrastructure actually work? |
| State consistency | Does Terraform agree with reality? |
| Regression check | Did my change break anything else? |

The full checklist is in [manual-test-checklist.md](manual-test-checklist.md).

---

## Provisioning Verification vs Functional Verification

These two categories are often confused, but they test completely different things.

**Provisioning verification** is about Terraform's execution:
- Did `terraform init` succeed?
- Did `terraform plan` show the right resource count?
- Did `terraform apply` finish without errors?

A clean apply does not mean your infrastructure works. It means Terraform successfully made API calls to AWS.

**Functional verification** is about whether the infrastructure does its job:
- Does `curl http://<alb-dns>` return the expected response?
- Do all instances pass ALB health checks?
- If you kill an instance, does the ASG replace it?

You cannot skip provisioning verification and jump to functional verification, if apply failed, there is nothing to test. But you also cannot stop at provisioning verification and call it done.

---

## My Test Results

### Provisioning Verification

**Test: terraform init**
```
Command : terraform init
Expected: Terraform has been successfully initialized!
Actual  : Terraform has been successfully initialized!
Result  : PASS
```
![terraform init](images/terraform-init.png)

**Test: terraform validate**
```
Command : terraform validate
Expected: Success! The configuration is valid.
Actual  : Success! The configuration is valid.
Result  : PASS
```
![terraform validate](images/terraform-validate.png)

**Test: terraform plan resource count**
```
Command : terraform plan
Expected: Plan: 11 to add, 0 to change, 0 to destroy.
Actual  : Plan: 11 to add, 0 to change, 0 to destroy.
Result  : PASS
```
![terraform plan](images/terraform-plan.png)

**Test: terraform apply**
```
Command : terraform apply -auto-approve
Expected: Apply complete! Resources: 11 added, 0 changed, 0 destroyed.
Actual  : Apply complete! Resources: 11 added, 0 changed, 0 destroyed.
Result  : PASS
```
![terraform apply](images/terraform-apply.png)

---

### Resource Correctness

**Test: All expected resources visible in AWS Console**
```
Expected: ASGs, ALB, target groups, security groups, CloudWatch alarms, SNS topic all present.
Actual  : All resources confirmed visible in AWS Console.
Result  : PASS
```
![ASGs Console](images/ASGs-console.png)
![Security Groups Console](images/SGs-console.png)
![Target Groups Console](images/target-grps-console.png)
![CloudWatch Alarms Console](images/cloudwatch-alarms-console.png)
![SNS Topics Console](images/sns-topics-console.png)

**Test: ALB security group rules**
```
Command : aws ec2 describe-security-groups \
            --filters "Name=tag:Name,Values=belinda-day16-alb-sg"
Expected: Ingress port 80 from 0.0.0.0/0 only. No port 443, no other rules.
Actual  : Ingress port 80 from 0.0.0.0/0 only. Confirmed.
Result  : PASS
```
![ALB Security Group Rules](images/ALB%20security%20group%20rules.png)

**Test: Instance security group — no direct internet access**
```
Command : aws ec2 describe-security-groups \
            --filters "Name=tag:Name,Values=belinda-day16-instance-sg"
Expected: Ingress port 8080 from ALB security group only. No 0.0.0.0/0 on any port.
Actual  : Ingress port 8080 from ALB security group only. Confirmed.
Result  : PASS
```
![Instance Security Group Rules](images/Instance%20security%20group%20rules.png)

**Test: Resource tags**
```
Command : aws resourcegroupstaggingapi get-resources \
            --tag-filters Key=ManagedBy,Values=terraform
Expected: All 12 resources tagged ManagedBy=terraform, Environment=dev
Actual  : All resources tagged correctly.
Result  : PASS
```
![Resource Tags](images/Resource%20tags%20match%20variables.png)

---

### Functional Verification

**Test: ALB DNS name resolves**
```
Command : terraform output alb_dns_name
Expected: DNS resolves to one or more IP addresses
Actual  : DNS resolved successfully.
Result  : PASS
```
![ALB DNS Resolves](images/ALB%20DNS%20name%20resolves.png)

**Test: curl returns expected response**
```
Command : curl -s http://<alb-dns-name>
Expected: Hello World from belinda-day16
Actual  : Hello World from belinda-day16
Result  : PASS
```
![curl ALB DNS](images/httpalb-dns-name.png)

**Test: All ASG instances pass health checks**
```
Command : aws elbv2 describe-target-health --target-group-arn <arn>
Expected: All targets healthy
Actual  : Instances initially failed health checks. After fix, 2/2 targets healthy.
Result  : PASS (after fix)
Fix     : User data was using busybox httpd which was not available on the AMI.
          Updated to use yum install -y httpd instead. Both instances passed after re-apply.
```
![Health Check Failure](images/ASG%20instances-fail-health-check.png)

**Test: ASG replaces terminated instance**
```
Command : aws ec2 terminate-instances --instance-ids <id>
          aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names <name>
Expected: New instance launched, desired capacity maintained at 2
Actual  : New instance in InService state within 2 minutes
Result  : PASS
```
![Instance IDs before termination](images/instance-ids.png)
![Terminate Instance](images/Terminate%20one%20instance.png)
![New Instance after termination](images/new-instances-after-terminating-one.png)

---

### State Consistency

**Test: terraform plan returns No changes after apply**
```
Command : terraform plan
Expected: No changes. Your infrastructure matches the configuration.
Actual  : No changes. Your infrastructure matches the configuration.
Result  : PASS
```
![State Consistency Plan](images/terraform-plan-State%20Consistency.png)

**Test: State file accurately reflects AWS reality**
```
Expected: Every resource in state exists in AWS; no extra resources in AWS
Actual  : All 12 resources in state confirmed present in AWS. No drift detected.
Result  : PASS
```
![State File Reality](images/State%20file%20accurately%20reflects%20AWS%20reality.png)

---

### Regression Check

**Test: Small change shows only that change**
```
Change  : Added tag Description = "Day 17 regression test" to aws_security_group.alb
Command : terraform plan
Expected: Plan: 0 to add, 1 to change, 0 to destroy.
Actual  : Plan: 0 to add, 1 to change, 0 to destroy. Only the ALB SG shown.
Result  : PASS
```
![Small Change Plan](images/Small%20change%20shows%20only%20that%20change%20in%20plan.png)

**Test: Plan is clean after applying the small change**
```
Command : terraform apply -auto-approve && terraform plan
Expected: Apply complete, then No changes.
Actual  : Apply complete! Resources: 0 added, 1 changed, 0 destroyed.
          No changes. Your infrastructure matches the configuration.
Result  : PASS
```
![Plan Clean After Change](images/Plan%20is%20clean%20after%20applying%20the%20small%20change.png)

---

## The Failure That Mattered Most

The most valuable finding of the entire session was the health check failure in Test 3.3.

`terraform apply` completed successfully. All 12 resources were created. The ALB was provisioned and the ASG launched instances. Everything looked fine from Terraform's perspective, until I checked the target group health and found both instances failing.

The root cause was the user data script. It was using `busybox httpd` which is not available on Amazon Linux 2. The instances were launching, but the web server was never starting, so the ALB health checks on port 8080 were timing out.

```bash
# Original user data — busybox not available on Amazon Linux 2
nohup busybox httpd -f -p 8080 &

# Fix — use yum to install Apache
yum install -y httpd
systemctl start httpd
```

This is exactly the kind of issue that:
- `terraform validate` cannot catch (the syntax is valid)
- `terraform plan` cannot catch (it shows the intended state, not runtime behaviour)
- Only functional verification, actually curling the endpoint and checking health  reveals

![Health Check Failure](images/ASG%20instances-fail-health-check.png)

---

## Why Cleanup Discipline Is as Important as the Tests

Every resource you leave running after a test costs money and creates confusion. More importantly, orphaned resources from a failed destroy can interfere with future test runs, a security group that cannot be deleted because an EC2 instance still references it, or a target group that blocks a new ALB from being created with the same name prefix.

My cleanup process:

```bash
# 1. Preview what will be destroyed — never skip this
terraform plan -destroy

# 2. Destroy
terraform destroy

# 3. Verify with cleanup-verification.ps1
.\cleanup-verification.ps1
```

![terraform plan -destroy](images/terraform%20plan%20-destroy.png)
![Destroy Verification](images/destroy%20verification.png)
![Post-destroy Verification](images/Post-destroy%20verification%20(see%20cleanup-verification.sh).png)

The verification script checks EC2 instances, load balancers, target groups, security groups, ASGs, CloudWatch alarms, and SNS topics. All sections returned empty after a clean destroy, no orphaned resources found.

---

## Files in This Directory

| File | Purpose |
|---|---|
| `manual-test-checklist.md` | Structured test plan with result fields to fill in |
| `cleanup-verification.sh` | Post-destroy AWS CLI verification commands |
| `README.md` | This blog post |

---

## Key Takeaways

- Manual testing is not a step you skip on the way to automation, it is how you learn what to automate
- Provisioning verification and functional verification answer different questions; you need both
- A successful `terraform apply` does not mean your infrastructure works
- A post-apply `terraform plan` returning "No changes" is a required test, not an optional one
- Document failures — they are more valuable than passes
- Destroy everything after every test run, then verify the destroy was complete

---

*Day 17 of the 30-Day Terraform Challenge*

---

## Connect With Me

- [LinkedIn](https://www.linkedin.com/in/belinda-ntinyari/)
- [Medium](https://medium.com/@ntinyaribelinda)
- [X](https://x.com/NtinyariBelinda)
