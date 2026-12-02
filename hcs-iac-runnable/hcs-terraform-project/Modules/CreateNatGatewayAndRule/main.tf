# Manages a Dedicated Load Balancer resource
# Loadbalancer With Existing EIP


# Local variable
locals {
  flat_snat_rule = flatten([
    for nat_key, nat_gateway_object in var.nat_gateway : [
      for rule_object in nat_gateway_object.snat_rule : {
        snat_rule_key  = "${nat_key}_${rule_object.name}"
        nat_key        = nat_key
        floating_ip_id = rule_object.floating_ip_id
        subnet_id      = rule_object.subnet_id
        description    = rule_object.description
      }
    ]
  ])
}


# Local variable
locals {
  flat_dnat_rule = flatten([
    for nat_key, nat_gateway_object in var.nat_gateway : [
      for rule_object in nat_gateway_object.dnat_rule : {
        dnat_rule_key               = "${nat_key}_${rule_object.name}"
        nat_key                     = nat_key
        floating_ip_id              = rule_object.floating_ip_id
        port_id                     = rule_object.port_id
        protocol                    = rule_object.protocol
        internal_service_port_range = rule_object.internal_service_port_range
        external_service_port_range = rule_object.external_service_port_range
        description                 = rule_object.description
      }
    ]
  ])
}


resource "hcs_nat_gateway" "this" {
  for_each    = var.nat_gateway
  name        = each.value.nat_name
  description = each.value.nat_description
  vpc_id      = var.vpc_id
  subnet_id   = var.vpc_subnet_id
  spec        = each.value.spec
}

resource "hcs_nat_snat_rule" "this" {
  for_each       = { for obj in local.flat_snat_rule : obj.snat_rule_key => obj }
  nat_gateway_id = hcs_nat_gateway.this[each.value.nat_key].id
  floating_ip_id = each.value.floating_ip_id
  subnet_id      = each.value.subnet_id
  description    = each.value.description
}


resource "hcs_nat_dnat_rule" "this" {
  for_each                    = { for obj in local.flat_dnat_rule : obj.dnat_rule_key => obj }
  nat_gateway_id              = hcs_nat_gateway.this[each.value.nat_key].id
  floating_ip_id              = each.value.floating_ip_id
  port_id                     = each.value.port_id
  protocol                    = each.value.protocol
  internal_service_port_range = each.value.internal_service_port_range
  external_service_port_range = each.value.external_service_port_range
  description                 = each.value.description
}

