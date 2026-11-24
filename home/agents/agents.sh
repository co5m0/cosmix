dir="${XDG_RUNTIME_DIR:-/tmp}/agents"
# \x1f, not tab: read collapses empty fields between whitespace separators
sep=$'\x1f'
mkdir -p "$dir"

# One row per live agent: status, cwd, pid, tmux pane, nvim socket
live() {
  for f in "$dir"/*; do
    [ -f "$f" ] || continue
    IFS=$sep read -r status cwd pid pane nvim <"$f"
    if kill -0 "$pid" 2>/dev/null; then
      printf '%s\t%s\t%s\t%s\t%s\n' "$status" "$cwd" "$pid" "$pane" "$nvim"
    else
      rm -f "$f"
    fi
  done
}

case "${1:-}" in
hook)
  IFS=$sep read -r session ntype cwd < <(jq -r '[.session_id, .notification_type // "", .cwd // ""] | join("\u001f")')
  [ "$ntype" = idle_prompt ] && exit 0
  if [ "$2" = end ]; then
    rm -f "$dir/$session"
    exit 0
  fi
  # pi sets AGENT_PID; for Claude Code, find the claude ancestor
  pid=${AGENT_PID:-$$}
  until [ -n "${AGENT_PID:-}" ] || [[ "$(cat "/proc/$pid/comm")" == *claude* ]]; do
    pid=$(awk '/^PPid:/{print $2}' "/proc/$pid/status")
    [ "$pid" -gt 1 ] || exit 0
  done
  printf '%s\x1f%s\x1f%s\x1f%s\x1f%s\n' "$2" "$cwd" "$pid" "${TMUX_PANE:-}" "${NVIM:-}" >"$dir/$session.tmp"
  mv "$dir/$session.tmp" "$dir/$session"
  ;;
status)
  live | awk -F'\t' '{ n[$1]++ } END {
    if (n["input"]) printf " ✋%d", n["input"]
    if (n["busy"]) printf " ⚙%d", n["busy"]
    if (n["done"]) printf " ✓%d", n["done"]
  }'
  ;;
pick)
  sel=$(live | awk -F'\t' -v home="$HOME" '{
    rank = $1 == "input" ? 0 : $1 == "done" ? 1 : $1 == "busy" ? 2 : 3
    icon = $1 == "input" ? "✋" : $1 == "done" ? "✓" : $1 == "busy" ? "⚙" : "·"
    # Catppuccin Macchiato: yellow, green, sapphire, overlay0
    rgb = $1 == "input" ? "238;212;159" : $1 == "done" ? "166;218;149" : $1 == "busy" ? "125;196;228" : "110;115;141"
    sub("^" home, "~", $2)
    printf "%d\037%s\037%s\037%s\037\033[38;2;%sm%s %-5s\033[0m  %s\n", rank, $3, $4, $5, rgb, icon, $1, $2
  }' | sort -n | fzf --ansi --delimiter="$sep" --with-nth=5 --no-sort \
    --layout=reverse --info=inline-right --no-scrollbar --pointer='▌' --prompt='  ' \
    --color='bg:#24273a,bg+:#363a4f,fg:#cad3f5,fg+:#cad3f5,hl:#ed8796,hl+:#ed8796' \
    --color='prompt:#7dc4e4,pointer:#7dc4e4,info:#6e738d,gutter:#24273a,separator:#363a4f') || exit 0
  IFS=$sep read -r _ pid pane nvim _ <<<"$sel"
  if [ -n "$pane" ]; then
    tmux switch-client -t "$(tmux display -p -t "$pane" '#{session_name}')"
    tmux select-window -t "$pane"
    tmux select-pane -t "$pane"
  fi
  if [ -n "$nvim" ]; then
    # instances started before agent_focus existed only get the tmux jump
    nvim --server "$nvim" --remote-expr "luaeval('_G.agent_focus and _G.agent_focus(_A) or 0', $pid)" >/dev/null 2>&1 || true
  fi
  ;;
*)
  echo "usage: agents hook <busy|input|done|idle|end> | status | pick" >&2
  exit 1
  ;;
esac
