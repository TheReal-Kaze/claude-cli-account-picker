# Claude account picker for bash (Git Bash on Windows, Linux, macOS bash 3.2+).
# Sourced from ~/.bashrc by the installer. Typing `claude` lists every saved login
# (email / name / plan) and lets you pick one, or press N to log in to another account
# in a fresh, empty config folder (~/.claude-accN).
# The menu is skipped when CLAUDE_CONFIG_DIR is already set, -p/--print is used,
# or input is not a terminal.

_claude_info() {  # $1 = .claude.json path -> "email  -  name  [plan]"
  [ -f "$1" ] || return
  local email name plan
  email=$(grep -o '"emailAddress": *"[^"]*"' "$1" | head -1 | sed 's/.*: *"\(.*\)"/\1/')
  [ -n "$email" ] || return
  name=$(grep -o '"displayName": *"[^"]*"' "$1" | head -1 | sed 's/.*: *"\(.*\)"/\1/')
  plan=$(grep -o '"planDisplayName": *"[^"]*"' "$1" | head -1 | sed 's/.*: *"\(.*\)"/\1/')
  if [ -z "$plan" ]; then  # e.g. claude_pro -> Pro
    plan=$(grep -o '"organizationType": *"claude_[^"]*"' "$1" | head -1 | sed 's/.*"claude_\(.*\)"/\1/')
    plan="$(echo "${plan:0:1}" | tr a-z A-Z)${plan:1}"
  fi
  echo "$email  -  $name  [$plan]"
}

# Path in the form the PowerShell picker also writes, so both share one "last account" file.
_claude_native() {
  if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else printf '%s\n' "$1"; fi
}

claude() {
  if [ -n "$CLAUDE_CONFIG_DIR" ] || [ ! -t 0 ] || [[ " $* " == *" -p "* ]] || [[ " $* " == *" --print "* ]]; then
    command claude "$@"; return
  fi
  local picker="$HOME/.claude/picker"
  local dirs=("$HOME/.claude") infos spare="" d info i k dir line
  infos=("$(_claude_info "$HOME/.claude.json")")
  # ~/.claude-acc2, -acc3, ... in number order
  while IFS= read -r d; do
    [ -d "$d" ] || continue
    info=$(_claude_info "$d/.claude.json")
    if [ -n "$info" ]; then dirs+=("$d"); infos+=("$info"); elif [ -z "$spare" ]; then spare="$d"; fi
  done < <(for d in "$HOME"/.claude-acc*; do [ -d "$d" ] && echo "${d##*.claude-acc} $d"; done | sort -n | cut -d' ' -f2-)

  # weekly usage saved by the optional claude-hud extra (empty when there is none)
  local usage=() ush="$picker/account-usage.mjs"
  if [ -f "$ush" ] && command -v node >/dev/null 2>&1; then
    while IFS= read -r line; do usage+=("${line%$'\r'}"); done < <(node "$ush" "${dirs[@]}")
  fi

  local labels=() n sel=0 seq
  for i in "${!dirs[@]}"; do labels+=("[$((i+1))] ${infos[$i]:-(not logged in)}${usage[$i]:+   ${usage[$i]}}"); done
  labels+=("[N] Log in to another account (fresh setup)")
  n=${#labels[@]}

  # start on the account used last
  local lastf="$picker/last-account" last=""
  [ -f "$lastf" ] && last=$(tr -d '\r\n' < "$lastf")
  for i in "${!dirs[@]}"; do [ "$(_claude_native "${dirs[$i]}")" = "$last" ] && sel=$i; done

  # bash 3.2 (macOS) only takes whole seconds for `read -t`
  local esc_wait=0.05
  [ "${BASH_VERSINFO[0]}" -lt 4 ] && esc_wait=1

  echo "Which Claude account?  (Up/Down + Enter, or press 1-9 / N, Esc = cancel)"
  printf '\033[?25l'                                 # hide cursor
  while true; do
    for i in "${!labels[@]}"; do
      if [ "$i" -eq "$sel" ]; then printf '\033[2K\033[30;46m> %s\033[0m\n' "${labels[$i]}"
      else printf '\033[2K  %s\n' "${labels[$i]}"; fi
    done
    IFS= read -rsn1 k
    if [ "$k" = $'\033' ]; then
      seq=""; read -rsn2 -t "$esc_wait" seq
      case "$seq" in
        '[A') sel=$(( (sel - 1 + n) % n )) ;;
        '[B') sel=$(( (sel + 1) % n )) ;;
        '')   printf '\033[?25h'; echo "Cancelled."; return ;;
      esac
    elif [ -z "$k" ]; then break                     # Enter
    elif [ "$k" = "n" ] || [ "$k" = "N" ]; then sel=$((n-1)); break
    elif [[ "$k" =~ ^[1-9]$ ]] && [ "$k" -lt "$n" ]; then sel=$((k-1)); break
    fi
    printf '\033[%dA' "$n"                           # move back up to redraw
  done
  printf '\033[?25h'                                 # show cursor

  if [ "$sel" -eq $((n-1)) ]; then
    # reuse a folder whose login never finished, otherwise make the next one
    if [ -n "$spare" ]; then dir="$spare"; else
      i=2; while [ -e "$HOME/.claude-acc$i" ]; do i=$((i+1)); done
      dir="$HOME/.claude-acc$i"; mkdir -p "$dir"
    fi
    echo "-> New account in $dir (log in when Claude asks)"
  else
    dir="${dirs[$sel]}"; echo "-> ${infos[$sel]:-$dir}"
  fi

  _claude_native "$dir" > "$lastf" 2>/dev/null

  # Claude Code never remembers "Yes, I trust this folder" for the home folder. If
  # ~/.claude/picker/home-start-dir names a folder, a start from home happens there instead.
  local startf="$picker/home-start-dir" start="" back="" rc=0
  if [ -f "$startf" ] && [ "$PWD" -ef "$HOME" ]; then
    start=$(tr -d '\r\n' < "$startf")
    case "$start" in "~"*) start="$HOME${start#\~}" ;; esac
    if [ -n "$start" ] && command -v cygpath >/dev/null 2>&1; then start=$(cygpath -u "$start"); fi
    if [ -n "$start" ] && mkdir -p "$start" 2>/dev/null; then
      back="$PWD"
      if cd "$start"; then echo "-> Starting in $start"; else back=""; fi
    fi
  fi

  if [ "$dir" = "$HOME/.claude" ]; then
    command claude "$@"; rc=$?
  else
    # Other accounts use the main account's skills, plugins and MCP servers.
    local cfg="" share="$picker/account-share.mjs"
    if [ -f "$share" ] && command -v node >/dev/null 2>&1; then cfg=$(node "$share" "$dir"); fi
    # --mcp-config is only valid for a normal session, not for subcommands
    case "$1" in agents|attach|auth|auto-mode|doctor|gateway|import|install|logs|mcp|plugin|plugins|purge|respawn|rm|setup-token|stop|kill|ultrareview|update|upgrade) cfg="" ;; esac
    [[ " $* " == *"mcp-config"* ]] && cfg=""
    if [ -n "$cfg" ]; then CLAUDE_CONFIG_DIR="$dir" command claude "$@" --mcp-config "$cfg"; rc=$?
    else CLAUDE_CONFIG_DIR="$dir" command claude "$@"; rc=$?; fi
  fi
  [ -n "$back" ] && cd "$back"
  return $rc
}
