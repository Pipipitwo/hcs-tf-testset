# ===========================================================================
# 认证
# ===========================================================================
variable "region" {
  type        = string
  description = "资源所在区域，例如 cn-north-4"
}

variable "project_name" {
  type        = string
  description = "项目名称（HCS 场景），可留空"
  default     = ""
}

variable "cloud" {
  type        = string
  description = "云平台标识（HCS 场景），可留空"
  default     = ""
}

variable "access_key" {
  type        = string
  description = "AK，建议用环境变量 TF_VAR_access_key 注入"
  default     = ""
  sensitive   = true
}

variable "secret_key" {
  type        = string
  description = "SK，建议用环境变量 TF_VAR_secret_key 注入"
  default     = ""
  sensitive   = true
}

variable "insecure" {
  type        = bool
  description = "是否跳过 TLS 证书校验（自建 HCS 常用 true）"
  default     = true
}

# ===========================================================================
# VPC 与子网
# ===========================================================================
variable "vpc" {
  type = list(object({
    vpc_name                  = string
    vpc_cidr                  = string
    vpc_enterprise_project_id = optional(string)
    vpc_description           = optional(string)

    vpc_subnets = list(object({
      subnet_name        = string
      subnet_cidr        = string
      gateway_ip         = optional(string)
      subnet_description = optional(string)
    }))
  }))
  description = "VPC 及其子网列表"
}

# ===========================================================================
# 安全组
# ===========================================================================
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
  description = "安全组及其规则列表"
}

# ===========================================================================
# 弹性公网 IP
# ===========================================================================
variable "eip" {
  type = map(object({
    eip_name              = string
    eip_region            = optional(string)
    publicip_type         = optional(string)
    publicip_ip_address   = optional(string)
    bandwidth_share_type  = string
    bandwidth_name        = optional(string)
    bandwidth_size        = optional(number)
    bandwidth_id          = optional(string)
    enterprise_project_id = optional(string)
  }))
  description = "EIP 映射，键用于其它模块引用"
}

# ===========================================================================
# 网络 ACL
# ===========================================================================
variable "network_acl" {
  type = map(object({
    acl_name         = string
    acl_description  = optional(string)
    acl_subnet_names = optional(list(string), [])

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
  description = "网络 ACL 映射；acl_subnet_names 引用 vpc 中定义的子网名"
  default     = {}
}

# ===========================================================================
# ECS 云主机
# ===========================================================================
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
  description = "ECS 映射；security_group_names 引用安全组名，vpc_subnet_name 引用子网名"
  default     = {}
}

# ===========================================================================
# EVS 云硬盘
# ===========================================================================
variable "evs" {
  type = map(object({
    evs_name              = string
    availability_zone     = string
    size                  = number
    volume_type           = string
    description           = optional(string)
    enterprise_project_id = optional(string)

    attachment = optional(list(object({
      instance_name = string
      device        = string
    })), [])
  }))
  description = "EVS 映射；attachment.instance_name 引用 ecs_instances 的键"
  default     = {}
}

# ===========================================================================
# ELB 负载均衡
# ===========================================================================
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
  description = "ELB 列表（含监听器与后端组）"
  default     = []
}

variable "elb_members" {
  type = map(list(object({
    member_name   = string
    pool_name     = string
    address       = string
    protocol_port = number
    subnet_name   = string
  })))
  description = "ELB 后端成员，键为 pool_name；subnet_name 引用子网名"
  default     = {}
}

# ===========================================================================
# NAT 网关
# ===========================================================================
variable "nat_gateway" {
  type = map(object({
    nat_name        = string
    nat_description = optional(string)
    spec            = string

    snat_rule = optional(list(object({
      name        = string
      eip_key     = string
      subnet_name = string
      description = optional(string)
    })), [])

    dnat_rule = optional(list(object({
      name                        = string
      eip_key                     = string
      port_id                     = optional(string)
      protocol                    = string
      internal_service_port_range = optional(string)
      external_service_port_range = optional(string)
      description                 = optional(string)
    })), [])
  }))
  description = "NAT 网关映射；规则中 eip_key 引用 eip 键，subnet_name 引用子网名"
  default     = {}
}

# ===========================================================================
# 编排锚点：把「单个」子网 / EIP 关联到 ELB 与 NAT（模块接口是标量）
# ===========================================================================
variable "elb_vpc_name" {
  type        = string
  description = "ELB 所属 VPC 名（引用 vpc.vpc_name）"
}

variable "elb_subnet_name" {
  type        = string
  description = "ELB 的 VIP 子网名（引用 vpc_subnets.subnet_name）"
}

variable "elb_eip_key" {
  type        = string
  description = "ELB 绑定的 EIP 键（引用 eip 的键）"
}

variable "nat_vpc_name" {
  type        = string
  description = "NAT 网关所属 VPC 名"
}

variable "nat_subnet_name" {
  type        = string
  description = "NAT 网关所在子网名"
}
