# observability

Alarms that email when something in prod breaks, and one dashboard that graphs what they watch ([architecture](../../../docs/infra-plan.md#architecture)). It stays within CloudWatch's free tier: ten alarms, ten custom metrics, three dashboards.

- **Seven alarms, one per way the app fails:**

  | Alarm | Fires when |
  |---|---|
  | `backend-not-in-service` | The backend's group has had nothing in service for 20 minutes, which outlasts a deploy or a spot replacement; also when the group stops reporting |
  | `backend-memory` | The instance has used more than 90% of its memory for 15 minutes |
  | `backend-disk` | The root volume is more than 80% full |
  | `cloudfront-5xx` | More than 5% of CloudFront's responses have been server errors for 15 minutes |
  | `database-cpu` | The database's CPU has been above 80% for 15 minutes |
  | `database-cpu-surplus-charged` | The database is billed for CPU above its baseline: RDS runs burstable classes in unlimited mode, and a new instance starts with no credits, so the charge is watched rather than the balance |
  | `database-storage` | The database has less than 2 GB free |

  The thresholds are first guesses, to tune once real traffic shows what normal looks like. The memory and disk alarms treat no data as missing, so an agent that stopped, or dimensions that do not match what it publishes, show as `INSUFFICIENT_DATA` instead of a silent `OK`.
- **Email through SNS**, both when an alarm fires and when it clears. AWS emails the address a confirmation link, and nothing arrives until it is followed. The first thousand emails a month are free.
- **Memory and disk come from the backend**, whose CloudWatch agent publishes them without a host dimension, so the alarms outlive an instance replacement ([backend module](../backend/README.md)). A hung app is replaced by the backend's own watchdog; these alarms only tell the maintainer.
- **One dashboard**, a graph per alarm with its threshold drawn in.
- **In `us-east-1` only.** CloudFront publishes its metrics there, and the module refuses another region, as the frontend's certificate already does.
- **Left out on purpose**, all billed or of little use at this traffic:
  - VPC flow logs and CloudFront access logs, billed per GB ingested or stored.
  - RDS Performance Insights and Enhanced Monitoring; CloudWatch's basic RDS metrics are what the alarms need.
  - Application metrics (JVM, HTTP, connection pool) through Micrometer, dozens of custom metrics at about $0.30 each a month.
- **Candidates once real traffic exists**, each within the free ten metrics and ten alarms ([roadmap](../../../docs/roadmap.md#on-the-radar)):
  - A metric filter counting the app's `ERROR` logs (ECS JSON), with an alarm when they spike: one custom metric.
  - An alarm on the backend's `CPUSurplusCreditsCharged`, in case an instance type ignores the standard credit mode.
  - Two or three Micrometer metrics (JVM heap, HTTP latency, connection pool), filtered, since each one bills.
  - Database Insights in its free Standard mode, if `db.t4g.micro` supports it.

- **Known limitations:**
  - At a small business's traffic, a few 5xx in a quiet period are a large rate: `cloudfront-5xx` may fire for a handful of errors. A guard on the request count (metric math) is the fix if it gets noisy.
  - `backend-memory` at 90% may sit close to normal: the container may take 1.5 GB of a 2 GB instance. To tune against the first apply's graph.
  - An alarm also emails when it goes from `INSUFFICIENT_DATA` to `OK`, so each apply that creates the alarms sends a few `OK` emails that clear nothing.

```hcl
module "observability" {
  source                    = "../../modules/observability"
  name                      = "itacatl-prod"
  alarm_email               = var.alarm_email
  autoscaling_group_name    = module.backend.autoscaling_group_name
  backend_metrics_namespace = module.backend.metrics_namespace
  database_identifier       = module.database.identifier
  distribution_id           = module.frontend.distribution_id
}
```

## Accepted Trivy findings

Ignored inline, next to the resource, with its reason:

- `AVD-AWS-0095`, an SNS topic without encryption: CloudWatch can only publish to a topic encrypted with a customer-managed key, which bills monthly, and the alarms carry no secrets.

## First apply

A mocked provider cannot check these against AWS; confirm them on the first apply:

- The confirmation email arrives, and once its link is followed the subscription shows as confirmed (`aws sns list-subscriptions-by-topic`).
- Every alarm starts in `OK` or `INSUFFICIENT_DATA`, not `ALARM`, except `backend-not-in-service` while the group fills.
- The memory and disk alarms leave `INSUFFICIENT_DATA` within a few minutes of the agent starting; staying there means their dimensions do not match what the agent publishes (the backend module's first-apply checks).
- The memory graph's normal level leaves room under 90%, and `CPUSurplusCreditsCharged` exists for the database's class.
- The dashboard shows a line in each graph.
- `aws cloudwatch set-alarm-state --alarm-name itacatl-prod-backend-disk --state-value ALARM --state-reason test` sends an email, and the alarm returns to `OK` on its next evaluation.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | ~> 1.17 |
| aws | >= 6.73 |

## Providers

| Name | Version |
| ---- | ------- |
| aws | >= 6.73 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_cloudwatch_dashboard.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_dashboard) | resource |
| [aws_cloudwatch_metric_alarm.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_sns_topic.alarms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sns_topic) | resource |
| [aws_sns_topic_subscription.email](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sns_topic_subscription) | resource |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| alarm\_email | Address the alarms are sent to. AWS emails it a link that must be followed before any alarm arrives. | `string` | n/a | yes |
| autoscaling\_group\_name | Auto Scaling group of the backend. | `string` | n/a | yes |
| backend\_metrics\_namespace | CloudWatch namespace the backend instance's agent publishes its memory and disk to. | `string` | n/a | yes |
| database\_identifier | Identifier of the RDS instance. | `string` | n/a | yes |
| distribution\_id | ID of the CloudFront distribution that serves the app and the API. | `string` | n/a | yes |
| name | Prefix of every resource name, such as itacatl-prod. | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| alarm\_topic\_arn | SNS topic every alarm notifies, when it fires and when it clears. |
| alarms | Each CloudWatch alarm by name, with the namespace and dimensions of the metric it watches. |
| dashboard\_name | Name of the CloudWatch dashboard. |
<!-- END_TF_DOCS -->
