# B13 / S-01 / T06 — HTTP API + JWT authorizer (issuer = URL do gateway) + x-client-ip.

resource "aws_apigatewayv2_api" "http" {
  name          = "${local.name}-http"
  protocol_type = "HTTP"
  description   = "FIAP X API Gateway (auth + video via VPC Link)"

  cors_configuration {
    allow_headers = ["authorization", "content-type", "x-amzn-trace-id", "x-correlation-id"]
    allow_methods = ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]
    allow_origins = ["*"]
    max_age       = 300
  }

  tags = local.tags
}

locals {
  api_endpoint = aws_apigatewayv2_api.http.api_endpoint
  x_client_ip_params = {
    "overwrite:header.x-client-ip" = "$context.identity.sourceIp"
  }
}

resource "aws_cloudwatch_log_group" "apigw" {
  name              = "/aws/apigateway/${local.name}-http"
  retention_in_days = 7
  tags              = local.tags
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.http.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    detailed_metrics_enabled = true
    throttling_burst_limit   = 100
    throttling_rate_limit    = 50
  }

  # B13: login com throttle mais restrito (burst 10 / rate 5)
  route_settings {
    route_key              = "POST /auth/login"
    throttling_burst_limit = 10
    throttling_rate_limit  = 5
  }

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.apigw.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      routeKey       = "$context.routeKey"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
      integrationErr = "$context.integrationErrorMessage"
    })
  }

  tags = local.tags

  depends_on = [aws_apigatewayv2_route.auth_public]
}

# A AWS valida a descoberta OIDC do issuer ao criar o authorizer; o issuer (T06)
# so responde depois do deploy do auth-service. Ligar enable_jwt_authorizer apos F8/F9.
resource "aws_apigatewayv2_authorizer" "jwt" {
  count = var.enable_jwt_authorizer ? 1 : 0

  api_id           = aws_apigatewayv2_api.http.id
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]
  name             = "jwt-fiapx"

  jwt_configuration {
    audience = [var.jwt_audience]
    issuer   = local.api_endpoint
  }
}

resource "aws_apigatewayv2_integration" "auth" {
  api_id               = aws_apigatewayv2_api.http.id
  integration_type     = "HTTP_PROXY"
  integration_uri      = aws_lb_listener.auth.arn
  integration_method   = "ANY"
  connection_type      = "VPC_LINK"
  connection_id        = aws_apigatewayv2_vpc_link.eks.id
  timeout_milliseconds = 30000

  request_parameters = local.x_client_ip_params
}

resource "aws_apigatewayv2_integration" "video" {
  api_id               = aws_apigatewayv2_api.http.id
  integration_type     = "HTTP_PROXY"
  integration_uri      = aws_lb_listener.video.arn
  integration_method   = "ANY"
  connection_type      = "VPC_LINK"
  connection_id        = aws_apigatewayv2_vpc_link.eks.id
  timeout_milliseconds = 30000

  request_parameters = local.x_client_ip_params
}

resource "aws_apigatewayv2_route" "auth_public" {
  for_each = toset([
    "POST /auth/register",
    "POST /auth/login",
    "POST /auth/refresh",
    "GET /.well-known/openid-configuration",
    "GET /.well-known/jwks.json",
  ])

  api_id    = aws_apigatewayv2_api.http.id
  route_key = each.key
  target    = "integrations/${aws_apigatewayv2_integration.auth.id}"
}

resource "aws_apigatewayv2_route" "auth_jwt" {
  for_each = var.enable_jwt_authorizer ? toset([
    "POST /auth/logout",
    "GET /auth/me",
  ]) : toset([])

  api_id             = aws_apigatewayv2_api.http.id
  route_key          = each.key
  target             = "integrations/${aws_apigatewayv2_integration.auth.id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.jwt[0].id
}

resource "aws_apigatewayv2_route" "videos_root" {
  count = var.enable_jwt_authorizer ? 1 : 0

  api_id             = aws_apigatewayv2_api.http.id
  route_key          = "ANY /videos"
  target             = "integrations/${aws_apigatewayv2_integration.video.id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.jwt[0].id
}

resource "aws_apigatewayv2_route" "videos_proxy" {
  count = var.enable_jwt_authorizer ? 1 : 0

  api_id             = aws_apigatewayv2_api.http.id
  route_key          = "ANY /videos/{proxy+}"
  target             = "integrations/${aws_apigatewayv2_integration.video.id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.jwt[0].id
}
