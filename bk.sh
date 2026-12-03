#!/bin/sh
# Swaps BookedUp's Anthropic key on the AppHub server for a new one, then restarts BookedUp.
# The new key is typed hidden and only saved in BookedUp's own settings file. Never prints a key.
trap 'stty echo 2>/dev/null || true' EXIT
say() { printf '%s\n' "$*"; }

say "=== Looking for BookedUp's settings ==="
FILES=$(grep -rlsE '^ANTHROPIC_API_KEY=' /opt /root /srv /data/coolify --include=.env 2>/dev/null | grep -v '/opt/reelquick/')
[ -n "$FILES" ] || { say "STOPPED: no settings file with an Anthropic key was found. Send Claude a screenshot."; exit 1; }
for f in $FILES; do
  end=$(grep -m1 '^ANTHROPIC_API_KEY=' "$f" | cut -d= -f2- | tr -d "'\" " | tail -c 5)
  say "Found: $f (key ends in $end)"
done
case "$FILES" in *data/coolify*) say ""; say "NOTE: a file under /data/coolify is managed by Coolify. Changing it here is undone the next time Coolify redeploys."; say "Send Claude a screenshot before going on."; exit 1;; esac

K=$(grep -m1 '^ANTHROPIC_API_KEY=' /opt/reelquick/.env 2>/dev/null | cut -d= -f2- | tr -d "'\" ")
if [ -n "$K" ]; then
  printf "Use Reel Quick's Anthropic key (ends in %s) for BookedUp too? Type y and press Enter: " "$(printf %s "$K" | tail -c 4)"
  IFS= read -r yn || yn=''
  case "$yn" in y|Y|yes|Yes) ;; *) K='';; esac
fi
if [ -z "$K" ]; then
  printf "New Anthropic key for BookedUp (starts with sk-ant-), typing is hidden: "
  stty -echo; IFS= read -r K || K=''; stty echo; echo
fi
case "$K" in sk-ant-*) ;; *) say "STOPPED: that doesn't start with sk-ant-. Nothing was changed."; exit 1;; esac

for f in $FILES; do
  cp "$f" "$f.before-key-swap"
  grep -v '^ANTHROPIC_API_KEY=' "$f.before-key-swap" > "$f"
  printf "ANTHROPIC_API_KEY='%s'\n" "$K" >> "$f"; chmod 600 "$f" "$f.before-key-swap"
  d=$(dirname "$f")
  say ""; say "=== Restarting the app in $d ==="
  (cd "$d" && docker compose up -d) || say "Restart failed in $d. Send Claude a screenshot."
  say "Saved. New key ends in $(printf %s "$K" | tail -c 4). The old settings are kept in $f.before-key-swap"
done
