output "vpc_infos" {
  description = "VPC 信息（键为 vpc_name）"
  value       = module.CreateVpcAndSubnets.vpc_infos
}

output "vpc_subnet_infos" {
  description = "子网信息（键为 subnet_name）"
  value       = module.CreateVpcAndSubnets.vpc_subnet_infos
}

output "security_group_infos" {
  description = "安全组信息（键为 secgroup_name）"
  value = {
    for k, v in module.CreateSecgroupAndRule.security_group_infos : k => {
      id   = v.id
      name = v.name
    }
  }
}

output "eip_infos" {
  description = "EIP 信息（键为 eip 映射的键）"
  value       = module.CreateEIP.eip_infos
}

output "network_acl_infos" {
  description = "网络 ACL 信息"
  value       = module.CreateACLAndRule.network_acl_infos
}

output "ecs_infos" {
  description = "ECS 信息（含私网 IP，可直接用于 elb_members.address）"
  value       = module.CreateECS.ecs_infos
}

output "evs_infos" {
  description = "EVS 云硬盘信息"
  value       = module.CreateEVS.evs_infos
}

output "evs_attachment_infos" {
  description = "EVS 挂载关系"
  value       = module.CreateEVS.evs_attachment_infos
}

output "elb_infos" {
  description = "ELB 信息"
  value       = module.CreateELB.elb_infos
}

output "elb_pool_infos" {
  description = "ELB 后端组信息"
  value       = module.CreateELB.elb_pool_infos
}

output "nat_gateway_infos" {
  description = "NAT 网关信息"
  value       = module.CreateNatGatewayAndRule.nat_gateway_infos
}
