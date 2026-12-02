output "nat_gateway_infos" {
  value = {
    for k, v in hcs_nat_gateway.this : k => {
      id   = v.id
      name = v.name
    }
  }
}
