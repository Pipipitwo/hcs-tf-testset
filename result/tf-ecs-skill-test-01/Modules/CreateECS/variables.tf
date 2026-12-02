variable "instance" {
  type = object({
    name              = string
    availability_zone = string
    flavor_id         = string
    image_id          = string
    subnet_id         = string
    security_group_id = string
    system_disk_size  = number
    system_disk_type  = string
  })
}
