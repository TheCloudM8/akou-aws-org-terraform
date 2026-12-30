variable "region" {
  description = "Region for the backend bucket and default provider."
  type        = string
  default     = "us-east-1"
}

variable "backend_bucket_prefix" {
  description = "Prefix for the generated, globally-unique backend bucket name."
  type        = string
  default     = "example-tfstate"
}
