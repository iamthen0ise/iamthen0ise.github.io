output "bucket" {
  value = yandex_storage_bucket.mirror.bucket
}

output "mirror_cname_target" {
  description = "На это значение ставим CNAME для mirror_cname."
  value       = "${yandex_storage_bucket.mirror.bucket}.website.yandexcloud.net"
}

output "dns_challenge" {
  description = "Namecheap: CNAME для проверки владения доменом."
  value = [for c in yandex_cm_certificate.mirror.challenges : {
    name  = c.dns_name
    type  = c.dns_type
    value = c.dns_value
  }]
}
