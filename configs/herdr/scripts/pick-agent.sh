#!/bin/bash
# Asks which coding agent to start in this pane, then execs it.
# The workspace-layout plugin runs it in the IA tab of new workspaces.
# Enter starts the first one (claude); `s` leaves a plain shell.
#
# Agents are the known CLIs found on PATH, plus machine-specific ones from
# ~/.config/herdr/agents.local (not in the repo), one `name=command` per line:
#   pilot=PILOT_ENV=local node ~/work/pilot/bin/pilot.mjs
#
# In the pilot repo (or a worktree of it: bin/pilot.mjs at the git root) it
# also offers "pilot qa" and "pilot prod": pilot against that gateway here, plus
# `make dev-web-app GATEWAY=<gw>` (Vite with hot reload, so the page follows the
# agent's edits) in a pane on the right, 1/4 of the tab wide. Dependencies are
# installed only when node_modules is missing (the pilot repo's own provisioning
# decides for the root): the worktree was already provisioned, and a second `npm ci` deletes node_modules
# under any agent already running in this checkout (ENOTEMPTY).
# PICK_PILOT_WEB=build serves the compiled client instead (`web --rebuild`, no reload).
set -u

HERDR="${HERDR_BIN_PATH:-herdr}"
JQ=/usr/bin/jq
command -v "$JQ" >/dev/null || JQ=jq
root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)

# Root dependencies: the pilot repo's own provisioning is idempotent and leaves a complete
# install alone (a cloned or already-installed node_modules keeps an old mtime, so comparing it
# with the lockfile would wrongly say "stale"). Without that script, install only when missing.
install_root_deps() {
  if [ -f "$1/scripts/provision-worktree.sh" ]; then
    bash "$1/scripts/provision-worktree.sh" "$1"
  else
    [ -f "$1/node_modules/.package-lock.json" ] || npm ci
  fi
}

# First TCP port at or above $1 that nothing listens on.
free_port() {
  local p="$1"
  while lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; do p=$((p + 1)); done
  echo "$p"
}

# pick-agent.sh --pilot <gateway>
if [ "${1:-}" = --pilot ]; then
  gw="$2"
  cd "$root" || exit 1
  install_root_deps "$root" || { echo "installing dependencies failed, not starting pilot"; exit 1; }
  if [ -n "${HERDR_PANE_ID:-}" ]; then
    # ratio = share this pane keeps, so the new one is 1/4 of the tab width
    ratio=$("$HERDR" pane layout --pane "$HERDR_PANE_ID" | "$JQ" -r --arg p "$HERDR_PANE_ID" '
      .result.layout as $l | ($l.panes[] | select(.pane_id == $p).rect.width) as $w
      | [1 - $l.area.width / 4 / $w, 0.3] | max')
    web=$("$HERDR" pane split "$HERDR_PANE_ID" --direction right --ratio "$ratio" --cwd "$root" --no-focus \
      | "$JQ" -r '.result.pane.pane_id')
    "$HERDR" pane rename "$web" "pilot web $gw" >/dev/null
    if [ "${PICK_PILOT_WEB:-dev}" = build ]; then
      webcmd="node bin/pilot.mjs --gateway=$gw web --rebuild"
    else
      # free ports, so two worktrees do not fight over 4317 / 5173 / 4318
      webcmd="PILOT_DEV_BACKEND_PORT=$(free_port 4317) PILOT_DEV_CLIENT_PORT=$(free_port 5173) PILOT_DEV_ARTIFACT_PORT=$(free_port 4318) make dev-web-app GATEWAY=$gw"
    fi
    # give pilot a head start, then install the web app's deps (if missing) and start the web UI
    "$HERDR" pane run "$web" "sleep 3; { [ -f web/app/node_modules/.package-lock.json ] || npm --prefix web/app ci; } && $webcmd" >/dev/null
  fi
  if command -v pilot >/dev/null; then
    exec pilot --gateway="$gw"
  fi
  exec node bin/pilot.mjs --gateway="$gw"
fi

names=() cmds=()
for a in claude pi codex opencode; do
  command -v "$a" >/dev/null && { names+=("$a"); cmds+=("$a"); }
done

if [ -f "$root/bin/pilot.mjs" ]; then
  for gw in qa prod; do names+=("pilot $gw"); cmds+=("'$0' --pilot $gw"); done
fi

local_agents="$HOME/.config/herdr/agents.local"
if [ -f "$local_agents" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ""|\#*) continue ;; esac
    names+=("${line%%=*}")
    cmds+=("${line#*=}")
  done <"$local_agents"
fi

start() { exec bash -c "${cmds[$1]}"; }

[ ${#names[@]} -eq 0 ] && { echo "no coding agent found"; exit 0; }
[ ${#names[@]} -eq 1 ] && start 0

printf '\n  Start which agent?\n\n'
for i in "${!names[@]}"; do
  printf '   %d) %s%s\n' $((i + 1)) "${names[$i]}" "$([ "$i" = 0 ] && echo '  (enter)')"
done
printf '   s) shell\n\n  > '

while true; do
  IFS= read -rsn1 key
  case "$key" in
    "") start 0 ;;
    s|S) echo; exit 0 ;;
    [1-9])
      if [ "$key" -le ${#names[@]} ]; then
        echo "${names[$((key - 1))]}"
        start $((key - 1))
      fi
      ;;
  esac
done
