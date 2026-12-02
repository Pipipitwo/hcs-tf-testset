module "ecs" {
  source = "./Modules/CreateECS"
  instance = {
    name              = "tf-ecs-skill-test-01"
    availability_zone = "azb.dc0"
    flavor_id         = "kc1.xlarge.2"
    image_id          = "e7e6ee69-a728-4968-bbe7-498ddd060396"
    # subnet-terraform in vpc-terraform (ca118262-a9b1-4c54-9e4d-939c3bd16f51)
    subnet_id         = "e030068c-63b0-4746-a023-55f8bc9c404e"
    security_group_id = "c8987f8e-d584-40e8-8bc7-6679dc84f83b"
    system_disk_size  = 50
    system_disk_type  = "business_type_01"
  }
}
