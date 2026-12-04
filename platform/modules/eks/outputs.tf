output "cluster_name" {
  value = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  value = aws_eks_cluster.this.endpoint
}

output "cluster_certificate_authority_data" {
  value = aws_eks_cluster.this.certificate_authority[0].data
}

output "cluster_security_group_id" {
  value = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "node_security_group_id" {
  value = aws_security_group.nodes.id
}

output "node_role_arn" {
  value = aws_iam_role.node.arn
}

output "node_role_name" {
  value = aws_iam_role.node.name
}

output "oidc_provider_arn" {
  value = aws_iam_openid_connect_provider.eks.arn
}

output "oidc_provider_url" {
  value = replace(aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")
}

output "kms_key_arn" {
  value = aws_kms_key.eks.arn
}

output "apps_node_group_name" {
  value = aws_eks_node_group.apps.node_group_name
}

output "worker_node_group_name" {
  value = aws_eks_node_group.worker.node_group_name
}

output "apps_asg_name" {
  description = "ASG do node group apps (NLB instance targets)"
  value       = aws_eks_node_group.apps.resources[0].autoscaling_groups[0].name
}

output "worker_asg_name" {
  value = aws_eks_node_group.worker.resources[0].autoscaling_groups[0].name
}
