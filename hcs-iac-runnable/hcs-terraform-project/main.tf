# ---------------------------------------------------------------------------
# 模块编排
#
# 依赖关系：
#   CreateVpcAndSubnets ──┬─→ CreateECS ──→ (EVS 挂载)
#                         ├─→ CreateELB
#                         ├─→ CreateNatGatewayAndRule
#                         └─→ CreateACLAndRule（ACL 绑定子网）
#   CreateSecgroupAndRule ─→ CreateECS
#   CreateEIP ─────────────→ CreateELB / CreateNatGatewayAndRule
#
# tfvars 中只填「名称」（子网名 / 安全组名 / EIP 键 / ECS 实例名），
# 由下面的 locals 解析成运行期才存在的资源 ID，避免手抄 ID。
# ---------------------------------------------------------------------------

locals {
  # ACL 绑定子网：子网名 -> 子网 ID
  network_acl = {
    for acl_key, acl in var.network_acl : acl_key => merge(acl, {
      acl_subnets = [
        for subnet_name in acl.acl_subnet_names :
        module.CreateVpcAndSubnets.vpc_subnet_infos[subnet_name].id
      ]
    })
  }

  # EVS 挂载：ECS 实例名 -> 实例 ID
  evs = {
    for evs_key, volume in var.evs : evs_key => merge(volume, {
      attachment = [
        for att in volume.attachment : {
          instance_id = module.CreateECS.ecs_infos[att.instance_name].id
          device      = att.device
        }
      ]
    })
  }

  # ELB 后端成员：子网名 -> 子网 ID
  elb_members = {
    for pool_key, members in var.elb_members : pool_key => [
      for member in members : merge(member, {
        subnet_id = module.CreateVpcAndSubnets.vpc_subnet_infos[member.subnet_name].id
      })
    ]
  }

  # NAT 规则：EIP 键 -> EIP ID，子网名 -> 子网 ID
  nat_gateway = {
    for nat_key, gateway in var.nat_gateway : nat_key => merge(gateway, {
      snat_rule = [
        for rule in gateway.snat_rule : merge(rule, {
          floating_ip_id = module.CreateEIP.eip_infos[rule.eip_key].id
          subnet_id      = module.CreateVpcAndSubnets.vpc_subnet_infos[rule.subnet_name].id
        })
      ]
      dnat_rule = [
        for rule in gateway.dnat_rule : merge(rule, {
          floating_ip_id = module.CreateEIP.eip_infos[rule.eip_key].id
        })
      ]
    })
  }
}


module "CreateVpcAndSubnets" {
  source = "./Modules/CreateVpcAndSubnets"

  region = var.region
  vpc    = var.vpc
}

module "CreateSecgroupAndRule" {
  source = "./Modules/CreateSecgroupAndRule"

  networking_secgroup = var.networking_secgroup
}

module "CreateEIP" {
  source = "./Modules/CreateEIP"

  eip = var.eip
}


module "CreateELB" {
  source = "./Modules/CreateELB"

  vpc_id        = module.CreateVpcAndSubnets.vpc_infos[var.elb_vpc_name].id
  vpc_subnet_id = module.CreateVpcAndSubnets.vpc_subnet_infos[var.elb_subnet_name].id
  ipv4_eip_id   = module.CreateEIP.eip_infos[var.elb_eip_key].id
  elb           = var.elb
  elb_members   = local.elb_members
}

module "CreateNatGatewayAndRule" {
  source = "./Modules/CreateNatGatewayAndRule"

  vpc_id        = module.CreateVpcAndSubnets.vpc_infos[var.nat_vpc_name].id
  vpc_subnet_id = module.CreateVpcAndSubnets.vpc_subnet_infos[var.nat_subnet_name].id
  nat_gateway   = local.nat_gateway
}


module "CreateACLAndRule" {
  source = "./Modules/CreateACLAndRule"

  network_acl = local.network_acl
}

module "CreateECS" {
  source = "./Modules/CreateECS"

  subnet_infos         = module.CreateVpcAndSubnets.vpc_subnet_infos
  security_group_infos = module.CreateSecgroupAndRule.security_group_infos
  ecs_instances        = var.ecs_instances
}


module "CreateEVS" {
  source = "./Modules/CreateEVS"

  region = var.region
  evs    = local.evs
}
