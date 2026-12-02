#!/bin/sh
# Language update for BookedUp, Slide Thru and StarTier on the AppHub server.
# Safe by design: only updates a folder that is a git copy of the right app with no local edits,
# and only moves forward to the newest main (never overwrites changes made on the server).
# Anything it can't do safely is listed at the end instead.

say() { printf '%s\n' "$*"; }
SKIPPED=""
DONE=""

update_app() {   # $1 = repo name on GitHub (Stonez215/<name>)
  name="$1"; found=""
  for d in /opt/*/ /root/*/ /srv/*/ /home/*/*/; do
    [ -d "$d/.git" ] || continue
    url=$(git -C "$d" remote get-url origin 2>/dev/null)
    case "$url" in *[Ss]tonez215/"$name"|*[Ss]tonez215/"$name".git) found="${d%/}"; break;; esac
  done
  if [ -z "$found" ]; then SKIPPED="$SKIPPED\n- $name: no git copy found on this server"; return; fi
  say ""; say "=== $name in $found ==="
  if [ -n "$(git -C "$found" status --porcelain --untracked-files=no)" ]; then
    SKIPPED="$SKIPPED\n- $name: $found has changes made on the server, left alone"; return
  fi
  before=$(git -C "$found" rev-parse --short HEAD)
  git -C "$found" checkout -q main 2>/dev/null
  if ! git -C "$found" pull -q --ff-only origin main; then
    SKIPPED="$SKIPPED\n- $name: could not download from GitHub (sign-in or network)"; return
  fi
  after=$(git -C "$found" rev-parse --short HEAD)
  say "code: $before -> $after"
  if [ -f "$found/docker-compose.yml" ] || [ -f "$found/compose.yml" ]; then
    (cd "$found" && docker compose up -d --build) || { SKIPPED="$SKIPPED\n- $name: rebuild failed in $found"; return; }
  fi
  DONE="$DONE\n- $name ($found)"
}

update_app bookedup
update_app slidethru
update_app startier

say ""
say "================ RESULT ================"
[ -n "$DONE" ] && printf "Updated:%b\n" "$DONE"
[ -n "$SKIPPED" ] && printf "Not updated:%b\n" "$SKIPPED"
say ""
say "Folders in /opt:"; ls /opt
say ""
say "Running apps:"; docker ps --format '{{.Names}}  ({{.Status}})' | head -30
