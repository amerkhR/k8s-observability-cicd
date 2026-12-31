# Observability stack в Timeweb Cloud

Учебный стенд: кластер Kubernetes в Timeweb Cloud, ingress-nginx, Prometheus/Grafana/Alertmanager и приложение podinfo. Всё описано кодом в репозитории; секретов в истории git нет.

## Схема из трёх слоёв

1. **`terraform/bootstrap`** — один раз создаёт S3-бакет для remote state. Backend локальный, `terraform.tfstate` этого каталога не коммитится. Бакет создаётся один раз, повторный `terraform apply` из CI не предусмотрен. Удаление бакета уничтожит state кластера.
2. **`terraform/live`** — Kubernetes-кластер Timeweb и группа worker-нод. State лежит в S3-бакете из bootstrap (`live/terraform.tfstate`), ключи доступа передаются через `-backend-config` локально или через `AWS_*` в CI. Outputs: `cluster_id`, `cluster_status`, `kubeconfig` (sensitive).
3. **`deploy/` + GitHub Actions** — Helm values для ingress-nginx, kube-prometheus-stack и podinfo. `platform` workflow применяет их в кластер на push в `main`, а на pull request только проверяет.

## Зафиксированные версии

| Компонент | Версия |
| --- | --- |
| Terraform | 1.5.7 |
| Провайдер `timeweb-cloud/timeweb-cloud` | 1.8.9 |
| Kubernetes (k0s) | `v1.37.4+k0s.0` |
| Helm-чарт `ingress-nginx` | 4.15.1 |
| Helm-чарт `kube-prometheus-stack` | 96.14.1 |
| Helm-чарт `podinfo` | 7.1.0 |

Версии Helm-чартов закреплены в `.github/workflows/platform.yaml` и в этом README; `latest` не используется.

## Секреты и куда их класть

Создайте GitHub Environment `production` и добавьте в него секреты:

| Секрет | Назначение |
| --- | --- |
| `TWC_TOKEN` | API-токен Timeweb Cloud для Terraform |
| `TF_STATE_ACCESS_KEY` | Access key S3-бакета с state |
| `TF_STATE_SECRET_KEY` | Secret key S3-бакета с state |
| `GRAFANA_ADMIN_PASSWORD` | Пароль администратора Grafana (`admin`) |
| `TELEGRAM_BOT_TOKEN` | Токен Telegram-бота для Alertmanager |
| `TELEGRAM_CHAT_ID` | ID чата Telegram для Alertmanager |

Workflow сам создаёт в кластере Kubernetes Secrets `grafana-admin` и `alertmanager-telegram` из этих переменных; в `values.yaml` паролей и токенов нет. Локально для bootstrap используйте `export TF_VAR_twc_token=...`, а `terraform.tfstate` bootstrap храните в защищённом месте (не в git). Kubeconfig в репозиторий не коммитится.

Домен в Ingress задан заглушками `grafana.example.com` и `podinfo.example.com` в `deploy/kube-prometheus-stack/values.yaml` и `deploy/podinfo/values.yaml` — замените `example.com` на свой домен и направьте A-записи на внешний IP сервиса `ingress-nginx-controller`. Пока домена нет, используйте `kubectl port-forward`.

## Bootstrap (однократно)

```bash
cd terraform/bootstrap
export TF_VAR_twc_token=...
terraform init
terraform apply
terraform output
```

Заберите из output имя бакета, hostname, `access_key`, `secret_key`. Этот каталог после первичного создания бакета не трогайте.

## Локальная работа с кластером и проверки

```bash
cd terraform/live
terraform init \
  -backend-config="access_key=$TF_STATE_ACCESS_KEY" \
  -backend-config="secret_key=$TF_STATE_SECRET_KEY"
terraform output -raw kubeconfig > "$HOME/.kube/observability.yaml"
chmod 600 "$HOME/.kube/observability.yaml"
export KUBECONFIG="$HOME/.kube/observability.yaml"

kubectl get nodes
helm list -A
kubectl -n ingress-nginx get svc
```

После деплоя кластера через CI:

```bash
kubectl -n monitoring get pods
kubectl -n podinfo get pods

# Grafana: http://localhost:3000, логин admin, пароль из GRAFANA_ADMIN_PASSWORD
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80

# Prometheus
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090

# podinfo
kubectl -n podinfo port-forward svc/podinfo 9898:9898
curl -s localhost:9898/metrics | head
```

Проверьте в Grafana/Prometheus: все targets в Status → Targets в состоянии UP (включая podinfo), в Explore есть метрика `up`, в Prometheus → Rules видно правило `PodinfoTargetDown` и `PodinfoHighLatency`, Watchdog находится в состоянии Firing и сообщение приходит в Telegram.

Проверка алерта podinfo (после того как кластер поднят и правила применены):

```bash
kubectl -n podinfo scale deploy/podinfo --replicas=0
# подождите не менее 5 минут: должен прийти алерт PodinfoTargetDown в Telegram
kubectl -n podinfo scale deploy/podinfo --replicas=2
```

После возврата двух реплик алерт должен перейти в resolved (и прийти уведомление о снятии). В текущем репозитории зафиксирован сценарий проверки; если стенд ещё не развёрнут, выполните его после первого успешного `platform` деплоя.

Параметры чартов:

- Prometheus: retention 5 дней, requests `1 CPU / 2Gi RAM`;
- Alertmanager: 1 реплика, Telegram-уведомления, Watchdog идёт отдельным route;
- Grafana: Ingress с `ingressClassName: nginx`, пароль из Secret `grafana-admin`;
- podinfo: 2 реплики, requests `100m CPU / 64Mi RAM`, ServiceMonitor с меткой `release: kube-prometheus-stack`;
- встроенные правила kube-prometheus-stack включены, свои правила лежат в `deploy/kube-prometheus-stack/rules/podinfo.yaml`.

Persistence (PVC) для Prometheus/Alertmanager/Grafana на первом проходе намеренно выключен: чарт поднимается на `emptyDir`, история теряется при рестарте пода. После `kubectl get sc` укажите реальный StorageClass Timeweb в `prometheus.prometheusSpec.storageSpec`, `alertmanager.alertmanagerSpec.storage` и `grafana.persistence` отдельным PR.

## Как читать CI и plan в PR

- PR, меняющий `terraform/live/**`: job `check` запускает `terraform fmt -check -recursive`, `terraform init -backend=false` и `terraform validate` без секретов. Job `plan` получает секреты Timeweb/state, сохраняет `tfplan` и `plan.txt` артефактом `terraform-plan`, пишет план в summary и обновляет комментарий к PR. Только у job-ов `plan`/`apply` есть токен Timeweb; у job-а `plan` есть `pull-requests: write` для комментария.
- Push в `main` после мержа запускает job `apply` в environment `production` с concurrency-группой `terraform-live` и `cancel-in-progress: false`: новый apply встаёт в очередь, а не отменяет текущий.
- PR, меняющий `deploy/**`, запускает только `helm lint`/`helm template` для трёх чартов и проверку манифеста PrometheusRule. В кластер с PR ничего не ставится.
- Push в `main` с изменениями `deploy/**` запускает `platform` job в environment `production` с concurrency-группой `platform-deploy`: получает kubeconfig через `terraform output`, по порядку ставит ingress-nginx, kube-prometheus-stack, применяет правила podinfo и ставит podinfo, ждёт rollout и в `if: always()` удаляет kubeconfig.
- После появления workflow локальный `terraform apply` не делайте, чтобы не разойтись с CI в state.

## Как погасить стенд

Когда эксперимент закончен, удалите кластер из локальной машины с теми же backend-config (или дайте CI применить удаление через отдельный PR):

```bash
cd terraform/live
export TF_VAR_twc_token=...
terraform init \
  -backend-config="access_key=$TF_STATE_ACCESS_KEY" \
  -backend-config="secret_key=$TF_STATE_SECRET_KEY"
terraform destroy
```

Бакет state при этом оставьте: удаление бакета уничтожит state кластера.
