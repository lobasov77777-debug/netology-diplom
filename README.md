# Курсовая работа — DevOps-инженер с нуля

Исходный код для задания: https://github.com/netology-code/fops-sysadm-diplom/blob/main/README.md

## Состав проекта

- `terraform/` — VPC, четыре подсети, NAT для приватных ВМ, SG, семь Ubuntu ВМ, ALB, расписание snapshot.
- `ansible/` — одинаковый статический сайт на двух Nginx, Node Exporter, Nginx Log Exporter, Prometheus, Grafana с USE-дашбордом, Elasticsearch, Filebeat, Kibana.
- `scripts/` — формирование inventory из фактических Terraform outputs, генерация секретов.

## Схема

| Хост | Зона | Подсеть | CPU / RAM | HDD (ГБ) | Публичный IP |
|---|---|---|---|---:|---|
| web-1 | ru-central1-a | private-a | 2 / 2 ГБ | 10 | Нет |
| web-2 | ru-central1-d | private-d | 2 / 2 ГБ | 10 | Нет |
| prometheus | ru-central1-a | private-a | 2 / 2 ГБ | 10 | Нет |
| grafana | ru-central1-a | public-a | 2 / 2 ГБ | 10 | Да |
| elasticsearch | ru-central1-d | private-d | 2 / 4 ГБ | 30 | Нет |
| kibana | ru-central1-d | public-d | 2 / 4 ГБ | 20 | Да |
| bastion | ru-central1-a | public-a | 2 / 2 ГБ | 10 | Да |

## Развёртывание

Команды выполняются в Linux с настроенным CLI Yandex Cloud, Terraform 1.5.7 или новее и Ansible. В Cloud Shell используйте обычную Linux-файловую систему (/tmp), так как домашний том может не поддерживать chmod. Перед закрытием сессии сохраните закрытую копию состояния Terraform и секретов. Не запускать до проверки квот и гранта. Использовать отдельное облако проекта, не изменять существующие ресурсы других проектов.

```bash
ssh-keygen -t ed25519 -f ~/.ssh/netology-diplom
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Заполнить идентификаторы облака/каталога и публичный IPv4 управляющей машины.
# Токен передаётся только в переменной окружения:
export YC_TOKEN="$(yc iam create-token)"
terraform -chdir=terraform init
terraform -chdir=terraform fmt
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=diploma.tfplan
terraform -chdir=terraform apply diploma.tfplan
python3 scripts/inventory.py
python3 scripts/generate_secrets.py
cd ansible
ansible-galaxy collection install -r requirements.yml
ansible-playbook --syntax-check site.yml
ansible-playbook site.yml
cd ..
# Запустить ALB только после проверки веб-серверов.
terraform -chdir=terraform plan -var=create_alb=true -out=alb.tfplan
terraform -chdir=terraform apply alb.tfplan
terraform -chdir=terraform output
curl -v "http://$(terraform -chdir=terraform output -raw alb_ip):80/"
```

Перед применением второго плана убедиться, что он не меняет готовые ВМ, а добавляет ALB. Для последующих планов сохранять `create_alb = true` в tfvars, пока ALB нужен.

### Адреса развёрнутого стенда

Проверены 1 декабря 2026 года после перевода всех ВМ в обычный режим.

| Ресурс | Адрес |
|---|---|
| Сайт через Application Load Balancer | http://51.250.87.230/ |
| Grafana | http://62.84.124.20:3000/ |
| Kibana | http://51.250.35.32:5601/ |

В Grafana и Kibana используются отдельные учётные записи `reviewer`. Пароли передаются проверяющему вместе с решением.

Развёрнутый стенд использует `preemptible = false`, `create_alb = true` и `snapshot_cron = "49 19 * * *"`. В шаблоне `terraform.tfvars.example` заданы параметры начального этапа установки. При работе с существующим стендом применяются его сохранённые параметры и состояние Terraform.

### Наблюдаемость

Grafana доступна на порту 3000, Kibana — 5601. Учетные записи `reviewer` создаются с правом просмотра. Пароли в файле `ansible/secrets.yml` (он не коммитится). Передавать проверяющему отдельно.

Дашборд Grafana содержит Utilization, Saturation, Errors для CPU, RAM, диска и сети, а также показатели HTTP. CPU и дисковые ошибки подсчитываются по реальным сообщениям журнала ядра текущей загрузки; физические аппаратные ошибки, скрытые гипервизором, недоступны на гостевой ВМ. Пороговые значения демонстрационные для учебной нагрузки.

Filebeat отправляет access.log и error.log на приватный Elasticsearch через TLS. В Kibana используется Data View `nginx-logs-*`, поля `log_type` и `web_server` различают тип лога и исходный хост.

### Резервное копирование

Расписание применяется к загрузочным дискам всех семи ВМ. Cron задаёт ежедневное время UTC, retention_period = 168h0m0s (семь суток). Для демонстрации первых снимков можно выбрать ближайшее ежедневное время через переменную snapshot_cron, затем проверить появление снимков в консоли.

### Проверка развёрнутого стенда

Стенд развёрнут 1 декабря 2026 года в Yandex Cloud. Terraform 1.5.7 с провайдером Yandex 0.257.0 создал инфраструктуру. Ansible Core 2.18.11 с community.docker 4.8.10 настроил сервисы на семи ВМ. Итоговый playbook завершился с `failed=0` и `unreachable=0` на всех ВМ.

- Запрос `curl -v http://<публичный-IP-ALB>:80/` вернул `HTTP/1.1 200 OK`. Хеш HTML совпал с хешем исходного файла.
- При остановке Nginx на `web-1` пять запросов через ALB вернули `HTTP 200` и тот же HTML. После запуска Nginx оба бэкенда вернулись в состояние `HEALTHY`.
- Проверочный playbook вывел хеши файлов сайта с обеих веб-ВМ и подтвердил работу обоих экспортёров на каждой веб-ВМ и пять целей Prometheus в состоянии `up`. Вывод хешей используется для сравнения файлов, автоматическое сравнение в playbook не задано.
- В Grafana под учётной записью для просмотра проверены 16 панелей дашборда USE. В Kibana под учётной записью для просмотра открывается `nginx-logs-*`. В Elasticsearch подтверждены записи `access.log` и `error.log` от обоих веб-серверов.
- Команда `docker ps` в проверочном playbook выводит диагностический список контейнеров Filebeat. Успешная доставка журналов проверяется отдельными запросами к Elasticsearch для каждого веб-сервера и каждого типа журнала.
- Расписание `diploma-daily-snapshots` привязано к семи загрузочным дискам, срабатывает ежедневно в 22:49 мск и хранит снимки семь дней.
- Для проверки ВМ переведены в обычный режим. Повторный `terraform plan` с параметрами развёрнутого стенда показал `No changes`.

Для проверки после штатного развёртывания выполните из каталога `ansible/` команду `ansible-playbook ../scripts/verify.yml`. В Cloud Shell укажите `ANSIBLE_SSH_CONTROL_PATH_DIR` внутри рабочего каталога в `/tmp`. Временные IP Cloud Shell учитываются в `admin_cidr` при доступе к бастиону.


### Очистка после приёмки

После подтверждения завершения проверки:

```bash
terraform -chdir=terraform plan -destroy -var=create_alb=true -out=destroy.tfplan
terraform -chdir=terraform apply destroy.tfplan
```

Отдельно проверить и удалить оставшиеся снимки дисков, публичные адреса, NAT и ресурсы, созданные вручную в облаке проекта. Убедиться, что платные ресурсы проекта отсутствуют. Не удалять старое облако и платёжные аккаунты. На время проверки следить за расходом гранта. Состояние Terraform и секреты хранить отдельно от публичного репозитория.
