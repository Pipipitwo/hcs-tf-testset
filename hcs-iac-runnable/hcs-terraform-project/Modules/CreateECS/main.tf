# ECS Instance Creation


resource "hcs_ecs_compute_instance" "this" {
  for_each                    = var.ecs_instances
  name                        = each.value.name
  flavor_id                   = each.value.flavor_id
  image_id                    = each.value.image_id
  security_group_ids          = [for sg_name in each.value.security_group_names : var.security_group_infos[sg_name].id]
  availability_zone           = each.value.availability_zone
  system_disk_type            = each.value.system_disk_type
  system_disk_size            = each.value.system_disk_size
  delete_disks_on_termination = each.value.delete_disks_on_termination
  delete_eip_on_termination   = each.value.delete_eip_on_termination
  power_action                = each.value.power_action
  enterprise_project_id       = each.value.enterprise_project_id

  network {
    uuid = var.subnet_infos[each.value.vpc_subnet_name].id
  }
}
