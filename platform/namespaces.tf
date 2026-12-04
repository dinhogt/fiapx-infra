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
