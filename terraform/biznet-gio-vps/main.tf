terraform {
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 1.54.0"
    }
  }
}

provider "openstack" {
  auth_url = "https://neo.id"
  region   = "ID-JKT-1"
}

resource "openstack_compute_instance_v2" "vps_graduation" {
  name            = "graduation-prod-node"
  image_name      = "Ubuntu 24.04 LTS"
  flavor_name     = "SS.2"
  key_pair        = "devops-ssh-key"
  security_groups = ["default", "web-and-websocket-sg"]

  user_data = <<-EOF
              #!/bin/bash
              apt-get update && apt-get install -y docker.io docker-compose-v2
              systemctl enable --now docker
              EOF
}
