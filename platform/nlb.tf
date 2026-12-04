# D29 / B13 — NLB interno, target type instance → NodePorts 30081/30082.

resource "aws_security_group" "vpclink" {
  name        = "${local.name}-vpclink"
  description = "ENIs do VPC Link HTTP API"
  vpc_id      = local.vpc_id

  egress {
    description = "All egress"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${local.name}-vpclink" })
}

resource "aws_security_group_rule" "nodes_from_vpclink" {
  type                     = "ingress"
  from_port                = 30081
  to_port                  = 30082
  protocol                 = "tcp"
  security_group_id        = module.eks.node_security_group_id
  source_security_group_id = aws_security_group.vpclink.id
  description              = "NodePorts from VPC Link ENIs"
}

resource "aws_lb" "eks" {
  name                             = "${local.name}-nlb"
  load_balancer_type               = "network"
  internal                         = true
  subnets                          = local.private_subnet_ids
  enable_cross_zone_load_balancing = true
  enable_deletion_protection       = false # destroy entre sessões (D22)

  tags = local.tags
}

resource "aws_lb_target_group" "auth" {
  name        = "${local.name}-auth"
  port        = 30081
  protocol    = "TCP"
  vpc_id      = local.vpc_id
  target_type = "instance"

  health_check {
    protocol            = "TCP"
    port                = "30081"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 10
  }

  tags = merge(local.tags, { Service = "auth" })
}

resource "aws_lb_target_group" "video" {
  name        = "${local.name}-video"
  port        = 30082
  protocol    = "TCP"
  vpc_id      = local.vpc_id
  target_type = "instance"

  health_check {
    protocol            = "TCP"
    port                = "30082"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 10
  }

  tags = merge(local.tags, { Service = "video" })
}

resource "aws_lb_listener" "auth" {
  load_balancer_arn = aws_lb.eks.arn
  port              = 8081
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.auth.arn
  }
}

resource "aws_lb_listener" "video" {
  load_balancer_arn = aws_lb.eks.arn
  port              = 8082
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.video.arn
  }
}

# Anexa ASG do node group apps aos TGs (target type instance / D29).
# Nome do ASG vem do próprio node group (evita data source vazio no 1º apply).
resource "aws_autoscaling_attachment" "auth" {
  autoscaling_group_name = module.eks.apps_asg_name
  lb_target_group_arn    = aws_lb_target_group.auth.arn
}

resource "aws_autoscaling_attachment" "video" {
  autoscaling_group_name = module.eks.apps_asg_name
  lb_target_group_arn    = aws_lb_target_group.video.arn
}

resource "aws_apigatewayv2_vpc_link" "eks" {
  name               = "${local.name}-vpclink"
  security_group_ids = [aws_security_group.vpclink.id]
  subnet_ids         = local.private_subnet_ids
  tags               = local.tags
}
