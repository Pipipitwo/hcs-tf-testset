resource "hcs_ecs_compute_instance" "this" {
  name               = var.instance.name
  availability_zone  = var.instance.availability_zone
  flavor_id          = var.instance.flavor_id
  image_id           = var.instance.image_id
  system_disk_size   = var.instance.system_disk_size
  system_disk_type   = var.instance.system_disk_type
  security_group_ids = [var.instance.security_group_id]
  network {
    uuid = var.instance.subnet_id
  }
}
