resource "twc_vpc" "polite-chickadee-vpc" {
  name      = "Polite Chickadee VPC"
  subnet_v4 = "192.168.0.0/24"
  location  = "ru-3"
}

resource "twc_k8s_cluster" "polite-chickadee-cluster" {
  name           = "Polite Chickadee"
  project_id     = 3024923
  network_id     = twc_vpc.polite-chickadee-vpc.id
  network_driver = "calico"
  preset_id      = 1673
  version        = "v1.37.4+k0s.0"

  cluster_network_cidr {
    pods_network     = "10.244.0.0/16"
    services_network = "10.96.0.0/12"
  }

  maintenance_slot {
    type = "fixed_time"
    from = "02:00"
    to   = "05:00"
  }

  timeouts {
    create = "90m"
  }
}

resource "twc_k8s_node_group" "diligent-finch-node-group" {
  cluster_id        = twc_k8s_cluster.polite-chickadee-cluster.id
  name              = "Diligent Finch"
  node_count        = 2
  is_autoscaling    = false
  is_autohealing    = true
  public_ip_enabled = true

  configuration {
    configurator_id = 59
    disk            = 40960
    cpu             = 2
    ram             = 2048
  }

  timeouts {
    create = "90m"
  }
}