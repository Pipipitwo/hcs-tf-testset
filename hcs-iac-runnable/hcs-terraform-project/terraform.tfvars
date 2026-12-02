# ===========================================================================
# 认证信息
# region 必填；AK/SK 建议用环境变量注入，不要提交到仓库：
#   export TF_VAR_access_key=xxx
#   export TF_VAR_secret_key=xxx
# ===========================================================================
region       = "cn-north-4"
project_name = ""
cloud        = ""
access_key   = ""
secret_key   = ""

# ===========================================================================
# VPC 与子网
# ===========================================================================
vpc = [
  {
    vpc_name        = "vpc-demo"
    vpc_cidr        = "192.168.0.0/16"
    vpc_description = "demo vpc"

    vpc_subnets = [
      {
        subnet_name = "subnet-web"
        subnet_cidr = "192.168.1.0/24"
      },
      {
        subnet_name = "subnet-app"
        subnet_cidr = "192.168.2.0/24"
      },
    ]
  },
]

# ===========================================================================
# 安全组
# ===========================================================================
networking_secgroup = [
  {
    secgroup_name        = "sg-web"
    secgroup_description = "web security group"

    secgroup_rule = [
      {
        rule_name             = "allow-ssh"
        rule_direction        = "ingress"
        rule_ethertype        = "IPv4"
        rule_protocol         = "tcp"
        rule_port_range_min   = 22
        rule_port_range_max   = 22
        rule_remote_ip_prefix = "0.0.0.0/0"
      },
      {
        rule_name             = "allow-http"
        rule_direction        = "ingress"
        rule_ethertype        = "IPv4"
        rule_protocol         = "tcp"
        rule_port_range_min   = 80
        rule_port_range_max   = 80
        rule_remote_ip_prefix = "0.0.0.0/0"
      },
      {
        rule_name             = "allow-icmp"
        rule_direction        = "ingress"
        rule_ethertype        = "IPv4"
        rule_protocol         = "icmp"
        rule_remote_ip_prefix = "0.0.0.0/0"
      },
    ]
  },
]

# ===========================================================================
# EIP：ELB 与 NAT 各用一个，避免同一 EIP 被两处绑定
# ===========================================================================
eip = {
  eip-web = {
    eip_name             = "eip-web"
    publicip_type        = "5_bgp"
    bandwidth_share_type = "PER"
    bandwidth_name       = "bw-web"
    bandwidth_size       = 5
  }
  eip-nat = {
    eip_name             = "eip-nat"
    publicip_type        = "5_bgp"
    bandwidth_share_type = "PER"
    bandwidth_name       = "bw-nat"
    bandwidth_size       = 5
  }
}

# ===========================================================================
# 网络 ACL
# ===========================================================================
network_acl = {
  acl-web = {
    acl_name         = "acl-web"
    acl_description  = "web subnet acl"
    acl_subnet_names = ["subnet-web"]

    acl_inbound_rule = [
      {
        name                = "allow-http-in"
        action              = "allow"
        protocol            = "tcp"
        source_ip_addresses = ["0.0.0.0/0"]
        destination_ports   = ["80"]
        enabled             = true
      },
      {
        name                = "allow-ssh-in"
        action              = "allow"
        protocol            = "tcp"
        source_ip_addresses = ["0.0.0.0/0"]
        destination_ports   = ["22"]
        enabled             = true
      },
    ]

    acl_outbound_rule = [
      {
        name                     = "allow-all-out"
        action                   = "allow"
        protocol                 = "tcp"
        destination_ip_addresses = ["0.0.0.0/0"]
        destination_ports        = ["1-65535"]
        enabled                  = true
      },
    ]
  }
}

# ===========================================================================
# ECS
# TODO: flavor_id / image_id 必须替换为你环境里真实存在的值，否则 plan/apply 会失败
# ===========================================================================
ecs_instances = {
  ecs-web = {
    name                 = "ecs-web"
    flavor_id            = "s6.large.2"
    image_id             = "replace-with-real-image-id"
    security_group_names = ["sg-web"]
    vpc_subnet_name      = "subnet-web"
    availability_zone    = "cn-north-4a"
    system_disk_type     = "SSD"
    system_disk_size     = 40
  }
}

# ===========================================================================
# EVS：挂载到 ecs-web
# ===========================================================================
evs = {
  evs-data = {
    evs_name          = "evs-data"
    availability_zone = "cn-north-4a"
    size              = 100
    volume_type       = "SSD"
    description       = "data volume"

    attachment = [
      {
        instance_name = "ecs-web"
        device        = "/dev/vdb"
      },
    ]
  }
}

# ===========================================================================
# ELB
# TODO: 独享型 ELB 需要真实的 l4/l7 flavor id，留空在部分环境会被 API 拒绝
# ===========================================================================
elb = [
  {
    name              = "elb-web"
    description       = "web load balancer"
    cross_vpc_backend = false

    elb_listener = [
      {
        listener_name        = "listener-http"
        listener_description = "http listener"
        listener_protocol    = "HTTP"
        listener_port        = 80
      },
    ]

    elb_pool = [
      {
        pool_name          = "pool-web"
        pool_protocol      = "HTTP"
        pool_listener_name = "listener-http"
        pool_lb_method     = "ROUND_ROBIN"
      },
    ]
  },
]

# TODO: address 应为后端 ECS 的真实私网 IP（ecs_infos 输出里的 private_ip）
elb_members = {
  pool-web = [
    {
      member_name   = "member-web-1"
      pool_name     = "pool-web"
      address       = "192.168.1.10"
      protocol_port = 80
      subnet_name   = "subnet-web"
    },
  ]
}

# ===========================================================================
# NAT 网关
# TODO: dnat_rule 的 port_id 需要后端 ECS 的网卡 port id，留空表示暂不创建 DNAT
# ===========================================================================
nat_gateway = {
  nat-main = {
    nat_name        = "nat-main"
    nat_description = "main nat gateway"
    spec            = "1"

    snat_rule = [
      {
        name        = "snat-app"
        eip_key     = "eip-nat"
        subnet_name = "subnet-app"
        description = "app subnet outbound"
      },
    ]

    dnat_rule = []
  }
}

# ===========================================================================
# 编排锚点
# ===========================================================================
elb_vpc_name    = "vpc-demo"
elb_subnet_name = "subnet-web"
elb_eip_key     = "eip-web"

nat_vpc_name    = "vpc-demo"
nat_subnet_name = "subnet-web"
