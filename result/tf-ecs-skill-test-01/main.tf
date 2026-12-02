terraform {
  required_version = "~> 0.12.31"

  required_providers {
    hcs = "= 2.4.29"
  }
}

resource "hcs_ecs_compute_instance" "ecs" {
  availability_zone  = "azb.dc0"
  flavor_id          = "kc1.xlarge.2"
  image_id           = "e7e6ee69-a728-4968-bbe7-498ddd060396"
  name               = "tf-ecs-skill-test-01"
  security_group_ids = ["c8987f8e-d584-40e8-8bc7-6679dc84f83b"]
  system_disk_size   = 50
  system_disk_type   = "business_type_01"
  network {
    uuid = "e030068c-63b0-4746-a023-55f8bc9c404e"
  }
}

