# Authentication

variable "eip" {
  type = map(object({
    eip_name            = string
    eip_region          = optional(string)
    publicip_type       = optional(string)
    publicip_ip_address = optional(string)

    bandwidth_share_type = string
    bandwidth_name       = optional(string)
    bandwidth_size       = optional(number)
    # hcs_vpc_eip.bandwidth.id 在 provider schema 中为 string（带宽 ID），不是 number
    bandwidth_id          = optional(string)
    enterprise_project_id = optional(string)
  }))
}
