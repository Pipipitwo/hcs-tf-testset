output "elb_infos" {
  value = {
    for k, v in hcs_elb_loadbalancer.basic : k => {
      id           = v.id
      name         = v.name
      ipv4_address = v.ipv4_address
      ipv4_eip     = v.ipv4_eip
      vpc_id       = v.vpc_id
    }
  }
}

output "elb_listener_infos" {
  value = {
    for k, v in hcs_elb_listener.this : k => {
      id              = v.id
      name            = v.name
      protocol        = v.protocol
      protocol_port   = v.protocol_port
      loadbalancer_id = v.loadbalancer_id
    }
  }
}

output "elb_pool_infos" {
  value = {
    for k, v in hcs_elb_pool.this : k => {
      id          = v.id
      name        = v.name
      protocol    = v.protocol
      listener_id = v.listener_id
    }
  }
}

output "elb_member_infos" {
  value = {
    for k, v in hcs_elb_member.this : k => {
      id            = v.id
      address       = v.address
      protocol_port = v.protocol_port
      pool_id       = v.pool_id
    }
  }
}
