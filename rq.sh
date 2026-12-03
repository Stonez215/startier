#!/bin/sh
# Reel Quick install on the AppHub server: the main app (kingjordanapps.com/reelquick) and the
# video maker, both on this server for now. Safe to run again: it never deletes settings.
# Keys you type are hidden and only saved in /opt/reelquick/.env and /opt/reelquick/worker/.env.
set -e
trap 'stty echo 2>/dev/null || true' EXIT
DIR=/opt/reelquick
say() { printf '%s\n' "$*"; }
q() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/\\\\'/g")"; }
secret() { # secret VAR "question" -> hidden typing, Enter = skip
  printf "%s" "$2"; stty -echo; IFS= read -r v || v=''; stty echo; echo
  eval "$1=\$v"
}
setkey() { # setkey FILE NAME VALUE -> adds or replaces NAME=VALUE
  [ -n "$3" ] || return 0
  grep -v "^$2=" "$1" > "$1.tmp" || true
  printf '%s=%s\n' "$2" "$(q "$3")" >> "$1.tmp"; mv "$1.tmp" "$1"; chmod 600 "$1"
}

say "=== 1. Download Reel Quick ==="
if [ -d "$DIR/.git" ]; then
  git -C "$DIR" pull -q --ff-only origin master && say "Updated to the newest version."
else
  # Use the same GitHub sign-in this server already uses for BookedUp.
  url=""
  for d in /opt/*/ /root/*/ /srv/*/; do
    u=$(git -C "$d" remote get-url origin 2>/dev/null || true)
    case "$u" in *[Ss]tonez215/bookedup|*[Ss]tonez215/bookedup.git) url=$(printf '%s' "$u" | sed 's#bookedup\(\.git\)*$#reelquick.git#'); break;; esac
  done
  [ -n "$url" ] || url=https://github.com/Stonez215/reelquick.git
  if ! git clone -q "$url" "$DIR"; then
    say ""; say "STOPPED: this server couldn't download Reel Quick from GitHub (it's a private project)."
    say "Send Claude a screenshot of this message."; exit 1
  fi
  say "Downloaded."
fi
cd "$DIR"

say ""; say "=== 2. Main app settings ==="
if [ ! -f .env ]; then
  # setup.sh asks for the admin email and password, then starts the app.
  sh ./setup.sh
fi
if ! grep -qE "^STRIPE_SECRET_KEY=['\"]?[^'\" ]" .env; then
  BK=$(grep -h '^STRIPE_SECRET_KEY=' /opt/bookedup-ai/.env 2>/dev/null | head -1 | cut -d= -f2- | tr -d "'\"")
  if [ -n "$BK" ]; then
    printf "BookedUp's Stripe key was found (ends in %s). Use it for Reel Quick too? Type y and press Enter, or n: " "$(printf %s "$BK" | tail -c 5)"
    IFS= read -r yn || yn=''
    case "$yn" in y|Y|yes|Yes) setkey .env STRIPE_SECRET_KEY "$BK";; esac
  fi
  grep -qE "^STRIPE_SECRET_KEY=['\"]?[^'\" ]" .env || { secret K "Stripe secret key (starts with sk_live_), typing is hidden: "; setkey .env STRIPE_SECRET_KEY "$K"; }
fi
grep -qE "^ANTHROPIC_API_KEY=['\"]?[^'\" ]" .env || { secret K "Anthropic API key for script writing (starts with sk-ant-), or press Enter to skip: "; setkey .env ANTHROPIC_API_KEY "$K"; }
grep -q '^APP_SCHEME=' .env || setkey .env APP_SCHEME com.kingjordanmedia.reelquick
grep -q 'reelquick@kingjordanapps.com' .env && setkey .env SUPPORT_EMAIL support@kingjordanapps.com
grep -qE "^SUPPORT_EMAIL=['\"]?[^'\" ]" .env || setkey .env SUPPORT_EMAIL support@kingjordanapps.com
grep -q '^APP_HOSTS=' .env || setkey .env APP_HOSTS kingjordanapps.com
docker compose up -d --build --force-recreate

say ""; say "=== 3. Video maker (same server for now) ==="
W="$DIR/worker/.env"
if [ ! -f "$W" ]; then
  WK=$(grep '^WORKER_KEY=' .env | head -1 | cut -d= -f2- | tr -d "'")
  printf 'REELQUICK_URL=https://kingjordanapps.com/reelquick\nWORKER_KEY=%s\nWORKER_CONCURRENCY=2\n' "$WK" > "$W"; chmod 600 "$W"
fi
grep -qE "^FAL_KEY=['\"]?[^'\" ]" "$W" || { secret K "fal.ai key, typing is hidden: "; setkey "$W" FAL_KEY "$K"; }
grep -qE "^ELEVENLABS_API_KEY=['\"]?[^'\" ]" "$W" || { secret K "ElevenLabs API key, typing is hidden: "; setkey "$W" ELEVENLABS_API_KEY "$K"; }
(cd "$DIR/worker" && docker compose up -d --build)

say ""; say "=== 4. Check ==="
sleep 8
if curl -fsS https://kingjordanapps.com/reelquick/health | grep -q '"ok":true'; then say "Main app: WORKING"; else say "Main app: NOT answering yet (send Claude a screenshot)"; fi
if docker ps --format '{{.Names}}' | grep -qx reelquick-worker; then say "Video maker: RUNNING"; else say "Video maker: NOT running (send Claude a screenshot)"; fi
for k in STRIPE_SECRET_KEY ANTHROPIC_API_KEY SUPPORT_EMAIL; do grep -qE "^$k=['\"]?[^'\" ]" .env && say "$k: saved" || say "$k: not set"; done
for k in FAL_KEY ELEVENLABS_API_KEY; do grep -qE "^$k=['\"]?[^'\" ]" "$W" && say "$k: saved" || say "$k: not set"; done
