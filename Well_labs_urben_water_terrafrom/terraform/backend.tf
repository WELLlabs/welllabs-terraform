terraform {
  backend "s3" {
    bucket  = "well-labs-urban-water-terraform-state"
    region  = "ap-south-1"
    encrypt = true
  }
}
