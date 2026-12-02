# Variables

variable "vpc_id" {
  type = string
}

variable "vpc_subnet_id" {
  type = string
}


variable "nat_gateway" {
  type = map(object({
    nat_name        = string
    nat_description = optional(string)
    # hcs_nat_gateway.spec 在 provider schema 中为 string（如 "1"/"2"/"3"/"4"）
    spec = string

    snat_rule = optional(list(object({
      name           = string
      floating_ip_id = string
      subnet_id      = string
      description    = optional(string)
    })), [])

    dnat_rule = optional(list(object({
      name                        = string
      floating_ip_id              = string
      port_id                     = optional(string)
      protocol                    = string
      internal_service_port_range = optional(string)
      external_service_port_range = optional(string)
      description                 = optional(string)
    })), [])
  }))
}
