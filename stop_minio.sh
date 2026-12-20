#!/usr/bin/env bash
set -e

kubectl delete pod minio-0
kubectl rollout status statefulset/minio --timeout=3m
kubectl wait --for=condition=Ready pod/minio-0 --timeout=3m
