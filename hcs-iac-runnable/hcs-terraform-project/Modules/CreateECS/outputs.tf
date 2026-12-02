output "ecs_infos" {
  value = {
    for k, v in hcs_ecs_compute_instance.this : k => {
      id                = v.id
      name              = v.name
      flavor_id         = v.flavor_id
      image_id          = v.image_id
      availability_zone = v.availability_zone
      status            = v.status
      private_ip        = v.network[0].fixed_ip_v4
      mac               = v.network[0].mac
    }
  }
}
