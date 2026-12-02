# Variables


variable "network_acl" {
  type = map(object({
    acl_name        = string
    acl_description = optional(string)
    acl_subnets     = optional(list(string))

    acl_inbound_rule = optional(list(object({
      name                     = string
      description              = optional(string)
      action                   = string
      protocol                 = string
      source_ip_addresses      = optional(list(string))
      source_ports             = optional(list(string))
      destination_ip_addresses = optional(list(string))
      destination_ports        = optional(list(string))
      enabled                  = bool
    })), [])

    acl_outbound_rule = optional(list(object({
      name                     = string
      description              = optional(string)
      action                   = string
      protocol                 = string
      source_ip_addresses      = optional(list(string))
      source_ports             = optional(list(string))
      destination_ip_addresses = optional(list(string))
      destination_ports        = optional(list(string))
      enabled                  = bool
    })), [])

  }))
}
