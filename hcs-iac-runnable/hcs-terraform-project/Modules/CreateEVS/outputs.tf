output "evs_infos" {
  value = {
    for k, v in hcs_evs_volume.this : k => {
      id                = v.id
      name              = v.name
      size              = v.size
      status            = v.status
      availability_zone = v.availability_zone
    }
  }
}

output "evs_attachment_infos" {
  value = {
    for k, v in hcs_ecs_compute_volume_attach.this : k => {
      id          = v.id
      volume_id   = v.volume_id
      instance_id = v.instance_id
      device      = v.device
    }
  }
}
