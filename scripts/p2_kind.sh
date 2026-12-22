#!/usr/bin/env bash
# Modul Praktikum P2, Langkah 4. Jalankan dari akar repositori setelah deploy/.env diisi.
# PERUBAHAN dari modul: kata sandi untuk Secret diambil dari deploy/.env, tidak ditulis di skrip.
set -euo pipefail
set -a; . deploy/.env; set +a
docker build -q -t musiwatch/api:0.2.0 api/
kind get clusters 2>/dev/null | grep -qx musiwatch || kind create cluster --name musiwatch
kind load docker-image musiwatch/api:0.2.0 --name musiwatch
kubectl create secret generic api-secret \
  --from-literal=DATABASE_URL="postgresql://musiwatch:${DB_PASSWORD}@db:5432/musiwatch" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f deploy/k8s/api.yaml
kubectl rollout status deployment/musiwatch-api --timeout=180s
