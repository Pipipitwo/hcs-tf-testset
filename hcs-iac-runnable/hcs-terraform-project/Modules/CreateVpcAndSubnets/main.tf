# Local variable
locals {
  flat_vpc = flatten([
    for index, vpc_object in var.vpc : [
      for subnet_object in vpc_object.vpc_subnets : {
        vpc_key                   = vpc_object.vpc_name
        vpc_name                  = vpc_object.vpc_name
        vpc_cidr                  = vpc_object.vpc_cidr
        vpc_enterprise_project_id = vpc_object.vpc_enterprise_project_id
        subnet_name               = subnet_object.subnet_name
        subnet_cidr               = subnet_object.subnet_cidr
        #subnet_availability_zone  = subnet_object.subnet_availability_zone
      }
    ]
  ])
}

# VPC Creation
resource "hcs_vpc" "this" {
  for_each              = { for obj in var.vpc : obj.vpc_name => obj }
  region                = var.region
  name                  = each.value.vpc_name
  cidr                  = each.value.vpc_cidr
  enterprise_project_id = each.value.vpc_enterprise_project_id
}
# Subnet Creation under VPC resource
resource "hcs_vpc_subnet" "this" {
  for_each   = { for object in local.flat_vpc : object.subnet_name => object }
  region     = var.region
  name       = each.value.subnet_name
  cidr       = each.value.subnet_cidr
  gateway_ip = cidrhost(each.value.subnet_cidr, 1)
  # The subnet can only be associated with the created VPC, but cannot be associated with the existing VPC
  vpc_id = hcs_vpc.this[each.value.vpc_name].id
}
