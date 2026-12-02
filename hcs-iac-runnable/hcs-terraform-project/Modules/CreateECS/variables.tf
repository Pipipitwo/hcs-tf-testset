variable "subnet_infos" {
  description = "subnet information mapping (name -> ID)"
  type        = map(any)
}

variable "security_group_infos" {
  description = "Security group information mapping (name -> ID)"
  type        = map(any)
}

variable "ecs_instances" {
  type = map(object({
    name                        = string
    flavor_id                   = string
    image_id                    = string
    security_group_names        = list(string)
    vpc_subnet_name             = string
    availability_zone           = string
    system_disk_type            = optional(string)
    system_disk_size            = optional(number)
    delete_disks_on_termination = optional(bool, false)
    delete_eip_on_termination   = optional(bool, true)
    enterprise_project_id       = optional(string)
    power_action                = optional(string)
  }))
  default = {}
}
