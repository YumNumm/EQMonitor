variable "project_id" {
  description = "Google Cloud Project ID"
  type        = string
}

variable "location" {
  description = "KMS location"
  type        = string
}

variable "key_ring_name" {
  description = "KMS key ring name"
  type        = string
}

variable "crypto_key_name" {
  description = "KMS crypto key name"
  type        = string
}

variable "decrypter_members" {
  description = "IAM members allowed to decrypt with the crypto key"
  type        = list(string)
}
