#!/usr/bin/env bash
# Bukti P4a sisi server: pytest sebelum/sesudah, TLS, port 8000 tertutup, secret, dan uji akses antarwilayah.
# Prasyarat: Docker, mkcert, deploy/.env, venv aktif dengan requirements + requirements-dev. Keluaran: docs/p4a/
set -euo pipefail
OUT=docs/p4a; mkdir -p $OUT
DC="docker compose -f deploy/docker-compose.yml"
set -a; . deploy/.env; set +a
[ -f deploy/secrets/jwt_private.pem ] || scripts/gen_keys.sh
[ -f deploy/certs/api.pem ] || scripts/gen_certs.sh
$DC up -d --build --quiet-pull > /tmp/up.log 2>&1 || { cat /tmp/up.log; exit 1; }
scripts/apply_users.sh >/dev/null
CA="$(mkcert -CAROOT)/rootCA.pem"
for _ in $(seq 60); do curl -fsS --cacert "$CA" https://localhost:8443/health/ready >/dev/null 2>&1 && break; sleep 1; done
export DATABASE_URL="postgresql://musiwatch:${DB_PASSWORD}@localhost:5432/musiwatch"

echo "## pytest sebelum perbaikan"
W=$(mktemp -d)
git show "${SEBELUM:-b1760b5}:api/app/main.py" >/dev/null 2>&1 || { echo "commit P3 tidak ditemukan"; exit 1; }
git archive "${SEBELUM:-b1760b5}" api | tar -x -C "$W"
cp -r api/tests api/pytest.ini "$W/api/"
cp api/app/auth.py "$W/api/app/"     # hanya agar fixture bisa membuat token; tidak dipasang di main.py
{ echo "# kode aplikasi: akhir Praktik 3, uji: Praktik 4a"; echo '$ pytest -q'; (cd "$W/api" && pytest -q --tb=line -p no:cacheprovider 2>&1) || true; } | tee $OUT/pytest_sebelum.txt

echo "## pytest: kode paket P4a sebelum pemeriksaan baris lama ditambahkan"
W2=$(mktemp -d); cp -r api "$W2/"
python3 - "$W2/api/app/sync.py" <<'P'
import re, sys
p = sys.argv[1]; s = open(p).read()
s, n = re.subn(r'            # TAMBAHAN: periksa juga.*?                continue\n', '', s, count=1, flags=re.S)
assert n == 1; open(p, "w").write(s)
P
{ echo "# kode P4a tanpa pemeriksaan wilayah baris yang sudah ada"; echo '$ pytest -q'; (cd "$W2/api" && pytest -q --tb=line -p no:cacheprovider 2>&1) || true; } | tee $OUT/pytest_celah_push.txt

echo "## pytest sesudah perbaikan"
{ echo '$ pytest -v'; (cd api && pytest -v -p no:cacheprovider 2>&1); } | tee $OUT/pytest_sesudah.txt

echo "## TLS"
{
  echo '$ curl -v --cacert "$(mkcert -CAROOT)/rootCA.pem" https://localhost:8443/health/live'
  curl -sv --cacert "$CA" https://localhost:8443/health/live 2>&1 | grep -vE '^[{}] |bytes data|HTTP/2\] \[1\]'
  echo; echo '$ curl https://localhost:8443/health/live      # klien yang tidak memercayai CA mkcert'
  openssl req -x509 -newkey rsa:2048 -nodes -keyout /tmp/lain.key -out /tmp/lain.pem -subj "/CN=CA lain" -days 1 2>/dev/null
  curl -sS --capath /tmp/kosong --cacert /tmp/lain.pem https://localhost:8443/health/live 2>&1 | head -1 || true
  echo; echo '$ curl http://localhost:8000/health/live'
  curl -sS http://localhost:8000/health/live 2>&1 || true
  echo; echo '$ docker compose ps'; $DC ps
} | tee $OUT/tls.txt

echo "## otorisasi lewat API sungguhan"
{
  A=(curl -s --cacert "$CA" -w ' (HTTP %{http_code})\n')
  T=$(scripts/login.sh petugas.ib musiwatch-lab-1)
  echo "# login salah";                 "${A[@]}" https://localhost:8443/v1/auth/login -H 'content-type: application/json' -d '{"username":"petugas.ib","password":"salah"}'
  echo "# tanpa token";                 "${A[@]}" https://localhost:8443/v1/stations/S-001/measurements
  echo "# petugas.ib ke S-001 (wilayah sendiri)"; "${A[@]}" -o /dev/null -H "Authorization: Bearer $T" https://localhost:8443/v1/stations/S-001/measurements
  echo "# petugas.ib ke S-002 (wilayah lain)";    "${A[@]}" -H "Authorization: Bearer $T" https://localhost:8443/v1/stations/S-002/measurements
  echo; echo "# scripts/test_sync.sh lewat TLS dengan token"; TOKEN=$T scripts/test_sync.sh
} | tee $OUT/otorisasi.txt

echo "## secret"
{
  echo '$ git log --all --oneline -- deploy/secrets deploy/certs deploy/.env'; git log --all --oneline -- deploy/secrets deploy/certs deploy/.env; echo "(kosong bila tidak ada baris di atas)"
  echo; echo '$ git log --all -G"BEGIN (RSA |EC )?PRIVATE KEY" --oneline'; git log --all --oneline -G'BEGIN (RSA |EC )?PRIVATE KEY' ; echo "(kosong bila tidak ada baris di atas)"
  echo; echo '$ git check-ignore deploy/.env deploy/secrets/jwt_private.pem deploy/certs/api-key.pem'; git check-ignore deploy/.env deploy/secrets/jwt_private.pem deploy/certs/api-key.pem
  echo; echo '$ docker compose exec api ls -l /run/secrets/jwt'; $DC exec -T api ls -l /run/secrets/jwt
  echo; echo '$ docker compose exec api sh -c "touch /run/secrets/jwt/x"'; $DC exec -T api sh -c "touch /run/secrets/jwt/x" 2>&1 || true
  echo; echo '$ docker history musiwatch/api:0.4.0 | grep -ciE "private key|password"'; docker history --no-trunc musiwatch/api:0.4.0 | grep -ciE "private key|password" || true
} 2>&1 | tee $OUT/secret.txt
