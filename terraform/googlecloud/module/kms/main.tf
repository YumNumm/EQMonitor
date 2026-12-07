resource "google_project_service" "cloudkms_service" {
  project = var.project_id
  service = "cloudkms.googleapis.com"
}

resource "google_kms_key_ring" "secrets" {
  project    = var.project_id
  name       = var.key_ring_name
  location   = var.location
  depends_on = [google_project_service.cloudkms_service]
}

resource "google_kms_crypto_key" "secrets" {
  name     = var.crypto_key_name
  key_ring = google_kms_key_ring.secrets.id
  purpose  = "ENCRYPT_DECRYPT"

  version_template {
    algorithm        = "GOOGLE_SYMMETRIC_ENCRYPTION"
    protection_level = "SOFTWARE"
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_kms_crypto_key_iam_member" "decrypter" {
  for_each      = toset(var.decrypter_members)
  crypto_key_id = google_kms_crypto_key.secrets.id
  role          = "roles/cloudkms.cryptoKeyDecrypter"
  member        = each.value
}

output "crypto_key_id" {
  value = google_kms_crypto_key.secrets.id
}
