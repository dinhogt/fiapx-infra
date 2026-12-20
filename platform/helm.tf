# ADR-009 / ADR-011 — Cluster Autoscaler, KEDA, kube-prometheus-stack, Loki, Tempo, Alloy.
# Grafana: ClusterIP only (S-08). enable_helm_releases=false para plan parcial.

resource "random_password" "grafana" {
  count   = var.enable_helm_releases ? 1 : 0
  length  = 24
  special = false
}

resource "helm_release" "cluster_autoscaler" {
  count = var.enable_helm_releases ? 1 : 0

  name       = "cluster-autoscaler"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = "9.43.2"
  namespace  = "kube-system"

  set {
    name  = "autoDiscovery.clusterName"
    value = module.eks.cluster_name
  }
  set {
    name  = "awsRegion"
    value = var.aws_region
  }
  set {
    name  = "rbac.serviceAccount.create"
    value = "true"
  }
  set {
    name  = "rbac.serviceAccount.name"
    value = "cluster-autoscaler"
  }
  set {
    name  = "rbac.serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.cluster_autoscaler.arn
  }
  set {
    name  = "extraArgs.balance-similar-node-groups"
    value = "true"
  }
  set {
    name  = "extraArgs.skip-nodes-with-system-pods"
    value = "false"
  }

  depends_on = [module.eks, kubernetes_namespace_v1.fiapx]
}

resource "helm_release" "keda" {
  count = var.enable_helm_releases ? 1 : 0

  name       = "keda"
  repository = "https://kedacore.github.io/charts"
  chart      = "keda"
  version    = "2.16.1"
  namespace  = kubernetes_namespace_v1.keda.metadata[0].name

  # ScaledObject/TriggerAuthentication entram na ClusterRole admin (CD do worker).
  set {
    name  = "rbac.aggregateToDefaultRoles"
    value = "true"
  }

  depends_on = [module.eks]
}

resource "helm_release" "kube_prometheus_stack" {
  count = var.enable_helm_releases ? 1 : 0

  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = "67.11.0"
  namespace  = kubernetes_namespace_v1.observability.metadata[0].name

  set {
    name  = "grafana.service.type"
    value = "ClusterIP"
  }
  set {
    name  = "grafana.adminPassword"
    value = random_password.grafana[0].result
  }
  set {
    name  = "prometheus.prometheusSpec.retention"
    value = "3d"
  }
  set {
    name  = "alertmanager.enabled"
    value = "true"
  }

  depends_on = [module.eks]
}

resource "helm_release" "loki" {
  count = var.enable_helm_releases ? 1 : 0

  name       = "loki"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki"
  version    = "6.24.0"
  namespace  = kubernetes_namespace_v1.observability.metadata[0].name

  set {
    name  = "deploymentMode"
    value = "SingleBinary"
  }
  set {
    name  = "loki.auth_enabled"
    value = "false"
  }
  set {
    name  = "singleBinary.replicas"
    value = "1"
  }
  set {
    name  = "gateway.enabled"
    value = "false"
  }
  set {
    name  = "test.enabled"
    value = "false"
  }

  # Homolog efemera (D22): storage em filesystem/emptyDir, sem bucket S3 nem PVC.
  values = [yamlencode({
    loki = {
      commonConfig = { replication_factor = 1 }
      storage      = { type = "filesystem" }
      schemaConfig = {
        configs = [{
          from         = "2024-04-01"
          store        = "tsdb"
          object_store = "filesystem"
          schema       = "v13"
          index        = { prefix = "loki_index_", period = "24h" }
        }]
      }
    }
    singleBinary = {
      persistence       = { enabled = false }
      extraVolumes      = [{ name = "data", emptyDir = {} }]
      extraVolumeMounts = [{ name = "data", mountPath = "/var/loki" }]
    }
    chunksCache  = { enabled = false }
    resultsCache = { enabled = false }
    read         = { replicas = 0 }
    write        = { replicas = 0 }
    backend      = { replicas = 0 }
    lokiCanary   = { enabled = false }
  })]

  depends_on = [module.eks]
}

resource "helm_release" "tempo" {
  count = var.enable_helm_releases ? 1 : 0

  name       = "tempo"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "tempo"
  version    = "1.18.1"
  namespace  = kubernetes_namespace_v1.observability.metadata[0].name

  set {
    name  = "tempo.receivers.otlp.protocols.http.endpoint"
    value = "0.0.0.0:4318"
  }

  depends_on = [module.eks]
}

resource "helm_release" "alloy" {
  count = var.enable_helm_releases ? 1 : 0

  name       = "alloy"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "alloy"
  version    = "0.12.0"
  namespace  = kubernetes_namespace_v1.observability.metadata[0].name

  set {
    name  = "controller.type"
    value = "daemonset"
  }

  depends_on = [
    helm_release.loki,
    helm_release.tempo,
    helm_release.kube_prometheus_stack,
  ]
}
