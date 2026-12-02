
# Local variable
locals {
  flat_acl_inbound_rule = flatten([
    for acl_key, network_acl_object in var.network_acl : [
      for rule_object in network_acl_object.acl_inbound_rule : {
        acl_rule_key             = "${acl_key}_${rule_object.name}"
        acl_key                  = acl_key
        name                     = rule_object.name
        description              = rule_object.description
        action                   = rule_object.action
        protocol                 = rule_object.protocol
        source_ip_addresses      = rule_object.source_ip_addresses
        source_ports             = rule_object.source_ports
        destination_ip_addresses = rule_object.destination_ip_addresses
        destination_ports        = rule_object.destination_ports
        enabled                  = rule_object.enabled
      }
    ]
  ])
}


locals {
  flat_acl_outbound_rule = flatten([
    for acl_key, network_acl_object in var.network_acl : [
      for rule_object in network_acl_object.acl_outbound_rule : {
        acl_rule_key             = "${acl_key}_${rule_object.name}"
        acl_key                  = acl_key
        name                     = rule_object.name
        description              = rule_object.description
        action                   = rule_object.action
        protocol                 = rule_object.protocol
        source_ip_addresses      = rule_object.source_ip_addresses
        source_ports             = rule_object.source_ports
        destination_ip_addresses = rule_object.destination_ip_addresses
        destination_ports        = rule_object.destination_ports
        enabled                  = rule_object.enabled
      }
    ]
  ])
}


resource "hcs_network_acl_rule" "inbound" {
  for_each                 = { for obj in local.flat_acl_inbound_rule : obj.acl_rule_key => obj }
  name                     = each.value.name
  action                   = each.value.action
  protocol                 = each.value.protocol
  destination_ports        = each.value.destination_ports
  destination_ip_addresses = each.value.destination_ip_addresses
  enabled                  = each.value.enabled
  source_ports             = each.value.source_ports
  source_ip_addresses      = each.value.source_ip_addresses
  description              = each.value.description
}


resource "hcs_network_acl_rule" "outbound" {
  for_each                 = { for obj in local.flat_acl_outbound_rule : obj.acl_rule_key => obj }
  name                     = each.value.name
  action                   = each.value.action
  protocol                 = each.value.protocol
  destination_ports        = each.value.destination_ports
  destination_ip_addresses = each.value.destination_ip_addresses
  enabled                  = each.value.enabled
  source_ports             = each.value.source_ports
  source_ip_addresses      = each.value.source_ip_addresses
  description              = each.value.description
}


resource "hcs_network_acl" "this" {
  for_each       = var.network_acl
  name           = each.value.acl_name
  subnets        = each.value.acl_subnets
  description    = each.value.acl_description
  inbound_rules  = [for obj in local.flat_acl_inbound_rule : hcs_network_acl_rule.inbound[obj.acl_rule_key].id if obj.acl_key == each.key]
  outbound_rules = [for obj in local.flat_acl_outbound_rule : hcs_network_acl_rule.outbound[obj.acl_rule_key].id if obj.acl_key == each.key]
}

