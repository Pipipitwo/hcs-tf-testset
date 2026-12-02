output "ecs_id" {
  description = "ECS 实例 ID"
  value       = module.ecs.ecs_id
}

output "ecs_name" {
  description = "ECS 实例名称"
  value       = module.ecs.ecs_name
}

output "private_ipv4" {
  description = "ECS 私网 IPv4"
  value       = module.ecs.private_ipv4
}
