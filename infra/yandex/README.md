# Зеркало сайта в Yandex Cloud

Terraform для бакета `ru.euvarov.me` (статический хостинг с HTTPS, без CDN), сертификата и прав деплоя.
State лежит в бакете `euvarov-tfstate` (версионирование включено, доступ только у SA `tf-state`).

## Как устроено

- Для своего домена Object Storage ищет бакет с именем, равным домену, и отдаёт привязанный к нему сертификат.
  Поэтому бакет называется `ru.euvarov.me`, а CNAME `ru.euvarov.me` в Namecheap указывает на
  `ru.euvarov.me.website.yandexcloud.net` (output `mirror_cname_target`).
- Сертификат — Certificate Manager (Let's Encrypt), проверка через CNAME `_acme-challenge.ru` (output `dns_challenge`).
  После привязки к бакету сертификат доезжает до всех фронтов хранилища минут за 5–10, до этого часть
  соединений получает стандартный `*.website.yandexcloud.net`.
- Деплой — GitHub Actions (`.github/workflows/yandex-mirror.yml`), `aws s3 sync` в бакет из variable `YC_BUCKET`.

## Права

| SA | Роль | Где | Ключ |
|---|---|---|---|
| `site-deployer` | `storage.editor` | только бакет `ru.euvarov.me` | GitHub secrets `YC_S3_*` |
| `tf-state` | `storage.editor` | только бакет `euvarov-tfstate` | `backend.hcl` |

Ролей на каталог у них нет. Ресурсы Terraform создаёт под `YC_TOKEN` пользователя, поэтому новые ресурсы
не требуют менять права `tf-state`: ему нужны только state и lock-файл.

Статические ключи в Terraform не заводятся (иначе `secret_key` попадёт в state). Перевыпуск ключа деплоя:

```
t=$(mktemp)
yc --profile personal iam access-key create --service-account-name site-deployer --format json > "$t"
python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["access_key"]["key_id"], end="")' "$t" | gh secret set YC_S3_ACCESS_KEY_ID
python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["secret"], end="")' "$t" | gh secret set YC_S3_SECRET_ACCESS_KEY
rm -f "$t"
# после успешного деплоя: старый ключ — yc iam access-key delete <id>
```

## Работа

```
export YC_TOKEN=$(yc --profile personal iam create-token)   # fish: set -x YC_TOKEN (...)
terraform init -backend-config=backend.hcl
terraform plan
```

Первый выпуск сертификата: `terraform apply -target=yandex_cm_certificate.mirror`, добавить
`_acme-challenge.ru` CNAME в Namecheap, дождаться `ISSUED`, затем обычный `terraform apply`
(бакет с `https` не создастся, пока сертификат не выпущен).

## Bootstrap state-бакета (один раз, руками)

```
F=b1glicpkb45ja5fenv6g
yc --profile personal storage bucket create --name euvarov-tfstate --folder-id $F --max-size 1073741824
yc --profile personal storage bucket update --name euvarov-tfstate --versioning versioning-enabled
yc --profile personal iam service-account create --name tf-state --folder-id $F
yc --profile personal iam access-key create --service-account-name tf-state --folder-id $F
# key_id и secret -> backend.hcl (chmod 600), в git не попадает
```

Роль `tf-state` на бакет `euvarov-tfstate` выдаёт сам Terraform (`yandex_storage_bucket_iam_binding.tf_state`).
Для самого первого `apply` бэкенду нужен доступ до этого: временно выдать роль на бакет через консоль
(Object Storage → бакет → Права доступа) или на каталог, а после `apply` снять роль с каталога.
