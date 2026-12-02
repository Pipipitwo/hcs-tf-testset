output "network_acl_infos" {
  value = {
    for k, v in hcs_network_acl.this : k => {
      id   = v.id
      name = v.name
    }
  }
}
