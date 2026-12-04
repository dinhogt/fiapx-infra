# D22 / ADR-013 — Budget 50 USD com alertas 50% / 80% / 100%.

resource "aws_sns_topic" "budget" {
  name = "${local.name}-budget-alerts"
  tags = local.tags
}

resource "aws_sns_topic_subscription" "budget_email" {
  count = var.budget_alert_email != "" ? 1 : 0

  topic_arn = aws_sns_topic.budget.arn
  protocol  = "email"
  endpoint  = var.budget_alert_email
}

resource "aws_budgets_budget" "fiapx" {
  name         = "${local.name}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name = "TagKeyValue"
    values = [
      "user:Project$fiapx",
    ]
  }

  dynamic "notification" {
    for_each = toset(["50", "80", "100"])
    content {
      comparison_operator       = "GREATER_THAN"
      threshold                 = tonumber(notification.value)
      threshold_type            = "PERCENTAGE"
      notification_type         = "ACTUAL"
      subscriber_sns_topic_arns = [aws_sns_topic.budget.arn]
    }
  }
}
