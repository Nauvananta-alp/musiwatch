++ openssl rand -hex 16
+ echo DB_PASSWORD=ae4ca7a1f2b62f0099cfed8f58408df1
+ scripts/gen_keys.sh
...+++++++++++++++++++++++++++++++++++++++*....+...............+.+++++++++++++++++++++++++++++++++++++++*..........+......+.......+..+.......+......+...+......+...........+.......+...+........+....+..+...+.+..+.........+....+.....+....+...+.........+...+.....................+..+...............+.........+......+...+......+.+...+......+...+......+..+..........+..+.+......+.....+.+.................+............+.........+.......+........+..........+..+...................+...+...+...............+..+.+............+..+...............+...+....+.....+.+...............+..+.+......+...+..+...+.+..+...+.+...+...+...+...........+.....................+.........++++++
...+...+..+....+..............+...+............+.+......+...........+.......+..+.........+.+..............+.......+..+...+.......+..+.+...+.........+......+..+.........+++++++++++++++++++++++++++++++++++++++*..........+......+.+.....+.+........+.+......+.....+....+...+...+...+..+...+......+.+.........+........+...+....+......+...+......+........+.+++++++++++++++++++++++++++++++++++++++*...+.........+.....+....+..+.....................+.......+.....+......+......+.........+.+.........+..+.......+...........+.+......+........+.........+.......+...+.....+..........+........+...+....+...........+.+........+...............+............+....+..+...+......+.+...+...........+...+......+....+...+..+......++++++
writing RSA key
OK: deploy/secrets diabaikan Git
+ scripts/gen_certs.sh
Created a new local CA 💥
The local CA is now installed in the system trust store! ⚡️
ERROR: no Firefox and/or Chrome/Chromium security databases found
The local CA is already installed in Java's trust store! 👍
Note: the local CA is not installed in the Firefox and/or Chrome/Chromium trust store.
Run "mkcert -install" for certificates to be trusted automatically ⚠️
Created a new certificate valid for the following names 📜
 - "api.musiwatch.test"
 - "localhost"
 - "127.0.0.1"
 - "10.0.2.2"
The certificate is at "deploy/certs/api.pem" and the key at "deploy/certs/api-key.pem" ✅
It will expire on 22 March 2029 🗓
Root CA untuk dipasang di emulator: /home/runner/.local/share/mkcert/rootCA.pem
Emulator: Settings > Security > Encryption & credentials > Install a certificate > CA certificate
+ docker compose -f deploy/docker-compose.yml up -d --build --wait db
+ docker compose -f deploy/docker-compose.yml up -d
+ sleep 10
++ mkcert -CAROOT
+ curl -s --cacert /home/runner/.local/share/mkcert/rootCA.pem https://localhost:8443/health/ready
{"status":"ready"}++ scripts/login.sh petugas.ib musiwatch-lab-1
+ export TOKEN=<token>
+ TOKEN=<token>
+ scripts/test_sync.sh
1) baru        -> created
{"results":[{"id":"a989d1ef-13ec-4c6b-9b3a-ab680b105a49","status":"created","version":1}]}
2) kirim ulang -> duplicate
{"results":[{"id":"a989d1ef-13ec-4c6b-9b3a-ab680b105a49","status":"duplicate","version":1}]}
3) ubah v1     -> updated
{"results":[{"id":"a989d1ef-13ec-4c6b-9b3a-ab680b105a49","status":"updated","version":2}]}
4) ubah v1 lagi-> conflict
{"results":[{"id":"a989d1ef-13ec-4c6b-9b3a-ab680b105a49","status":"conflict","server_version":2}]}
5) hapus v2    -> updated (tombstone)
{"results":[{"id":"a989d1ef-13ec-4c6b-9b3a-ab680b105a49","status":"updated","version":3}]}
6) pull        -> baris dengan deleted=true dan change_seq terbaru
            "id": "a989d1ef-13ec-4c6b-9b3a-ab680b105a49",
            "version": 3,
            "deleted": true,
            "change_seq": 3
