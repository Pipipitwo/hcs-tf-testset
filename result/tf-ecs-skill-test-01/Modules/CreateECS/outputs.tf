output "ecs_id" {
  description = "ECS 实例 ID"
  value       = hcs_ecs_compute_instance.this.id
}

output "ecs_name" {
  description = "ECS 实例名称"
  value       = hcs_ecs_compute_instance.this.name
}

output "private_ipv4" {
  description = "ECS 私网 IPv4"
  value       = hcs_ecs_compute_instance.this.access_ip_v4
}
