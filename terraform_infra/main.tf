locals {
  user = "halit"
}

resource "aws_default_vpc" "my_vpc" {
  tags = {
    Name = "Default VPC"
  }
}

resource "aws_instance" "node" {
  ami           = "ami-000d209a4fc9822c4"
  instance_type = "${var.nodes[count.index] == "control-node" ? "c7i-flex.large" : "t3.small"}"
  count         = 4
  key_name = var.key_name
  vpc_security_group_ids = [aws_security_group.node_sg.id]
  tags = {
    Name = "${var.nodes[count.index]}-${local.user}"
    stack = "ansible_project"
    environment = "development"
  }
}

resource "aws_security_group" "node_sg" {
  name        = "servers-security-group-ansible"
  description = "Allow TLS inbound traffic and all outbound traffic"
  vpc_id      = aws_default_vpc.my_vpc.id

  tags = {
    Name = "servers-ansible-sg-${local.user}"
  }

  ingress {
    description = "ssh access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "http access"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

    ingress {
    description = "postgresql access"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "server access"
    from_port   = 5000
    to_port     = 5000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "null_resource" "control_node_config" {
  depends_on = [aws_instance.node[0]]
  connection {
    type        = "ssh"
    host        = aws_instance.node[0].public_ip
    user        = "ec2-user"
    private_key = file("~/.ssh/${var.key_name}.pem")
    timeout = "1m"
  }
  provisioner "local-exec" {
    command = "echo Waiting for SSH on Control-Node ${aws_instance.node[0].public_ip}"
  }
  provisioner "file" {
    source      = "~/.ssh/${var.key_name}.pem"
    destination = "/home/ec2-user/.ssh/${var.key_name}.pem"
  }
  provisioner "local-exec" {
    command = "echo ssh key file was sent successfully to contol-node"
  }
  provisioner "file" {
    source      = "../todo-app-pern"
    destination = "/home/ec2-user/"
  }
    provisioner "local-exec" {
    command = "echo The App to be deployed was sent successfully to contol-node"
  }
    provisioner "file" {
    source      = "./ansible.cfg"
    destination = "/home/ec2-user/todo-app-pern/ansible.cfg"
  }

  provisioner "remote-exec" {
    inline = [
      "sudo hostnamectl set-hostname control-node",
      "sudo dnf update -y",
      "sudo dnf install ansible -y",
      "echo [servers] >> /home/ec2-user/todo-app-pern/inventory.txt",
      "echo node1_db ansible_host=${aws_instance.node[1].public_ip} ansible_user=ec2-user ansible_ssh_private_key_file=/home/ec2-user/.ssh/${var.key_name}.pem >> /home/ec2-user/todo-app-pern/inventory.txt",
      "echo node2_backend ansible_host=${aws_instance.node[2].public_ip} ansible_user=ec2-user ansible_ssh_private_key_file=/home/ec2-user/.ssh/${var.key_name}.pem >> /home/ec2-user/todo-app-pern/inventory.txt",
      "echo node3_frontend ansible_host=${aws_instance.node[3].public_ip} ansible_user=ec2-user ansible_ssh_private_key_file=/home/ec2-user/.ssh/${var.key_name}.pem >> /home/ec2-user/todo-app-pern/inventory.txt",
      "chmod 400 /home/ec2-user/.ssh/${var.key_name}.pem"
    ]
  }
}