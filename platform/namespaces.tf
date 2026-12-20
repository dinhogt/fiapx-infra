resource "kubernetes_namespace_v1" "fiapx" {
  metadata {
    name = "fiapx"
    labels = {
      "app.kubernetes.io/part-of" = "fiapx"
    }
  }

  depends_on = [module.eks]
}

resource "kubernetes_namespace_v1" "observability" {
  metadata {
    name = "observability"
  }

  depends_on = [module.eks]
}

resource "kubernetes_namespace_v1" "keda" {
  metadata {
    name = "keda"
  }

  depends_on = [module.eks]
}

# CD dos servicos (B15): role admin do Kubernetes so no namespace fiapx.
resource "kubernetes_role_binding_v1" "fiapx_deployers" {
  metadata {
    name      = "fiapx-deployers-admin"
    namespace = kubernetes_namespace_v1.fiapx.metadata[0].name
  }
  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "admin"
  }
  subject {
    kind      = "Group"
    name      = "fiapx-deployers"
    api_group = "rbac.authorization.k8s.io"
  }
}
