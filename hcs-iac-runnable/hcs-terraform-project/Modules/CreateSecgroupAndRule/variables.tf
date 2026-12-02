# Variables
variable "networking_secgroup" {
  type = list(object({
    secgroup_name        = string
    secgroup_description = optional(string)

    secgroup_rule = list(object({
      rule_name             = string
      rule_direction        = string
      rule_ethertype        = string
      rule_protocol         = optional(string)
      rule_port_range_min   = optional(number)
      rule_port_range_max   = optional(number)
      rule_remote_ip_prefix = optional(string)
    }))
  }))
}
