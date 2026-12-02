locals {
  flat_attachments = flatten([
    for evs_key, evs_object in var.evs : [
      for att_object in evs_object.attachment : {
        attachment_key = "${evs_key}_${att_object.device}"
        evs_key        = evs_key
        instance_id    = att_object.instance_id
        device         = att_object.device
      }
    ]
  ])
}


resource "hcs_evs_volume" "this" {
  for_each              = var.evs
  region                = var.region
  name                  = each.value.evs_name
  availability_zone     = each.value.availability_zone
  size                  = each.value.size
  volume_type           = each.value.volume_type
  description           = each.value.description
  enterprise_project_id = each.value.enterprise_project_id
}


resource "hcs_ecs_compute_volume_attach" "this" {
  for_each    = { for obj in local.flat_attachments : obj.attachment_key => obj }
  volume_id   = hcs_evs_volume.this[each.value.evs_key].id
  instance_id = each.value.instance_id
  device      = each.value.device
}
