# Local variable
locals {
  flat_networking_secgroup = flatten([
    for index, secgroup_object in var.networking_secgroup : [
      for rule_object in secgroup_object.secgroup_rule : {
        secgroup_key          = secgroup_object.secgroup_name
        secgroup_name         = secgroup_object.secgroup_name
        secgroup_description  = secgroup_object.secgroup_description
        rule_name             = rule_object.rule_name
        rule_direction        = rule_object.rule_direction
        rule_ethertype        = rule_object.rule_ethertype
        rule_protocol         = rule_object.rule_protocol
        rule_port_range_min   = rule_object.rule_port_range_min
        rule_port_range_max   = rule_object.rule_port_range_max
        rule_remote_ip_prefix = rule_object.rule_remote_ip_prefix
      }
    ]
  ])
}


resource "hcs_networking_secgroup" "this" {
  for_each    = { for obj in var.networking_secgroup : obj.secgroup_name => obj }
  name        = each.value.secgroup_name
  description = each.value.secgroup_description
}

resource "hcs_networking_secgroup_rule" "this" {
  for_each          = { for object in local.flat_networking_secgroup : "${object.secgroup_key}_${object.rule_name}" => object }
  security_group_id = hcs_networking_secgroup.this[each.value.secgroup_key].id
  direction         = each.value.rule_direction
  ethertype         = each.value.rule_ethertype

  protocol         = each.value.rule_protocol != null ? each.value.rule_protocol : null
  port_range_min   = each.value.rule_protocol != null ? each.value.rule_port_range_min : null
  port_range_max   = each.value.rule_protocol != null ? each.value.rule_port_range_max : null
  remote_ip_prefix = each.value.rule_remote_ip_prefix != null ? each.value.rule_remote_ip_prefix : null
}
