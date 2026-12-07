variable "project_id" {
  description = "Google Cloud Project ID"
  type        = string
}

variable "bucket_name" {
  description = "Cloud Storage bucket name for the OpenTofu state"
  type        = string
}

variable "location" {
  description = "Cloud Storage bucket location"
  type        = string
}
