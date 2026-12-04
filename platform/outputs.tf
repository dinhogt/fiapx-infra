output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "api_endpoint" {
  description = "Issuer JWT / base URL do gateway (T06)"
  value       = local.api_endpoint
}

output "nlb_dns_name" {
  value = aws_lb.eks.dns_name
}

output "ecr_repository_urls" {
  value = { for k, r in aws_ecr_repository.svc : k => r.repository_url }
}

output "queue_urls" {
  value = { for k, q in aws_sqs_queue.this : k => q.url }
}

output "topic_arns" {
  value = {
    video_events = aws_sns_topic.video_events.arn
    user_events  = aws_sns_topic.user_events.arn
  }
}

output "irsa_role_arns" {
  value = { for k, r in aws_iam_role.irsa : k => r.arn }
}

output "node_security_group_id" {
  value = module.eks.node_security_group_id
}

output "videos_bucket_name" {
  value = local.videos_bucket_name
}

output "grafana_admin_password" {
  description = "Senha admin Grafana (só state; acesso via port-forward S-08)"
  value       = try(random_password.grafana[0].result, null)
  sensitive   = true
}
