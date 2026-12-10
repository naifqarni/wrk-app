#!/usr/bin/env bash
# Prints what the server answers on the routes the iOS app needs first. Never fails the job.
host="${1:-drive.ranlab.dev}"
base="${host#drive.}"
H=(-H 'x-pm-appversion: ios-drive@3.1.0' -H 'Accept: application/vnd.protonmail.v1+json')
for url in \
  "https://$host/api/core/v4/tests/ping" \
  "https://$host/api/auth/v4/modulus" \
  "https://$host/api/auth/modulus" \
  "https://$host/api/core/v4/domains/available?Type=signup" \
  "https://$host/api/feature/v2/frontend" \
  "https://account.$base/api/core/v4/domains/available?Type=signup" \
  "https://account-api.$base/core/v4/domains/available?Type=signup"; do
  printf '== %s\n' "$url"
  curl -sS -m 20 "${H[@]}" -w '\n[HTTP %{http_code}]\n' "$url" 2>&1 | head -c 600
  echo
done
echo "== DNS"
dig +short "$host" A; dig +short "$host" AAAA; dig +short "$host" HTTPS
echo "== HTTP versions"
curl -sS -m 20 -o /dev/null -w 'http %{http_version} %{http_code}\n' "https://$host/api/core/v4/tests/ping" || true
curl -sSI -m 20 "https://$host/api/core/v4/tests/ping" | grep -i '^alt-svc\|^server' || true
exit 0
