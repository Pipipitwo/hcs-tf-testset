# Variables
# Authentication
variable "region" {
  type = string
}

variable "vpc" {
  type = list(object({
    vpc_name                  = string
    vpc_cidr                  = string
    vpc_enterprise_project_id = optional(string)
    vpc_description           = optional(string)
    # Specifies the secondary CIDR blocks of the VPC.
    #vpc_tags        = optional(map(string))

    vpc_subnets = list(object({
      subnet_name = string
      subnet_cidr = string
      # 实际网关地址由 main.tf 用 cidrhost() 计算，此字段仅为兼容保留，可省略
      gateway_ip = optional(string)
      # Specifies the availability zone (AZ) to which the subnet belongs.
      # The value must be an existing AZ in the system. Changing this creates a new subnet.
      #subnet_availability_zone = optional(string)
      subnet_description = optional(string)
      #subnet_tags              = optional(map(string))
    }))
  }))
}
