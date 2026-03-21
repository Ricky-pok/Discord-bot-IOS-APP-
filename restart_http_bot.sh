# Este script reemplaza el helper HTTP en la VM, reinicia el proceso
# y valida rápidamente que las rutas básicas respondan.
set -e

# Copia la versión preparada del archivo JS al directorio real del helper.
sudo cp /tmp/bot_receptor_http_vm.js /home/josenriquefelix/bot-receptor-http/index_bot_receptor_http.js
sudo chown josenriquefelix:josenriquefelix /home/josenriquefelix/bot-receptor-http/index_bot_receptor_http.js

# Mata el proceso anterior si todavía sigue vivo.
sudo pkill -f '/home/josenriquefelix/bot-receptor-http/index_bot_receptor_http.js' || true

# Levanta el helper en segundo plano como el usuario correcto.
sudo -u josenriquefelix bash -lc 'cd /home/josenriquefelix/bot-receptor-http && nohup node index_bot_receptor_http.js > http-api.log 2>&1 < /dev/null &'
sleep 4

# Verifica que el helper responda en las rutas más importantes.
python3 - <<'PY'
import urllib.request
for url in ['http://127.0.0.1:3100/health','http://127.0.0.1:3100/events/latest']:
    with urllib.request.urlopen(url, timeout=8) as r:
        print(url, r.status, r.read().decode()[:200])
PY
