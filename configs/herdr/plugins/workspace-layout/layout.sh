#!/bin/bash
# Builds the standard tab set in a Herdr workspace, all rooted at its cwd:
#   IA (agent picker; reviewr only with HERDR_LAYOUT_REVIEWR=1, else cmd+r) | Services (2x2 shells) | Git (lazygit) | Code (nvim) | Console
# Linked git worktrees get only IA + Console.
# A workspace whose label starts with "agent:" is one an orchestrator opened to
# drive an agent itself: its IA pane stays a plain shell (no agent picker, no
# reviewr diff pane), so the orchestrator's own command is the only thing typed
# there and no prompt waits for a key.
# Only touches a workspace that is still a single pane, so it never clobbers
# a layout you already arranged (or one restored after a server restart).
set -euo pipefail

HERDR="${HERDR_BIN_PATH:-herdr}"
JQ=/usr/bin/jq
command -v "$JQ" >/dev/null || JQ=jq

ctx="${HERDR_PLUGIN_CONTEXT_JSON:-{\}}"
ws="${HERDR_WORKSPACE_ID:-$("$JQ" -r '.workspace_id // empty' <<<"$ctx")}"
[ -n "$ws" ] || { echo "no workspace in context" >&2; exit 0; }

ws_json=$("$HERDR" workspace get "$ws")
pane_count=$("$JQ" -r '.result.workspace.pane_count' <<<"$ws_json")
if [ "$pane_count" != 1 ]; then
  echo "workspace $ws already has $pane_count panes; leaving it alone"
  exit 0
fi

root_tab=$("$JQ" -r '.result.workspace.active_tab_id' <<<"$ws_json")
root_pane=$("$HERDR" pane list --workspace "$ws" | "$JQ" -r '.result.panes[0].pane_id')
cwd=$("$JQ" -r '.workspace_cwd // .focused_pane_cwd // empty' <<<"$ctx")
[ -n "$cwd" ] || cwd=$("$HERDR" pane get "$root_pane" | "$JQ" -r '.result.pane.cwd')

new_tab() { # label -> prints root pane id
  "$HERDR" tab create --workspace "$ws" --cwd "$cwd" --label "$1" --no-focus \
    | "$JQ" -r '.result.root_pane.pane_id'
}
split() { # pane direction -> prints new pane id
  "$HERDR" pane split "$1" --direction "$2" --cwd "$cwd" --no-focus \
    | "$JQ" -r '.result.pane.pane_id'
}

label=$("$JQ" -r '.result.workspace.label // empty' <<<"$ws_json")
if [[ "$label" == agent:* ]]; then
  "$HERDR" tab rename "$root_tab" IA >/dev/null
  new_tab Console >/dev/null
  "$HERDR" tab focus "$root_tab" >/dev/null
  echo "layout applied to $ws ($cwd), agent workspace: plain shell, no picker or reviewr"
  exit 0
fi

# IA: reuse the workspace's initial tab. reviewr's diff pane is NOT opened by default: it is
# heavy on a big repo and nobody asked for it yet; cmd+r (config.toml) toggles it. Set
# HERDR_LAYOUT_REVIEWR=1 to get the old behaviour of opening it on the right of the IA pane.
"$HERDR" tab rename "$root_tab" IA >/dev/null
# pick-agent.sh asks which agent to start (claude, pi, ...; enter = claude)
picker="$HOME/.config/herdr/scripts/pick-agent.sh"
if [ -x "$picker" ]; then
  "$HERDR" pane run "$root_pane" "$picker" >/dev/null
else
  "$HERDR" pane run "$root_pane" claude >/dev/null
fi
if [ "${HERDR_LAYOUT_REVIEWR:-0}" = 1 ] \
  && ! "$HERDR" pane list --workspace "$ws" | "$JQ" -e '.result.panes[] | select(.label == "reviewr")' >/dev/null; then
  # Opened as reviewr's own plugin pane (not `herdr-reviewr` in a plain split) so its toggle
  # (cmd+r) recognizes it and the binary resolves inside the plugin dir
  "$HERDR" plugin pane open --plugin persiyanov.reviewr --entrypoint pane --placement split \
    --target-pane "$root_pane" --direction right --cwd "$cwd" --no-focus >/dev/null \
    || echo "reviewr not available, IA tab has the agent picker only" >&2
fi

# Worktree workspaces are short-lived side branches: just IA + Console
is_worktree=$("$JQ" -r '.result.workspace.worktree.is_linked_worktree // false' <<<"$ws_json")
# Herdr only tags workspaces it opened as worktrees; a plain workspace whose
# cwd is a linked worktree has its own git dir apart from the common one
if [ "$is_worktree" != true ]; then
  git_dir=$(git -C "$cwd" rev-parse --path-format=absolute --git-dir 2>/dev/null || true)
  common_dir=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
  [ -n "$git_dir" ] && [ "$git_dir" != "$common_dir" ] && is_worktree=true
fi

if [ "$is_worktree" != true ]; then
  # Services: 2x2 grid of shells
  top_left=$(new_tab Services)
  top_right=$(split "$top_left" right)
  split "$top_left" down >/dev/null
  split "$top_right" down >/dev/null

  git_pane=$(new_tab Git)
  "$HERDR" pane run "$git_pane" lazygit >/dev/null

  code_pane=$(new_tab Code)
  "$HERDR" pane run "$code_pane" nvim >/dev/null
fi

new_tab Console >/dev/null

"$HERDR" tab focus "$root_tab" >/dev/null
echo "layout applied to $ws ($cwd)$([ "$is_worktree" = true ] && echo ', worktree')"
