output "bucket_full_name" {
  description = "Имя бакета для backend \"s3\" в terraform/live."
  value       = twc_s3_bucket.tfstate.full_name
}

output "bucket_hostname" {
  description = "S3 endpoint бакета."
  value       = twc_s3_bucket.tfstate.hostname
}

output "access_key" {
  description = "Ключ доступа к бакету."
  value       = twc_s3_bucket.tfstate.access_key
  sensitive   = true
}

output "secret_key" {
  description = "Секрет бакета."
  value       = twc_s3_bucket.tfstate.secret_key
  sensitive   = true
}