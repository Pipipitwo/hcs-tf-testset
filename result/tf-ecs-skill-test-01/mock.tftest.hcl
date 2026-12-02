mock_provider "hcs" {
  override_during = plan
}

run "mock_plan" {
  command = plan

  override_resource {
    target          = hcs_ecs_compute_instance.ecs
    override_during = plan
    values = {
      id = "mock-ecs-id"
    }
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.availability_zone == tostring("azb.dc0")
    error_message = "hcs_ecs_compute_instance.ecs.availability_zone must match the requested binding."
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.flavor_id == tostring("kc1.xlarge.2")
    error_message = "hcs_ecs_compute_instance.ecs.flavor_id must match the requested binding."
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.image_id == tostring("e7e6ee69-a728-4968-bbe7-498ddd060396")
    error_message = "hcs_ecs_compute_instance.ecs.image_id must match the requested binding."
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.name == tostring("tf-ecs-skill-test-01")
    error_message = "hcs_ecs_compute_instance.ecs.name must match the requested binding."
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.security_group_ids == toset(["c8987f8e-d584-40e8-8bc7-6679dc84f83b"])
    error_message = "hcs_ecs_compute_instance.ecs.security_group_ids must equal the requested set(string)."
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.system_disk_size == tonumber(50)
    error_message = "hcs_ecs_compute_instance.ecs.system_disk_size must match the requested binding."
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.system_disk_type == tostring("business_type_01")
    error_message = "hcs_ecs_compute_instance.ecs.system_disk_type must match the requested binding."
  }

  assert {
    condition     = hcs_ecs_compute_instance.ecs.network[0].uuid == tostring("e030068c-63b0-4746-a023-55f8bc9c404e")
    error_message = "hcs_ecs_compute_instance.ecs.network[0].uuid must match the requested binding."
  }
}
