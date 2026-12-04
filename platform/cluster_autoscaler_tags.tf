# Tags no ASG exigidas pelo Cluster Autoscaler (D33).

locals {
  ca_asg_tags = {
    "k8s.io/cluster-autoscaler/enabled"                    = "true"
    "k8s.io/cluster-autoscaler/${module.eks.cluster_name}" = "owned"
  }
}

resource "aws_autoscaling_group_tag" "apps" {
  for_each = local.ca_asg_tags

  autoscaling_group_name = module.eks.apps_asg_name

  tag {
    key                 = each.key
    value               = each.value
    propagate_at_launch = true
  }
}

resource "aws_autoscaling_group_tag" "worker" {
  for_each = local.ca_asg_tags

  autoscaling_group_name = module.eks.worker_asg_name

  tag {
    key                 = each.key
    value               = each.value
    propagate_at_launch = true
  }
}
