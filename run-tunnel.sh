#!/usr/bin/env zsh
set -euo pipefail

ENDPOINT_DIR="$HOME/ai-smart-home-endpoint"
LOG_FILE="/tmp/cloudflared-quick.log"
: > "$LOG_FILE"

TUNNEL_PID=""
cleanup() {
  if [[ -n "$TUNNEL_PID" ]] && kill -0 "$TUNNEL_PID" 2>/dev/null; then
    kill "$TUNNEL_PID" 2>/dev/null || true
    wait "$TUNNEL_PID" 2>/dev/null || true
  fi
}
trap cleanup INT TERM HUP

cloudflared tunnel --url http://127.0.0.1:8000 >"$LOG_FILE" 2>&1 &
TUNNEL_PID=$!

URL=""
for _ in {1..30}; do
  URL=$(grep -oE 'https://[-a-z0-9]+\.trycloudflare\.com' "$LOG_FILE" | head -n 1 || true)
  [[ -n "$URL" ]] && break
  sleep 1
done

[[ -n "$URL" ]] || { cleanup; echo "Timed out waiting for trycloudflare URL"; exit 1; }
echo "Live tunnel: $URL"

cd "$ENDPOINT_DIR"
printf '{"api":"%s"}\n' "$URL" > endpoint.json
git add endpoint.json
git commit -m "chore: update tunnel url" --allow-empty
git push

echo "Tunnel is staying alive. Press Ctrl+C to stop."
wait "$TUNNEL_PID"