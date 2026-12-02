mock_provider "hcs" {}

run "plan_ecs" {
  command = plan

  override_resource {
    target          = module.ecs.hcs_ecs_compute_instance.this
    override_during = plan
    values = {
      id           = "mock-ecs-id"
      access_ip_v4 = "192.168.1.10"
    }
  }

  assert {
    condition     = module.ecs.ecs_name == "tf-ecs-skill-test-01"
    error_message = "子模块输出的实例名与需求不一致。"
  }

  assert {
    condition     = output.ecs_name == "tf-ecs-skill-test-01"
    error_message = "根模块转发的 ecs_name 与需求不一致。"
  }

  assert {
    condition     = output.ecs_id == "mock-ecs-id"
    error_message = "根模块没有正确转发 ecs_id。"
  }

  assert {
    condition     = output.private_ipv4 == "192.168.1.10"
    error_message = "根模块没有正确转发私网 IP。"
  }
}
