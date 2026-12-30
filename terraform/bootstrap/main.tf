data "twc_s3_preset" "hot" {
  location      = "ru-1"
  storage_class = "cold"
  disk          = 1 * 1024
}

resource "twc_s3_bucket" "tfstate" {
  name        = var.bucket_name
  type        = "private"
  preset_id   = data.twc_s3_preset.hot.id
  description = "Terraform state for the observability project"
}