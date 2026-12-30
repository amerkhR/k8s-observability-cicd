terraform {
  required_version = "1.5.7"

  required_providers {
    twc = {
      source  = "timeweb-cloud/timeweb-cloud"
      version = "1.8.9"
    }
  }
}

provider "twc" {
  token = var.twc_token
}