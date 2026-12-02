output "eip_infos" {
  value = {
    for k, v in hcs_vpc_eip.this : k => {
      id   = v.id
      name = v.name
    }
  }
}
