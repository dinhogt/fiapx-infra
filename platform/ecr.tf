locals {
  ecr_repos = toset([
    "fiapx-auth-service",
    "fiapx-video-service",
    "fiapx-video-worker",
    "fiapx-notification-service",
  ])
}

resource "aws_ecr_repository" "svc" {
  for_each = local.ecr_repos

  name                 = each.key
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = merge(local.tags, { Service = each.key })
}

resource "aws_ecr_lifecycle_policy" "svc" {
  for_each = local.ecr_repos

  repository = aws_ecr_repository.svc[each.key].name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
