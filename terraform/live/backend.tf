terraform {
  backend "s3" {
    endpoint = "https://s3.twcstorage.ru"
    region   = "ru-1"
    bucket   = "observability-tfstate"
    key      = "live/terraform.tfstate"

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    force_path_style            = true
  }
}