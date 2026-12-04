# B14 / KEDA — IRSA por serviço (namespace fiapx).

locals {
  oidc_sub = {
    auth         = "system:serviceaccount:fiapx:auth-service"
    video        = "system:serviceaccount:fiapx:video-service"
    worker       = "system:serviceaccount:fiapx:video-worker"
    notification = "system:serviceaccount:fiapx:notification-service"
  }
}

data "aws_iam_policy_document" "irsa_assume" {
  for_each = local.oidc_sub

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    effect  = "Allow"
    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${module.eks.oidc_provider_url}:sub"
      values   = [each.value]
    }
    condition {
      test     = "StringEquals"
      variable = "${module.eks.oidc_provider_url}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "irsa" {
  for_each = local.oidc_sub

  name               = "${local.name}-${each.key}-irsa"
  assume_role_policy = data.aws_iam_policy_document.irsa_assume[each.key].json
  tags               = merge(local.tags, { Service = each.key })
}

resource "aws_iam_role_policy" "auth" {
  name = "${local.name}-auth-runtime"
  role = aws_iam_role.irsa["auth"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "PublishUserEvents"
        Effect   = "Allow"
        Action   = ["sns:Publish"]
        Resource = [aws_sns_topic.user_events.arn]
      },
      {
        Sid      = "ReadOwnSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
        Resource = [local.secret_arns.auth, local.secret_arns.jwt, local.secret_arns.redis]
      }
    ]
  })
}

resource "aws_iam_role_policy" "video" {
  name = "${local.name}-video-runtime"
  role = aws_iam_role.irsa["video"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3RawOutput"
        Effect = "Allow"
        Action = ["s3:PutObject", "s3:GetObject"]
        Resource = [
          "${local.videos_bucket_arn}/raw/*",
          "${local.videos_bucket_arn}/output/*",
        ]
      },
      {
        Sid      = "S3ListBucket"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = [local.videos_bucket_arn]
      },
      {
        Sid      = "SendProcess"
        Effect   = "Allow"
        Action   = ["sqs:SendMessage", "sqs:GetQueueUrl"]
        Resource = [aws_sqs_queue.this["video-process"].arn]
      },
      {
        Sid    = "ConsumeStatus"
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes", "sqs:GetQueueUrl",
          "sqs:ChangeMessageVisibility",
        ]
        Resource = [aws_sqs_queue.this["video-status-updates"].arn]
      },
      {
        Sid      = "ReadOwnSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
        Resource = [local.secret_arns.video, local.secret_arns.redis]
      }
    ]
  })
}

resource "aws_iam_role_policy" "worker" {
  name = "${local.name}-worker-runtime"
  role = aws_iam_role.irsa["worker"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "S3RawReadDelete"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:DeleteObject"]
        Resource = ["${local.videos_bucket_arn}/raw/*"]
      },
      {
        Sid      = "S3OutputWrite"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"]
        Resource = ["${local.videos_bucket_arn}/output/*"]
      },
      {
        Sid    = "ConsumeProcess"
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:ChangeMessageVisibility",
          "sqs:GetQueueAttributes", "sqs:GetQueueUrl",
        ]
        Resource = [aws_sqs_queue.this["video-process"].arn]
      },
      {
        Sid      = "PublishVideoEvents"
        Effect   = "Allow"
        Action   = ["sns:Publish"]
        Resource = [aws_sns_topic.video_events.arn]
      },
      {
        Sid      = "ReadOwnSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
        Resource = [local.secret_arns.worker]
      }
    ]
  })
}

resource "aws_iam_role_policy" "notification" {
  name = "${local.name}-notification-runtime"
  role = aws_iam_role.irsa["notification"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Sid    = "ConsumeQueues"
          Effect = "Allow"
          Action = [
            "sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes",
            "sqs:GetQueueUrl", "sqs:ChangeMessageVisibility",
          ]
          Resource = [
            aws_sqs_queue.this["notifications"].arn,
            aws_sqs_queue.this["user-contacts"].arn,
          ]
        },
        {
          Sid      = "ReadOwnSecret"
          Effect   = "Allow"
          Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
          Resource = [local.secret_arns.notification]
        }
      ],
      [
        {
          Sid      = "SesSend"
          Effect   = "Allow"
          Action   = ["ses:SendEmail", "ses:SendRawEmail"]
          Resource = var.ses_from_email != "" ? ["arn:aws:ses:${var.aws_region}:${local.account_id}:identity/${var.ses_from_email}"] : ["*"]
        }
      ]
    )
  })
}

# Cluster Autoscaler IRSA
data "aws_iam_policy_document" "cluster_autoscaler_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    effect  = "Allow"
    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${module.eks.oidc_provider_url}:sub"
      values   = ["system:serviceaccount:kube-system:cluster-autoscaler"]
    }
    condition {
      test     = "StringEquals"
      variable = "${module.eks.oidc_provider_url}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "cluster_autoscaler" {
  name               = "${local.name}-cluster-autoscaler"
  assume_role_policy = data.aws_iam_policy_document.cluster_autoscaler_assume.json
  tags               = local.tags
}

resource "aws_iam_role_policy" "cluster_autoscaler" {
  name = "${local.name}-ca"
  role = aws_iam_role.cluster_autoscaler.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:DescribeTags",
          "ec2:DescribeImages",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeLaunchTemplateVersions",
          "ec2:GetInstanceTypesFromInstanceRequirements",
          "eks:DescribeNodegroup",
        ]
        Resource = ["*"]
      },
      {
        Effect = "Allow"
        Action = [
          "autoscaling:SetDesiredCapacity",
          "autoscaling:TerminateInstanceInAutoScalingGroup",
        ]
        Resource = ["*"]
        Condition = {
          StringEquals = {
            "aws:ResourceTag/k8s.io/cluster-autoscaler/${module.eks.cluster_name}" = "owned"
          }
        }
      }
    ]
  })
}
