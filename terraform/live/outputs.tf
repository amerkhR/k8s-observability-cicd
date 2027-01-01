output "vpc_id" {
  description = "ID сети кластера."
  value       = twc_vpc.polite-chickadee-vpc.id
}

output "cluster_id" {
  description = "ID кластера."
  value       = twc_k8s_cluster.polite-chickadee-cluster.id
}

output "cluster_status" {
  description = "Статус кластера k8s по API Timeweb."
  value       = twc_k8s_cluster.polite-chickadee-cluster.status
}

output "kubeconfig" {
  description = "Kubeconfig кластера."
  value       = twc_k8s_cluster.polite-chickadee-cluster.kubeconfig
  sensitive   = true
}