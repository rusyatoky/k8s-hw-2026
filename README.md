# Практическое задание с kubernetes

**Курс «Современные облачные системы»**

Разработайте HTTP-сервер для загрузки и скачивания файлов, разверните его вместе с MinIO в кластере K3s и покажите, что несмотря на рестарт контейнера данные из минио не теряются

## Что развернуть

| Компонент | Образ | Ресурсы Kubernetes |
|---|---|---|
| HTTP-сервер | Собственный образ, свой кастомный сервер на удобном вам языке | `Deployment` для запуска сервера и `Service` типа `NodePort` для доступа по адресу `http://localhost:7272` |
| MinIO | Стандартный публичный образ MinIO. | `StatefulSet` с постоянным томом (PV), который выделяет Local Path Provisioner |

Сервер должен поддерживать две операции:

- **POST** — принимает файл от клиента и записывает его в MinIO (write запрос)
- **GET** — читает запрошенный файл из MinIO и возвращает его клиенту (read запрос)

Придумайте свой сценарий: какие файлы хранятся, зачем пользователь их загружает и как указывает, какой файл хочет скачать. Конкретные маршруты и смысл запросов определите самостоятельно.

## Что положить в репозиторий

| Путь | Содержимое |
|---|---|
| `server_image/` | Исходный код HTTP-сервера, `Dockerfile` и остальные файлы, необходимые для сборки образа сервера |
| `k8s/` | Манифесты ресурсов Kubernetes |
| `screenshots/` | Скриншоты с запуском команд и не только |
| Корень репозитория | Четыре Bash-скрипта, описанные ниже. |

## Скрипты

Считайте, что Docker и K3s уже установлены.

| Команда | Что она делает |
|---|---|
| `./create.sh` | Собирает образ HTTP-сервера, отправляет его в локальный registry, доступный K3s, и создаёт все необходимые ресурсы Kubernetes, включая Deployment сервера и StatefulSet MinIO |
| `./write.sh <filename>` | Принимает путь к файлу и отправляет его на HTTP-сервер POST-запросом |
| `./read.sh <filename>` | Принимает имя файла и скачивает его с HTTP-сервера GET-запросом |
| `./stop_minio.sh` | Удаляет Pod MinIO. StatefulSet должен создать его заново с тем же постоянным томом |

## Про скриншоты

Необходимо 2 скриншота.
Первый из web gui minio, который показывает загруженные файлы.

На втором скриншоте необходимо будет показать команды, описанные ниже. Скриншот показывает, что вы действительно что-то запускали. Нужно уместить всё что ниже в один скриншот (постарайтесь, включайте туда только необходимое и самое важное)

1. **Создайте ресурсы.** Сначала выполните команды `kubectl` вручную, по одной. Эти же команды затем включите в `create.sh`. После создания ресурсов покажите вывод `kubectl get pods`.
2. **Загрузите файл.** Отправьте его через `./write.sh <filename>`.
3. **Покажите данные на узле.** Выполните `ls` для каталога, который Local Path Provisioner выделил под том MinIO.
4. **Удалите Pod MinIO.** `kubectl delete pod`, затем с помощью `kubectl get pods` убедитесь, что MinIO снова готов к работе.
5. **Проверьте сохранность файла.** Выполните `./read.sh <filename>` и сравните скачанный файл с исходным, например командой `cmp` или по контрольным суммам.

## Конспекты

На Linux с Docker и K3s выполните `./create.sh`. Нужны доступ к Docker, настроенный kubectl и curl версии 7.87 или новее.

Для NodePort 7272 нужно расширить стандартный диапазон портов K3s. В `/etc/rancher/k3s/config.yaml` добавить

```yaml
service-node-port-range: "7000-32767"
```

Перезапустить K3s командой `sudo systemctl restart k3s`.

`./write.sh ./lecture.txt` загружает конспект в бакет `notes`. Имя объекта совпадает с именем файла. После `./stop_minio.sh` скачайте его командой `./read.sh lecture.txt`. Результат появится в `downloads/lecture.txt`. При скачивании сервер читает файл целиком в память, поэтому приложение рассчитано на обычные учебные конспекты.

Для входа в консоль выполните `kubectl port-forward svc/minio 9001:9001` и откройте http://localhost:9001. Логин `student`. Пароль можно посмотреть командой `kubectl get secret notes-minio-login -o jsonpath='{.data.MINIO_ROOT_PASSWORD}' | base64 -d`.

Образ MinIO взят из публичного зеркала `mttjsc/minio`. В манифесте закреплён digest версии `RELEASE.2025-04-22T22-12-26Z`.

Проверка проведена в Linux на K3s через GitHub Actions. На скриншотах показаны команды проверки и содержимое бакета после пересоздания Pod. Запросы к серверу идут через NodePort 7272.

### Проверка

Для проверки вручную сначала нужно собрать образ, запустить registry и создать secret командами из начала `create.sh`. Затем по очереди выполнить

```bash
kubectl apply -f k8s/minio-service.yaml
kubectl apply -f k8s/minio.yaml
kubectl rollout status statefulset/minio
kubectl apply -f k8s/pod.yaml
kubectl apply -f k8s/notes-service.yaml
kubectl rollout status deployment/notes
kubectl get pods

echo "Конспект лекции" > lecture.txt
./write.sh lecture.txt

pv=$(kubectl get pvc data-minio-0 -o jsonpath='{.spec.volumeName}')
dir=$(kubectl get pv "$pv" -o jsonpath='{.spec.hostPath.path}{.spec.local.path}')
sudo ls "$dir/notes"

kubectl delete pod minio-0
kubectl rollout status statefulset/minio
kubectl wait --for=condition=Ready pod/minio-0 --timeout=3m
kubectl get pods

./read.sh lecture.txt
cmp lecture.txt downloads/lecture.txt
```

Команда `cmp` ничего не выводит, если файлы совпадают.
