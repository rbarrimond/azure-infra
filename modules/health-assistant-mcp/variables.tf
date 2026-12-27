variable "suffix" {
  type = string
}

variable "tenant_id" {
  type = string
}

variable "resource_url" {
  type = string
}

variable "allowed_client_application_ids" {
  type = list(string)
}

variable "allowed_user_object_ids" {
  type = list(string)
}
