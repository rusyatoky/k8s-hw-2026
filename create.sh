#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

image=localhost:5000/notes-server:1
if ! curl -fsS http://localhost:5000/v2/ >/dev/null 2>&1; then
    if docker container inspect notes-registry >/dev/null 2>&1; then
        docker start notes-registry
    else
        docker run -d --name notes-registry -p 127.0.0.1:5000:5000 registry:2
    fi
    curl -fsS --retry 15 --retry-connrefused http://localhost:5000/v2/ >/dev/null
fi

docker build -t "$image" server_image
docker push "$image"
sudo k3s ctr -n k8s.io images pull --plain-http "$image"

if ! kubectl get secret notes-minio-login >/dev/null 2>&1; then
    kubectl create secret generic notes-minio-login \
        --from-literal=MINIO_ROOT_USER=student \
        --from-literal=MINIO_ROOT_PASSWORD="$(openssl rand -hex 16)"
fi

kubectl apply -f k8s/minio-service.yaml
kubectl apply -f k8s/minio.yaml
kubectl rollout status statefulset/minio --timeout=5m
kubectl apply -f k8s/pod.yaml
kubectl apply -f k8s/notes-service.yaml
kubectl rollout status deployment/notes --timeout=3m

# NodePort находится в стандартном диапазоне портов, для localhost делаем port-forward.
if ! curl -sS -o /dev/null http://localhost:7272/notes; then
    nohup kubectl port-forward svc/notes 7272:7272 > /tmp/notes-port.log 2>&1 < /dev/null &
    for i in {1..20}; do
        if curl -s -o /dev/null http://localhost:7272/notes; then
            exit 0
        fi
        sleep 1
    done
    cat /tmp/notes-port.log >&2
    exit 1
fi
