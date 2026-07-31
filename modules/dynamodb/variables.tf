variable "prefix" {
  type        = string
  description = "Naming prefix, e.g. project-environment"
}

variable "tags" {
  type    = map(string)
  default = {}
}
