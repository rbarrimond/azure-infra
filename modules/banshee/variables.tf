variable "access" {
  type = object({
    user_object_ids        = set(string)
    client_application_ids = set(string)
  })
}
variable "suffix" { type = string }
variable "tenant_id" { type = string }
variable "resource_group_name" { type = string }
variable "key_vault_id" { type = string }
variable "gateway_secret_id" { type = string }
variable "function_name" { type = string }
variable "function_host" { type = string }
variable "apim_id" { type = string }
variable "apim_name" { type = string }
variable "gateway_url" { type = string }
variable "metadata_api" { type = string }
