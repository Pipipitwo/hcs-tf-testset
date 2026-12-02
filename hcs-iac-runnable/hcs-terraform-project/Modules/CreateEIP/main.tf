#EIP
resource "hcs_vpc_eip" "this" {
  for_each = var.eip
  region   = each.value.eip_region
  name     = each.value.eip_name
  publicip {
    type       = each.value.publicip_type
    ip_address = each.value.publicip_ip_address
  }

  bandwidth {
    share_type = each.value.bandwidth_share_type
    name       = each.value.bandwidth_name
    size       = each.value.bandwidth_size
    id         = each.value.bandwidth_id
  }
  enterprise_project_id = each.value.enterprise_project_id
}
