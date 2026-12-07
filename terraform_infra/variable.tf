variable "nodes" {
  type    = list(string)
  default = ["control-node", "node-1-db", "node-2-server", "node-3-client"]
}
variable "key_name" {
  type    = string
  default = "halit-key"
}
variable "region" {
  default = "us-east-1"
}