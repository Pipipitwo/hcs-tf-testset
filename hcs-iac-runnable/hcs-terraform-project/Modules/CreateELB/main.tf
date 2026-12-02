# Manages a Dedicated Load Balancer resource
# Loadbalancer With Existing EIP


# Local variable
locals {
  flat_elb_listener = flatten([
    for index, elb_object in var.elb : [
      for elb_listener_object in elb_object.elb_listener : {
        elb_name                      = elb_object.name
        elb_listener_name             = elb_listener_object.listener_name
        elb_listener_description      = elb_listener_object.listener_description
        elb_listener_protocol         = elb_listener_object.listener_protocol
        elb_listener_port             = elb_listener_object.listener_port
        elb_listener_idle_timeout     = elb_listener_object.listener_idle_timeout
        elb_listener_request_timeout  = elb_listener_object.listener_request_timeout
        elb_listener_response_timeout = elb_listener_object.listener_response_timeout
      }
    ]
  ])
}


# Local variable
locals {
  flat_elb_pool = flatten([
    for index, elb_object in var.elb : [
      for elb_pool_object in elb_object.elb_pool : {
        elb_name               = elb_object.name
        elb_pool_name          = elb_pool_object.pool_name
        elb_pool_protocol      = elb_pool_object.pool_protocol
        elb_pool_listener_name = elb_pool_object.pool_listener_name
        elb_pool_lb_method     = elb_pool_object.pool_lb_method
      }
    ]
  ])
}

locals {
  flat_members = flatten([
    for member_key, member_list in var.elb_members : [
      for member in member_list : {
        member_key    = "${member_key}_${member.member_name}_${member.protocol_port}"
        pool_key      = member.pool_name
        address       = member.address
        protocol_port = member.protocol_port
        subnet_id     = member.subnet_id
      }
    ]
  ])
}



resource "hcs_elb_loadbalancer" "basic" {
  for_each          = { for obj in var.elb : obj.name => obj }
  name              = each.value.name
  description       = each.value.description
  cross_vpc_backend = each.value.cross_vpc_backend
  vpc_id            = var.vpc_id
  ipv4_subnet_id    = var.vpc_subnet_id
  ipv4_eip_id       = var.ipv4_eip_id
  l4_flavor_id      = each.value.l4_flavor_id
  l7_flavor_id      = each.value.l7_flavor_id
}

resource "hcs_elb_listener" "this" {
  for_each         = { for obj in local.flat_elb_listener : obj.elb_listener_name => obj }
  name             = each.value.elb_listener_name
  loadbalancer_id  = hcs_elb_loadbalancer.basic[each.value.elb_name].id
  protocol_port    = each.value.elb_listener_port
  protocol         = each.value.elb_listener_protocol
  description      = each.value.elb_listener_description
  idle_timeout     = each.value.elb_listener_idle_timeout
  request_timeout  = each.value.elb_listener_request_timeout
  response_timeout = each.value.elb_listener_response_timeout
}


resource "hcs_elb_pool" "this" {
  for_each    = { for obj in local.flat_elb_pool : obj.elb_pool_name => obj }
  name        = each.value.elb_pool_name
  protocol    = each.value.elb_pool_protocol
  lb_method   = each.value.elb_pool_lb_method
  listener_id = hcs_elb_listener.this[each.value.elb_pool_listener_name].id
}


resource "hcs_elb_member" "this" {
  for_each      = { for obj in local.flat_members : obj.member_key => obj }
  pool_id       = hcs_elb_pool.this[each.value.pool_key].id
  address       = each.value.address
  protocol_port = each.value.protocol_port
  subnet_id     = each.value.subnet_id
}
