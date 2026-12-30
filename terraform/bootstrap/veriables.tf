variable "twc_token" {
  type        = string
  sensitive   = true
  description = "API-токен Timeweb Cloud."
}

variable "bucket_name" {
  type    = string
  default = "observability-tfstate"
}