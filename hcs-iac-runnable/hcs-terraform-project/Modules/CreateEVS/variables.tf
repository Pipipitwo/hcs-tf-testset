variable "region" {
  type    = string
  default = ""
}

variable "evs" {
  type = map(object({
    evs_name              = string
    availability_zone     = string
    size                  = number
    volume_type           = string
    description           = optional(string)
    enterprise_project_id = optional(string)
    attachment = optional(list(object({
      instance_id = string
      device      = string
    })), [])
  }))
}
