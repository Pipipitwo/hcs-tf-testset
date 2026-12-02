output "vpc_infos" {
  value = {
    for k, v in hcs_vpc.this : k => {
      id   = v.id
      name = v.name
      cidr = v.cidr
    }
  }
}

output "vpc_subnet_infos" {
  value = {
    for k, v in hcs_vpc_subnet.this : k => {
      id        = v.id
      name      = v.name
      subnet_id = v.subnet_id
      vpc_id    = v.vpc_id
    }
  }
}
