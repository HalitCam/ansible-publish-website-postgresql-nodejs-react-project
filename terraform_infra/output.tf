output "control-node-ip" {
  value = aws_instance.node[0].public_ip
}
output "nodes-created" {
  type = list(string)

  value = [
    for node in aws_instance.node :
    "${node.tags["Name"]} : ${node.public_ip}"
  ]
}
output "control-node-ssh-connection" {
    value = "cd ~/.ssh/ && ssh -i ${var.key_name}.pem ec2-user@${aws_instance.node[0].public_ip}"
}