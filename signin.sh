#!/bin/sh
# Saves Reel Quick's Google and Apple sign-in settings on the AppHub server, then restarts Reel Quick.
# The client ID is public (it shows in every sign-in link). The secret is typed hidden and only saved in /opt/reelquick/.env.
trap 'stty echo 2>/dev/null || true' EXIT
ENV=/opt/reelquick/.env
say() { printf '%s\n' "$*"; }
setkey() { grep -v "^$1=" "$ENV" > "$ENV.tmp" || true; printf "%s='%s'\n" "$1" "$2" >> "$ENV.tmp"; mv "$ENV.tmp" "$ENV"; chmod 600 "$ENV"; }
[ -f "$ENV" ] || { say "STOPPED: Reel Quick's settings file isn't there. Send Claude a screenshot."; exit 1; }

setkey GOOGLE_CLIENT_ID 343680099815-8rb8dfirug9qqeaebr2arg288l0cdg3o.apps.googleusercontent.com
setkey APPLE_SERVICE_ID com.kingjordanmedia.reelquick.signin
if grep -q "^GOOGLE_CLIENT_SECRET='GOCSPX-" "$ENV"; then
  say "Google secret already saved."
else
  printf "Google client secret (starts with GOCSPX-). Right-click to paste; typing is hidden: "
  stty -echo; IFS= read -r S || S=''; stty echo; echo
  S=$(printf %s "$S" | tr -d ' \r\n')
  case "$S" in GOCSPX-*) setkey GOOGLE_CLIENT_SECRET "$S"; say "Google secret saved (ends in $(printf %s "$S" | tail -c 4)).";; *) say "STOPPED: that doesn't start with GOCSPX-. Nothing else changed."; exit 1;; esac
fi

docker compose -f /opt/reelquick/docker-compose.yml up -d --force-recreate
sleep 6
if curl -fsS -o /dev/null -w '%{redirect_url}' https://kingjordanapps.com/reelquick/api/auth/google/start | grep -q 'accounts.google.com'; then
  say "Google sign-in: WORKING"
else
  say "Google sign-in: NOT working yet. Send Claude a screenshot."
fi
if curl -fsS -o /dev/null -w '%{redirect_url}' https://kingjordanapps.com/reelquick/api/auth/apple/start | grep -q 'appleid.apple.com'; then
  say "Apple sign-in: WORKING"
else
  say "Apple sign-in: NOT working yet. Send Claude a screenshot."
fi
