# backend

The Spring Boot backend on one spot Graviton instance, kept running by an Auto Scaling group, and the ECR repository its image comes from ([architecture](../../../docs/infra-plan.md#architecture)).

- **Spot only, one instance.** A mixed instances policy offers several 2 GB Graviton types in both public subnets, chosen by price and capacity. Capacity rebalancing launches a replacement when AWS recommends it, before the two-minute notice. There is no on-demand fallback ([cost rules](../../../docs/infra-plan.md#cost-rules)). A maximum spot price (`spot_max_price`) bounds compute in the cost ceiling: without one, AWS would cap spot at the on-demand price, and the largest type would push the bill past it.
- **A stable origin for CloudFront.** Every instance gets a new public IP, so the module keeps an Elastic IP that each new instance takes for itself once the app answers its health check. The address costs the same as the public IPv4 an instance would have anyway.
- **In service only when ready.** Without a load balancer, the group would count an instance in service as soon as EC2 says it is running, minutes before the app answers. A launch lifecycle hook holds each new instance pending until its user data reports that the app answers and the address is taken. Only then does capacity rebalancing terminate the old instance, so a replacement takes the traffic only when it can serve it. A failed step, or no report within 15 minutes, abandons the instance, and the group launches another.
- **Reachable only from CloudFront.** The security group admits CloudFront's origin-facing prefix list on 8080, and nothing else: no SSH, since Session Manager opens a shell through the instance's role. It starts connections only to the database (5432, the module adds the database's ingress rule too) and to HTTPS, where AWS's APIs are; without a NAT gateway or VPC endpoints they are reached over the internet. The security group alone cannot tell this distribution from another account's, so the app also requires a secret header that only this one adds (below).
- **No database secret on the instance.** The user data passes only names and addresses. The app reads the master user's credentials from Secrets Manager to migrate, and signs in as `itacatl_app` with an IAM token; the role allows `rds-db:connect` for that user only.
- **The origin secret.** A 48-character `random_password`, stored as an SSM SecureString at `/<name>/backend/app/itacatl.origin.secret` and output for the frontend module, which has CloudFront send it in `X-Origin-Verify`. The app imports every parameter under `/<name>/backend/app/`, each named after its Spring property, and rejects any request without the header ([origin verification](../../../docs/security.md#origin-verification)); the role reads only that path. To rotate it: `terraform apply -replace=module.backend.random_password.origin_secret`, then an instance refresh, since the app reads it only at start; requests fail with 403 in between.
- **Sample data, on demand.** With `seed_file`, the module writes `itacatl.seed.enabled`, `itacatl.seed.file` and `itacatl.seed.user-password` under the same path, the password a 24-character `random_password` stored as a SecureString and output for the stack. The app seeds only an empty database, so later instances skip it. Without `seed_file`, the default, none of the parameters exists; the password stays in the state anyway, because the seeded accounts keep theirs when the seed is turned off and on again. The input accepts only the files in `backend/src/main/resources/seed`, which the image ships: any other name would fail every start of the app ([D-010](../../../docs/decisions.md#d-010--2026-12-30--demo-deploys-load-sample-data-through-parameter-store)).
- **Each permission names its resource.** Only ECR's sign-in and `cloudwatch:PutMetricData` apply to every resource, as AWS requires; the latter only in the module's own namespace. The instance may associate the Elastic IP only with instances that carry its own profile, and report only to its own group.
- **A hung app is replaced.** Once in service, the group watches only EC2's status checks, which pass while the app hangs, and Docker restarts the container only when it exits. A systemd timer, installed by the user data right before the instance reports ready, calls `/actuator/health/liveness` every minute; after five failures in a row, which leave room for a restart, it marks the instance `Unhealthy` with `set-instance-health`, and the group replaces it. Liveness leaves the database out (`management.endpoint.health.probes.enabled`), so a database outage does not get a healthy backend replaced; the full `/actuator/health`, database included, still gates going into service. A load balancer's health check would do the same for about $16/month.
- **Memory and disk.** EC2 does not report them, so the CloudWatch agent publishes `mem_used_percent` and `disk_used_percent` of `/`, once a minute, to the `<name>/backend` namespace, the disk also aggregated by `path` alone so the alarm does not depend on the file system's type: three custom metrics, within CloudWatch's free ten. Without a host dimension, every instance the group launches writes to the same series, so the [observability](../observability/README.md) module's alarms outlive a replacement. The agent starts while the app boots, adding nothing to a deploy's downtime, and it is optional: if it fails to install or start, the instance only logs it and serves anyway. The group also publishes `GroupInServiceInstances`, which has no charge.
- **Hardened instance:** IMDSv2 only, with a hop limit of 2 because the container is one hop further away; an encrypted root volume; T instances in standard credit mode, which throttles instead of billing CPU above the baseline.
- **Always the latest AMI.** The launch template names Amazon Linux 2023 for arm64 through its public SSM parameter, which EC2 resolves at each launch, so a replacement boots a patched system and a new AMI is not a Terraform change.
- **Deploys** push an immutable tag to ECR, write it to the SSM parameter and start an instance refresh, which replaces the instance: a few minutes without the backend, accepted with a single instance. Terraform creates the parameter with `none` and never changes it again; with `none`, an instance goes into service without the app, so the first apply does not keep replacing it. ECR keeps the last ten tagged images, counted apart from untagged ones, which go after a week.
- **Logs** go from Docker to CloudWatch, one stream per instance, kept 14 days.
- **Known limitations:**
  - An image that never becomes healthy is abandoned again on every instance, about every ten minutes, until a deploy writes a working tag. Each attempt costs only minutes of spot.
  - Above the maximum spot price in both zones, AWS reclaims the instance and launches none until the price drops. At December 2026 prices only `t4g.small` is below the cap; `c6g.medium` and `c7g.medium` launch only when their spot price falls under it ([D-008](../../../docs/decisions.md#d-008--2026-12-29--the-cost-ceiling-is-checked-offline-not-by-infracost)).
  - The watchdog cannot tell a hung app from one stopped by hand: a container stopped for more than five minutes, through Session Manager, gets the instance replaced.

```hcl
module "backend" {
  source     = "../../modules/backend"
  name       = "itacatl-prod"
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.public_subnet_ids

  database_security_group_id      = module.database.security_group_id
  database_address                = module.database.address
  database_name                   = module.database.database_name
  database_resource_id            = module.database.resource_id
  database_master_user_secret_arn = module.database.master_user_secret_arn
}
```

## Accepted Trivy findings

Each is ignored inline, next to the resource, with its reason:

- `AVD-AWS-0104`, egress to any address: HTTPS to AWS's public endpoints, whose addresses are not fixed.
- `AVD-AWS-0017`, a log group without a customer-managed key: such a key bills monthly; CloudWatch encrypts the logs with its own.
- `AVD-AWS-0033`, an ECR repository without a customer-managed key: the same reason; ECR encrypts the images with its own.

## First apply

A mocked provider cannot check these against AWS; confirm them on the first apply:

- The instance boots with the tag `none` and goes into service without the app until the first deploy; this is expected ([runbook](../../../docs/terraform.md#first-deploy)).
- On the first deploy, the group's activity history shows the new instance waiting on the `app-ready` hook and then going into service; `complete-lifecycle-action` and `associate-address` succeed with the role's permissions.
- `t4g.small`, `c6g.medium` and `c7g.medium` are offered as spot in both zones, and the group accepts `credit_specification` with the types that are not burstable.
- The 8 GB root volume is at least the AMI's snapshot size.
- The instance appears in Session Manager, and `/var/log/cloud-init-output.log` shows the container started and the address associated.
- The image pushed with `--provenance=false` is a single manifest, so ECR shows one tagged image per deploy and nothing untagged.
- The ECR pull works with `ecr:BatchGetImage` and `ecr:GetDownloadUrlForLayer` alone.
- The app migrates and signs in as `itacatl_app` (its logs in CloudWatch), and the Elastic IP's DNS name answers `/actuator/health` from CloudFront.
- The `amazon-cloudwatch-agent` package installs from Amazon Linux's repository, and `<name>/backend` shows `mem_used_percent` with no dimension and `disk_used_percent` aggregated by `path=/` alone, the dimensions the alarms expect.
- The app imports `/<name>/backend/app/` at start with `ssm:GetParametersByPath` on the path alone, and decrypts the SecureString with SSM's own key without a `kms:Decrypt` grant; otherwise it does not start, and its log says why.
- With `seed_file`, after the first deploy the app's log shows `📦 Seeded … businesses`, and a replacement's shows `⏭️ Marketplace already has businesses`.
- `systemctl list-timers backend-watchdog.timer` shows the watchdog. Stopping the container (`docker stop backend`) gets the instance marked `Unhealthy` within about five minutes, and the group replaces it.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | ~> 1.17 |
| aws | >= 6.73 |
| random | >= 3.7 |

## Providers

| Name | Version |
| ---- | ------- |
| aws | >= 6.73 |
| random | >= 3.7 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_autoscaling_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/autoscaling_group) | resource |
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_ecr_lifecycle_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_lifecycle_policy) | resource |
| [aws_ecr_repository.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository) | resource |
| [aws_eip.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip) | resource |
| [aws_iam_instance_profile.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_instance_profile) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.ssm](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_launch_template.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template) | resource |
| [aws_security_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_ssm_parameter.image_tag](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.origin_secret](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.seed_enabled](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.seed_file](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.seed_user_password](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_vpc_security_group_egress_rule.https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_egress_rule.to_database](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.database_from_backend](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.from_cloudfront](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [random_password.origin_secret](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [random_password.seed_user](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_ec2_managed_prefix_list.cloudfront](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ec2_managed_prefix_list) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| database\_address | Host name of the database. | `string` | n/a | yes |
| database\_master\_user\_secret\_arn | ARN of the Secrets Manager secret with the master user's credentials, which Flyway migrates with. | `string` | n/a | yes |
| database\_name | Name of the database the application uses. | `string` | n/a | yes |
| database\_resource\_id | Resource ID of the database, which rds-db:connect names to let the instance sign in as itacatl\_app. | `string` | n/a | yes |
| database\_security\_group\_id | Security group of the database, which this module adds the backend's ingress rule to. | `string` | n/a | yes |
| name | Prefix of every resource name, such as itacatl-prod. | `string` | n/a | yes |
| subnet\_ids | Public subnets the Auto Scaling group launches the instance in, one per availability zone. | `list(string)` | n/a | yes |
| vpc\_id | VPC of the backend's security group. | `string` | n/a | yes |
| image\_retention\_count | Images ECR keeps; older ones are deleted. Every image can be rebuilt from its commit. | `number` | `10` | no |
| instance\_types | Graviton instance types the spot instance may be, all with 2 GB or more. More types make it rarer for none to have spot capacity. | `list(string)` | ```[ "t4g.small", "c6g.medium", "c7g.medium" ]``` | no |
| log\_retention\_days | Days CloudWatch keeps the backend's logs. | `number` | `14` | no |
| root\_volume\_size | Size of the instance's root volume, in GB. | `number` | `8` | no |
| seed\_file | Seed file the app loads sample businesses and demo accounts from into an empty database, such as classpath:seed/ice-cream-shops.en.json. Null, the default, loads none: a real business's deployment starts empty. | `string` | `null` | no |
| spot\_max\_price | Most the spot instance may cost, in USD per hour. It bounds compute in the cost ceiling: above it, AWS reclaims the instance and launches none until the price drops. | `number` | `0.0125` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| autoscaling\_group\_name | Name of the Auto Scaling group, which a deploy starts an instance refresh on. |
| image\_tag\_parameter\_name | SSM parameter holding the image tag new instances run, which a deploy updates. |
| log\_group\_name | CloudWatch log group with the backend's output. |
| metrics\_namespace | CloudWatch namespace of the instance's memory and disk metrics, published by the CloudWatch agent. |
| origin\_domain\_name | Public DNS name of the backend's Elastic IP, for CloudFront's origin. |
| origin\_port | Port the backend answers on over HTTP, for CloudFront's origin. |
| origin\_secret | Secret CloudFront sends in the X-Origin-Verify header, which the app requires on every request but its health checks. |
| public\_ip | The backend's Elastic IP. |
| repository\_url | URL of the ECR repository that deploys push the backend image to. |
| security\_group\_id | Security group of the backend instance. |
| seed\_file | Seed file the app is told to load, as written to Parameter Store, or null when none is given. |
| seed\_user\_password | Password of every demo account the seed creates, or null when no seed file is given. |
| subnet\_ids | Subnets the Auto Scaling group launches the instance in. |
<!-- END_TF_DOCS -->
