#!/usr/bin/env bash
# Kumpulkan bukti Praktik 2: Compose, tiga varian Dockerfile, docker stats, kind, pemulihan pod, limit memori 32Mi.
# Prasyarat: Docker + Compose v2, kind, kubectl, python3, dan deploy/.env. Jalankan dari akar repositori.
# Keluaran: docs/p2/*.txt
set -euo pipefail
OUT=docs/p2; mkdir -p $OUT
DC="docker compose -f deploy/docker-compose.yml"
catat() { echo "\$ $*"; "$@" 2>&1; echo; }
tunggu_api() { for _ in $(seq 60); do curl -fsS "$1/health/ready" >/dev/null 2>&1 && return 0; sleep 1; done; echo "API tidak siap: $1" >&2; return 1; }
detik() { python3 -c "print(f'{$2-$1:.2f}')"; }

echo "## versi alat"
{ docker --version; docker compose version; kind version; kubectl version --client; uname -r; nproc; free -h; } 2>&1 | tee $OUT/00_lingkungan.txt

echo "## 1. Docker Compose dan checkpoint 1"
{
  echo "\$ docker compose -f deploy/docker-compose.yml up -d --build"
  $DC up -d --build --quiet-pull > /tmp/up.log 2>&1 || { cat /tmp/up.log; exit 1; }
  tail -8 /tmp/up.log; echo
  tunggu_api http://localhost:8000
  catat $DC ps
  catat curl -s localhost:8000/health/live
  catat curl -s localhost:8000/health/ready
  echo "# uji volume: tulis satu baris, hapus kontainer, nyalakan lagi, baca kembali"
  PSQL="$DC exec -T db psql -U musiwatch -d musiwatch -c"
  catat $PSQL "CREATE TABLE uji_volume (catatan text)"
  catat $PSQL "INSERT INTO uji_volume VALUES ('ditulis sebelum down')"
  catat $DC down
  catat $DC up -d
  tunggu_api http://localhost:8000
  catat $PSQL "SELECT * FROM uji_volume"
  catat $PSQL "DROP TABLE uji_volume"
  catat docker volume ls
  catat $DC logs --tail 12 api
} 2>&1 | tee $OUT/01_compose.txt

echo "## 2. docker stats"
{
  ID=$($DC ps -q | tr '\n' ' ')
  sleep 10
  echo "# idle"
  catat docker stats --no-stream $ID
  echo "# selama 200 permintaan beruntun GET /v1/stations?limit=500 (gzip), satu contoh per detik"
  docker stats --format '{{.Name}} cpu={{.CPUPerc}} mem={{.MemUsage}} ({{.MemPerc}}) pids={{.PIDs}}' $ID > /tmp/stats.txt 2>/dev/null & P=$!
  sleep 2
  T0=$(date +%s.%N); GAGAL=0
  for _ in $(seq 200); do curl -fsS --compressed -o /dev/null "localhost:8000/v1/stations?limit=500" || GAGAL=$((GAGAL+1)); done
  T1=$(date +%s.%N)
  sleep 1; kill $P; wait $P 2>/dev/null || true
  sed 's/\x1b\[[0-9;?]*[A-Za-z]//g' /tmp/stats.txt | grep 'api-1' | uniq
  echo; echo "200 permintaan selesai dalam $(detik $T0 $T1) detik, gagal $GAGAL"
} 2>&1 | tee $OUT/02_stats.txt
$DC down >/dev/null 2>&1

echo "## 3. tiga varian Dockerfile"
{
  cd api
  docker pull -q python:3.12-slim; docker pull -q python:3.12
  declare -A DF=([slim]=Dockerfile [full]=variants/Dockerfile.full [nocache]=variants/Dockerfile.nocache)
  cp app/main.py /tmp/main.asli
  for v in slim full nocache; do docker build -q -f ${DF[$v]} -t musiwatch/api:$v . >/dev/null; done
  echo "# ukuran image"; catat docker images musiwatch/api
  for v in slim full nocache; do echo "$v: $(docker image inspect -f '{{.Size}}' musiwatch/api:$v) byte"; done
  echo; echo "# waktu build ulang setelah satu baris main.py berubah (3 ulangan, detik)"
  for i in 1 2 3; do for v in slim full nocache; do
    cp /tmp/main.asli app/main.py; echo "# ubah $i $v" >> app/main.py
    T0=$(date +%s.%N); docker build --progress=plain -f ${DF[$v]} -t musiwatch/api:$v . > /tmp/b_$v.log 2>&1; T1=$(date +%s.%N)
    echo "ulangan $i $v: $(detik $T0 $T1)"
  done; done
  cp /tmp/main.asli app/main.py
  for v in slim nocache; do echo; echo "# langkah pada build ulang terakhir, varian $v"; grep -E '^#[0-9]+ (\[[ 0-9]+/[0-9]+\]|CACHED|DONE)' /tmp/b_$v.log; done
  cd ..
} 2>&1 | tee $OUT/03_varian.txt

echo "## 4. kind, checkpoint 2"
scripts/p2_kind.sh 2>&1 | tee $OUT/04_kind_deploy.txt
siap() {   # jumlah pod siap yang bukan pod lama ($1 = daftar uid lama)
  kubectl get pods -l app=musiwatch-api -o json | python3 -c '
import json, sys
lama = set(sys.argv[1].split())
n = 0
for p in json.load(sys.stdin)["items"]:
    if p["metadata"]["uid"] in lama or p["metadata"].get("deletionTimestamp"): continue
    n += any(c["type"] == "Ready" and c["status"] == "True" for c in p["status"].get("conditions", []))
print(n)' "$1"
}
{
  catat kubectl get pods,svc -o wide
  kubectl port-forward svc/musiwatch-api 8080:80 >/dev/null 2>&1 & P=$!
  tunggu_api http://localhost:8080
  catat curl -s localhost:8080/health/ready
  kill $P; wait $P 2>/dev/null || true
  for i in 1 2 3; do
    LAMA=$(kubectl get pods -l app=musiwatch-api -o jsonpath='{.items[*].metadata.uid}')
    echo "# ulangan $i: hapus semua pod"
    T0=$(date +%s.%N)
    catat kubectl delete pod -l app=musiwatch-api --wait=false
    until [ "$(siap "$LAMA")" = 3 ]; do sleep 0.3; done
    T1=$(date +%s.%N)
    catat kubectl get pods
    echo "ulangan $i: 3 pod baru Ready dalam $(detik $T0 $T1) detik"; echo
    sleep 35
  done
  catat kubectl scale deployment musiwatch-api --replicas=5
  catat kubectl rollout status deployment/musiwatch-api --timeout=120s
  catat kubectl get pods
  catat kubectl logs -l app=musiwatch-api --tail=4
  catat kubectl scale deployment musiwatch-api --replicas=3
} 2>&1 | tee $OUT/05_kind_uji.txt

echo "## 5. limit memori 32Mi"
{
  echo "# percobaan A: hanya limits.memory yang diubah, sesuai teks modul"
  sed 's/memory: 1Gi/memory: 32Mi/' deploy/k8s/api.yaml > /tmp/a.yaml
  catat kubectl apply -f /tmp/a.yaml || echo "(ditolak API server)"
  echo; echo "# percobaan B: requests.memory ikut diturunkan ke 32Mi"
  sed 's/memory: 1Gi/memory: 32Mi/; s/memory: 512Mi/memory: 32Mi/' deploy/k8s/api.yaml > /tmp/b.yaml
  catat kubectl apply -f /tmp/b.yaml
  for s in 15 30 45 60 90; do sleep $([ $s = 90 ] && echo 30 || echo 15); echo "# detik ke-$s"; catat kubectl get pods; done
  BARU=$(kubectl get pods -l app=musiwatch-api --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}')
  catat kubectl describe pod "$BARU"
  echo "\$ kubectl logs $BARU --previous"; kubectl logs "$BARU" --previous 2>&1 | tail -8 || true
  echo; echo "# kembalikan nilai semula"
  catat kubectl apply -f deploy/k8s/api.yaml
  catat kubectl rollout status deployment/musiwatch-api --timeout=180s
  catat kubectl get pods,svc
} 2>&1 | tee $OUT/06_memori_32mi.txt
