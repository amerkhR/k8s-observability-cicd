<h1 align="center">Observability Platform</h1>

<p align="center">
  <b>Kubernetes · Terraform · Helm · Prometheus · Grafana · Alertmanager · Vault</b>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Kubernetes-326CE5?style=for-the-badge&logo=kubernetes&logoColor=white" alt="Kubernetes">
  <img src="https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white" alt="Terraform">
  <img src="https://img.shields.io/badge/Timeweb_Cloud-0055FF?style=for-the-badge" alt="Timeweb Cloud">
  <img src="https://img.shields.io/badge/Helm-0F1689?style=for-the-badge&logo=helm&logoColor=white" alt="Helm">
  <img src="https://img.shields.io/badge/Prometheus-E6522C?style=for-the-badge&logo=prometheus&logoColor=white" alt="Prometheus">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Grafana-F46800?style=for-the-badge&logo=grafana&logoColor=white" alt="Grafana">
  <img src="https://img.shields.io/badge/Alertmanager-E6522C?style=for-the-badge&logo=prometheus&logoColor=white" alt="Alertmanager">
  <img src="https://img.shields.io/badge/Vault-FFEC6E?style=for-the-badge&logo=vault&logoColor=black" alt="Vault">
  <img src="https://img.shields.io/badge/NGINX-009639?style=for-the-badge&logo=nginx&logoColor=white" alt="NGINX">
  <img src="https://img.shields.io/badge/GitHub_Actions-2088FF?style=for-the-badge&logo=githubactions&logoColor=white" alt="GitHub Actions">
  <img src="https://img.shields.io/badge/Telegram-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram">
</p>

<p align="center">
  <a href="https://github.com/amerkhR/k8s-observability-cicd/actions/workflows/terraform.yaml">
    <img src="https://github.com/amerkhR/k8s-observability-cicd/actions/workflows/terraform.yaml/badge.svg?branch=main" alt="Terraform CI">
  </a>
  <a href="https://github.com/amerkhR/k8s-observability-cicd/actions/workflows/platform.yaml">
    <img src="https://github.com/amerkhR/k8s-observability-cicd/actions/workflows/platform.yaml/badge.svg?branch=main" alt="Platform CI/CD">
  </a>
</p>

## О проекте

Учебно-практический проект по построению **observability-платформы в Kubernetes**: инфраструктура описана в **Terraform**, приложение и мониторинг разворачиваются через **Helm**, секреты приходят из **HashiCorp Vault**, метрики собирает **Prometheus**, визуализирует **Grafana**, а алерты уходят в **Telegram** через **Alertmanager**.

Проект демонстрирует полный путь от создания облачного кластера до живого алерта:

- **Timeweb Cloud** — VPC, Kubernetes-кластер и worker-ноды.
- **Terraform** — декларативное управление инфраструктурой, S3 remote state.
- **GitHub Actions** — автоматические `fmt`, `validate`, `plan`, `apply` для инфраструктуры и валидация/деплой Helm-чартов платформы.
- **Kubernetes + k0s** — runtime-платформа для приложений и мониторинга.
- **Helm** — установка `ingress-nginx`, `kube-prometheus-stack` и `podinfo`.
- **Vault + External Secrets Operator** — безопасная доставка секретов в кластер.
- **Prometheus Operator** — ServiceMonitor, PrometheusRule и автоматическое обнаружение целей.
- **Grafana** — дашборд с p95 latency приложения.
- **Alertmanager + Telegram** — доставка firing и resolved-уведомлений.

### ☁️ Timeweb Cloud + Terraform

**Timeweb Cloud** — облачная платформа, на которой создаются VPC, Kubernetes-кластер и worker-ноды.

**Terraform 1.5.7** + провайдер **timeweb-cloud/timeweb-cloud 1.8.9** описывают:

- VPC `192.168.0.0/24` в зоне `ru-3`;
- Kubernetes-кластер `v1.37.4+k0s.0` с сетью Calico;
- группу из 2 worker-нод: 2 vCPU, 2 GiB RAM, 40 GiB диск;
- S3-бакет `observability-tfstate` для remote state.

State хранится в S3 Timeweb Cloud (`https://s3.twcstorage.ru`, регион `ru-1`), а конфигурация разделена на два слоя: `terraform/bootstrap` создаёт бакет для состояния, `terraform/live` управляет кластером.

### ⚙️ GitHub Actions

В репозитории настроены два независимых CI/CD-пайплайна:

**1. Инфраструктура (`.github/workflows/terraform.yaml`)**
- `check` — `terraform fmt -check -recursive`, `terraform init -backend=false`, `terraform validate`;
- `plan` — запускается на pull request и публикует результат в GitHub Step Summary;
- `apply` — запускается только при push в `main`, с окружением `production` и защитой через concurrency-группу.

**2. Платформа и мониторинг (`.github/workflows/platform.yaml`)**
- `validate` — запускается на pull request и push в `main`: скачивает зафиксированные версии Helm-чартов, выполняет `helm lint`, рендер через `helm template` и проверку синтаксиса всех YAML-манифестов в `deploy/`;
- `deploy` — запускается только после успешной валидации при push в `main` (окружение `production`): подключается к кластеру через `KUBE_CONFIG_B64`, синхронизирует `ExternalSecret`, разворачивает `ingress-nginx`, `kube-prometheus-stack`, `PrometheusRule` и `podinfo` с флагом `--rollback-on-failure`, после чего выполняет post-deploy проверки.


<img width="1875" height="896" alt="image" src="https://github.com/user-attachments/assets/348158f1-49d6-4e36-a339-07d66d4d8e80" />

<img width="1920" height="902" alt="image" src="https://github.com/user-attachments/assets/e783201a-e811-49c8-a889-3f843fa28169" />



Секреты Timeweb, S3 и доступ к кластеру передаются через GitHub Environment Secrets (`production`): `TWC_TOKEN`, `TF_STATE_ACCESS_KEY`, `TF_STATE_SECRET_KEY`, `KUBE_CONFIG_B64`.

### ☸️ Kubernetes + k0s

Кластер разворачивается в Timeweb Cloud на базе **k0s**. Kubernetes используется как единая платформа для приложения, ingress-контроллера, операторов и системы мониторинга.

Ключевые namespace:

- `monitoring` — Prometheus, Grafana, Alertmanager, Prometheus Operator;
- `podinfo` — демонстрационное приложение;
- `ingress-nginx` — ingress-контроллер;
- `external-secrets` — External Secrets Operator и Vault AppRole.

### 🧩 Helm

Все кластерные приложения устанавливаются Helm-чартами с зафиксированными values-файлами:

- `ingress-nginx` — входная точка трафика;
- `kube-prometheus-stack` — полный стек мониторинга;
- `podinfo/podinfo` версии **7.1.0** — демонстрационное приложение.

### 🔐 HashiCorp Vault + External Secrets Operator

Секреты не хранятся в Git. **External Secrets Operator** через `ClusterSecretStore` `vault-backend` забирает данные из **Vault KV v2** с авторизацией через **AppRole**.

ExternalSecret-объекты синхронизируют секреты в namespace `monitoring`:

| ExternalSecret | Kubernetes Secret | Назначение |
|---|---|---|
| `grafana-admin` | `grafana-admin` | Логин и пароль администратора Grafana |
| `telegram-alertmanager` | `telegram-alertmanager` | `bot_token` и `chat_id` для Telegram |

Обновление секретов выполняется каждые 15 минут (`refreshInterval: 15m`).

### 🌐 ingress-nginx

**ingress-nginx** публикует сервисы наружу. Контроллер работает как `ClusterIP`, а отдельный сервис `ingress-nginx-controller-lb` типа **LoadBalancer** предоставляет внешний IP с поддержкой протоколов Timeweb Cloud (`k8s.timeweb.cloud/proto-http` и `proto-tcp`).

Через Ingress доступны:

- `grafana.amerkahnov.com` — Grafana;
- `podinfo.amerkahnov.com` — Podinfo.

### 📊 kube-prometheus-stack

<img width="1880" height="970" alt="image" src="https://github.com/user-attachments/assets/9ffe0043-f238-4a69-b0c2-54f4d12f490f" />

<img width="1280" height="666" alt="image" src="https://github.com/user-attachments/assets/c77751b1-70f6-4235-9dd6-6a3631b7e832" />

Основу мониторинга составляет Helm-чарт **kube-prometheus-stack**, включающий:

- **Prometheus Operator** — управление Prometheus, ServiceMonitor и PrometheusRule;
- **Prometheus** — сбор и хранение метрик, retention 3 дня;
- **Grafana** — визуализация и дашборды;
- **Alertmanager** — маршрутизация и доставка алертов;
- **kube-state-metrics** — состояние объектов Kubernetes;
- **node-exporter** — метрики нод.

В `values.yaml` настроены:

- `serviceMonitorSelectorNilUsesHelmValues: true`;
- `ruleSelectorNilUsesHelmValues: true`;
- метка `release: kube-prometheus-stack` для ServiceMonitor и PrometheusRule;
- ingress для Grafana;
- Telegram-получатель в Alertmanager.

### 🚨 Alertmanager + Telegram

<img width="2327" height="1554" alt="image" src="https://github.com/user-attachments/assets/9e9086c6-e732-4c11-a0b7-f47e56006a27" />

Alertmanager отправляет уведомления в Telegram:

- маршрут для `severity =~ "warning|critical"`;
- отдельный маршрут для `Watchdog`;
- `send_resolved: true` — приходит и firing-, и resolved-сообщение;
- `group_wait: 30s`, `group_interval: 5m`, `repeat_interval: 4h`.

### 📦 Podinfo

**Podinfo 7.1.0** — демонстрационное приложение и источник метрик.

<img width="1280" height="664" alt="image" src="https://github.com/user-attachments/assets/e62598f5-dea5-4680-b901-b9d2755325f8" />

В `deploy/podinfo/values.yaml` заданы:

- `replicaCount: 2`;
- `serviceMonitor.enabled: true` с интервалом 15 секунд;
- метка `release: kube-prometheus-stack` для ServiceMonitor;
- `Ingress` на `podinfo.amerkahnov.com`;
- requests: `100m` CPU и `64Mi` памяти.

Readiness- и liveness-пробы чарт включает сам: `/readyz` и `/healthz`.

## Архитектура

<img width="1189" height="1203" alt="image" src="https://github.com/user-attachments/assets/455c7d30-854a-4401-a4c6-5fe29cdbd3a5" />

## Структура репозитория

```text
.
├── .github/
│   └── workflows/
│       ├── terraform.yaml              # CI/CD инфраструктуры: fmt, validate, plan, apply
│       └── platform.yaml               # CI/CD платформы: lint, template, Helm deploy
├── terraform/
│   ├── bootstrap/                      # S3-бакет для remote state
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   ├── veriables.tf
│   │   └── versions.tf
│   └── live/                           # VPC, Kubernetes-кластер, node group
│       ├── backend.tf
│       ├── main.tf
│       ├── outputs.tf
│       ├── variables.tf
│       └── versions.tf
├── deploy/
│   ├── external-secrets/
│   │   ├── cluster-secret-store.yaml   # ClusterSecretStore vault-backend
│   │   └── external-secrets.yaml       # grafana-admin, telegram-alertmanager
│   ├── ingress-nginx/
│   │   ├── values.yaml                 # контроллер как ClusterIP
│   │   └── loadbalancer.yaml           # внешний LoadBalancer-сервис
│   ├── kube-prometheus-stack/
│   │   ├── values.yaml                 # Prometheus, Grafana, Alertmanager
│   │   └── rules/
│   │       └── podinfo.yaml            # PrometheusRule с алертами
│   └── podinfo/
│       └── values.yaml                 # приложение, ServiceMonitor, Ingress
├── docs/
│   └── images/                         # скриншоты для README
├── README.md
└── .gitignore
