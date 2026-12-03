variable "cloud_id" {
  type        = string
  description = "ID облака (личный аккаунт)."
  default     = "b1gv6lqc0mdc63qo7bt9"
}

variable "folder_id" {
  type        = string
  description = "ID каталога default (там бакет зеркала и SA site-deployer)."
  default     = "b1glicpkb45ja5fenv6g"
}

variable "mirror_cname" {
  type        = string
  description = "Домен зеркала. Он же имя бакета. CNAME у регистратора вы добавляете сами."
  default     = "ru.euvarov.me"
}

variable "state_bucket" {
  type        = string
  description = "Бакет с Terraform state (создан руками, см. README). Должен совпадать с bucket в backend.tf."
  default     = "euvarov-tfstate"
}
