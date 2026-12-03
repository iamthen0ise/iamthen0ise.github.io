# --- Деплойщик только для бакета сайта ----------------------------------------
# Ролей на каталог нет: storage.editor выдан на один бакет зеркала (для
# `sync --delete` нужно удаление, у uploader его нет). Статический ключ — не в
# Terraform, выпускается через `yc iam access-key create` прямо в GitHub secrets.

resource "yandex_iam_service_account" "site_deployer" {
  name        = "site-deployer"
  folder_id   = var.folder_id
  description = "Деплой статики ${var.mirror_cname} из GitHub Actions. Права только на этот бакет."
}

resource "yandex_storage_bucket_iam_binding" "site_deployer" {
  bucket  = yandex_storage_bucket.mirror.bucket
  role    = "storage.editor"
  members = ["serviceAccount:${yandex_iam_service_account.site_deployer.id}"]
}

# --- Доступ бэкенда к state ---------------------------------------------------
# SA tf-state и бакет euvarov-tfstate создаются руками (bootstrap в README):
# бакет state не может управляться тем же state. SA нужен только бэкенду —
# читать/писать state и lock-файл (удаление lock → editor). Ресурсы Terraform
# создаёт под YC_TOKEN, поэтому новые ресурсы прав tf-state не требуют.

data "yandex_iam_service_account" "tf_state" {
  name      = "tf-state"
  folder_id = var.folder_id
}

resource "yandex_storage_bucket_iam_binding" "tf_state" {
  bucket  = var.state_bucket
  role    = "storage.editor"
  members = ["serviceAccount:${data.yandex_iam_service_account.tf_state.id}"]
}

# --- Сертификат (Certificate Manager, Let's Encrypt, DNS-проверка) ------------
# Выпускается по CNAME для _acme-challenge в Namecheap.

resource "yandex_cm_certificate" "mirror" {
  name      = replace(var.mirror_cname, ".", "-")
  folder_id = var.folder_id
  domains   = [var.mirror_cname]

  managed {
    challenge_type = "DNS_CNAME"
  }
}

# --- Бакет под домен зеркала: статический хостинг без CDN ---------------------
# Для своего домена Object Storage ищет бакет с именем, равным домену, и отдаёт
# привязанный к нему сертификат. Поэтому имя бакета = mirror_cname, а CNAME
# домена указывает на <mirror_cname>.website.yandexcloud.net.

resource "yandex_storage_bucket" "mirror" {
  bucket    = var.mirror_cname
  folder_id = var.folder_id
  max_size  = 1073741824 # 1 GiB

  anonymous_access_flags {
    read        = true
    list        = false
    config_read = false
  }

  website {
    index_document = "index.html"
    error_document = "index.html"
  }

  https {
    certificate_id = yandex_cm_certificate.mirror.id
  }
}
