variable "access" {
  type = object({
    user_object_ids        = set(string)
    client_application_ids = set(string)
  })
}
variable "suffix" { type = string }
variable "tenant_id" { type = string }
variable "resource_url" { type = string }
