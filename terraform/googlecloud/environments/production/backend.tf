terraform {
  backend "gcs" {
    bucket = "eqmonitor-main-tfstate"
    prefix = "googlecloud/production"
  }
}
