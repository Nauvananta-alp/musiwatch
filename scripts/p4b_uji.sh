#!/usr/bin/env bash
# Eksperimen P4b: log + metrik, E1 (N+1 tanpa indeks), E2 (+ indeks), E3 (GROUP BY), dan perilaku health.
# Prasyarat: Docker, mkcert, deploy/.env. k6 dijalankan dari image grafana/k6. Keluaran: docs/p4b/
set -euo pipefail
OUT=docs/p4b; mkdir -p $OUT docs/img
DC="docker compose -f deploy/docker-compose.yml"
[ -f deploy/secrets/jwt_private.pem ] || scripts/gen_keys.sh
[ -f deploy/certs/api.pem ] || scripts/gen_certs.sh
CA="$(mkcert -CAROOT)/rootCA.pem"; cp "$CA" /tmp/ca.pem; chmod 644 /tmp/ca.pem
B=https://localhost:8443; C=(curl -s --cacert "$CA")
sql() { $DC exec -T db psql -U musiwatch -d musiwatch "$@"; }
siap() { for _ in $(seq 60); do "${C[@]}" -f $B/health/ready >/dev/null 2>&1 && return; sleep 1; done; echo "API tidak siap"; exit 1; }
SUMMARY_MODE=n1 $DC up -d --build --quiet-pull > /tmp/up.log 2>&1 || { cat /tmp/up.log; exit 1; }
siap; scripts/apply_users.sh >/dev/null

echo "## data uji"
{ sql < api/db/p4b/seed_300k.sql; sql -c "ANALYZE measurements"; sql -c "SELECT count(*) FROM measurements"; } | tee $OUT/seed.txt

echo "## log dan request ID"
TOKEN=$(scripts/login.sh)
{
  for s in S-001 S-003 S-005; do
    echo "\$ curl -D - .../v1/stations/$s/summary?days=30   (header respons)"
    "${C[@]}" -D - -o /dev/null -H "Authorization: Bearer $TOKEN" "$B/v1/stations/$s/summary?days=30" | tr -d '\r' | grep -iE '^HTTP|x-request-id'
  done
  echo; echo '$ docker compose logs api   (3 baris terakhir untuk /summary)'
  $DC logs --no-log-prefix api | grep '"path"' | grep summary | tail -3
  echo; echo '$ curl https://localhost:8443/metrics   (dari luar)'; "${C[@]}" -o /dev/null -w 'HTTP %{http_code}\n' $B/metrics
  echo; echo '$ target Prometheus'; curl -s localhost:9090/api/v1/targets | python3 -c 'import json,sys; [print(t["labels"]["job"], t["scrapeUrl"], t["health"]) for t in json.load(sys.stdin)["data"]["activeTargets"]]'
} | tee $OUT/log.txt

eksperimen() {   # $1 = nama, $2 = keterangan
  echo "## $1: $2"
  TOKEN=$(scripts/login.sh)
  ( while :; do docker stats --no-stream --format '{{.Name}} {{.CPUPerc}} {{.MemUsage}}' deploy-db-1 deploy-api-1; sleep 3; done > $OUT/$1_stats.txt 2>/dev/null ) & P=$!
  { echo "# $1: $2"; docker run --rm --network host --user "$(id -u):$(id -g)" -v "$PWD:/w" -v /tmp/ca.pem:/ca.pem:ro -w /w \
      -e SSL_CERT_FILE=/ca.pem -e BASE_URL=$B -e TOKEN="$TOKEN" -e OUT=$OUT/$1.json grafana/k6:latest run --quiet loadtest/summary.js 2>&1 || echo "(k6 keluar dengan kode $?: threshold tidak terpenuhi)"; } | tee $OUT/$1.txt
  kill $P; wait $P 2>/dev/null || true
  python3 - "$OUT/$1_stats.txt" <<'P' | tee -a $OUT/$1.txt
import statistics, sys
v = {}
for l in open(sys.argv[1]):
    n, c, *_ = l.split(); v.setdefault(n, []).append(float(c.rstrip("%")))
for n, x in v.items():   # abaikan pemanasan dan pendinginan: ambil sampel tengah
    t = x[len(x) // 4: len(x) * 4 // 5]
    print(f"CPU {n}: median {statistics.median(t):.0f}%, maks {max(x):.0f}%  ({len(x)} sampel)")
P
}
docker run --rm grafana/k6:latest version | tee $OUT/versi_k6.txt
{ echo "# sebelum indeks"; sql < api/db/p4b/explain_one_day.sql; } | tee $OUT/explain.txt
eksperimen e1 "satu query per hari, tanpa indeks"
sql < api/db/p4b/e2_create_index.sql
{ echo; echo "# sesudah indeks"; sql < api/db/p4b/explain_one_day.sql; } | tee -a $OUT/explain.txt
eksperimen e2 "satu query per hari, dengan indeks"
SUMMARY_MODE=groupby $DC up -d api >/dev/null 2>&1; siap
{ echo; echo "# satu query GROUP BY untuk 30 hari"; sql < api/db/p4b/explain_groupby.sql; } | tee -a $OUT/explain.txt
eksperimen e3 "satu query GROUP BY, dengan indeks"

echo "## dashboard"
python3 - <<'P' || echo "tangkapan layar gagal"
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    b = p.chromium.launch(channel="chrome"); g = b.new_page(viewport={"width": 1500, "height": 1080})
    g.goto("http://localhost:3000/d/red/musiwatch-red?orgId=1&from=now-17m&to=now&kiosk", wait_until="load")
    g.wait_for_timeout(15000); g.screenshot(path="docs/img/p4b_red.png"); b.close()
P

echo "## health saat database dihentikan"
{
  H() { for e in live ready; do printf '%s: ' $e; "${C[@]}" -w ' (HTTP %{http_code}, %{time_total} s)\n' $B/health/$e; done; }
  echo "# database hidup"; H
  $DC stop db >/dev/null 2>&1; echo "# database dihentikan"; H
  $DC start db >/dev/null 2>&1; T0=$(date +%s); until "${C[@]}" -f $B/health/ready >/dev/null 2>&1; do sleep 0.5; done
  echo "# database dinyalakan lagi: siap setelah $(( $(date +%s) - T0 )) detik"; H
  echo; $DC ps
} | tee $OUT/health.txt
