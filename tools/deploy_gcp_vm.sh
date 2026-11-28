#!/usr/bin/env bash
set -euo pipefail

PROJECT="${GCP_PROJECT:-project-640b14f8-0334-452f-88f}"
ZONE="${GCP_ZONE:-us-west1-a}"
VM="${GCP_VM:-free-vm-01}"
ZIP_URL="https://github.com/PeterHung/aerofield-drone-simulator-godot-4.7.2-gemini-4-neon-high/releases/latest/download/aerofield-web.zip"

echo "[1/3] Downloading Godot 4.7.2 Web build..."
curl -fsSL "$ZIP_URL" -o /tmp/aerofield-web.zip
ls -lh /tmp/aerofield-web.zip

echo "[2/3] Copying bundle to ${VM} via IAP..."
gcloud compute scp /tmp/aerofield-web.zip "${VM}:/tmp/aerofield-web.zip" \
  --zone="$ZONE" --project="$PROJECT" --tunnel-through-iap --quiet

echo "[3/3] Extracting and starting aerofield-web.service on 127.0.0.1:8081..."
gcloud compute ssh "$VM" --zone="$ZONE" --project="$PROJECT" --tunnel-through-iap --quiet --command='
set -euo pipefail
sudo rm -rf /var/www/aerofield
sudo mkdir -p /var/www/aerofield
sudo python3 -m zipfile -e /tmp/aerofield-web.zip /var/www/aerofield
sudo chmod -R a+rX /var/www/aerofield
sudo rm -f /tmp/aerofield-web.zip

sudo tee /usr/local/bin/aerofield-web-server.py >/dev/null << "PYEOF"
#!/usr/bin/env python3
import http.server
import socketserver
import functools

class GodotWebHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
        ".js": "application/javascript; charset=utf-8",
        ".html": "text/html; charset=utf-8",
        ".svg": "image/svg+xml",
    }
    def end_headers(self):
        if self.path.endswith((".html", ".pck", ".js")) or self.path == "/":
            self.send_header("Cache-Control", "no-cache, must-revalidate")
        elif self.path.endswith(".wasm"):
            self.send_header("Cache-Control", "public, max-age=86400")
        super().end_headers()

class ReuseTCPServer(socketserver.ThreadingTCPServer):
    allow_reuse_address = True

handler = functools.partial(GodotWebHandler, directory="/var/www/aerofield")
with ReuseTCPServer(("127.0.0.1", 8081), handler) as httpd:
    httpd.serve_forever()
PYEOF
sudo chmod +x /usr/local/bin/aerofield-web-server.py

sudo tee /etc/systemd/system/aerofield-web.service >/dev/null << "UNITEOF"
[Unit]
Description=AEROFIELD Godot 4.7.2 Web Simulator
After=network.target

[Service]
Type=simple
User=www-data
Group=www-data
WorkingDirectory=/var/www/aerofield
ExecStart=/usr/bin/python3 /usr/local/bin/aerofield-web-server.py
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
UNITEOF

sudo systemctl daemon-reload
sudo systemctl enable --now aerofield-web.service
sudo systemctl restart aerofield-web.service
echo "=== SERVICE ==="
sudo systemctl is-active aerofield-web.service
echo "=== HTTP / ==="
curl -sI http://127.0.0.1:8081/ | head -n 6
echo "=== HTTP /index.wasm ==="
curl -sI http://127.0.0.1:8081/index.wasm | head -n 6
'

echo "DONE! Live URL: https://aerofield.peterswork.dpdns.org"
