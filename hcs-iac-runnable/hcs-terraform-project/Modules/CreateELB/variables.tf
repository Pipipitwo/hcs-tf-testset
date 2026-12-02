variable "vpc_id" {
  type = string
}

variable "vpc_subnet_id" {
  type = string
}

variable "ipv4_eip_id" {
  type = string
}


# Elb
variable "elb" {
  type = list(object({
    name              = string
    description       = string
    cross_vpc_backend = optional(bool)
    l4_flavor_id      = optional(string)
    l7_flavor_id      = optional(string)

    elb_listener = list(object({
      listener_name             = string
      listener_description      = optional(string)
      listener_protocol         = string
      listener_port             = number
      listener_idle_timeout     = optional(number)
      listener_request_timeout  = optional(number)
      listener_response_timeout = optional(number)
    }))

    elb_pool = list(object({
      pool_name          = string
      pool_protocol      = string
      pool_listener_name = string
      pool_lb_method     = string
    }))
  }))
}

variable "elb_members" {
  type = map(list(object({
    member_name   = string
    pool_name     = string
    address       = string
    protocol_port = number
    subnet_id     = string
  })))
  default = {}
}
