#!/bin/bash
set -euo pipefail

cat <<'SCRIPT' >/etc/profile.d/wolfctf-audit.sh
export HISTTIMEFORMAT="%F %T "
export HISTSIZE=100000
export HISTFILESIZE=200000
export HISTCONTROL=ignoredups:ignorespace

__wolfctf_log_cmd() {
  local raw
  raw="$(history 1 | sed 's/^[ ]*[0-9]\+[ ]*//')"
  local redacted
  redacted="$(printf "%s" "$raw" \
    | sed -E 's/WolfCTF\{[^}]+\}/WolfCTF{REDACTED}/g' \
    | sed -E 's/([Pp]assword|[Tt]oken|[Ss]ecret|apikey)(=|[[:space:]]+)[^[:space:]]+/\1\2REDACTED/g' \
    | sed -E 's/(sshpass[[:space:]]+-p)[[:space:]]+\S+/\1 REDACTED/g' \
    | sed -E 's/-----BEGIN[^-]+PRIVATE KEY-----.*-----END[^-]+PRIVATE KEY-----/REDACTED_BLOCK/g' \
  )"
  logger -t wolfctf_cmd "cwd=$PWD cmd=$(printf "%q" "$redacted")"
}
export PROMPT_COMMAND='history -a; __wolfctf_log_cmd'
SCRIPT

chmod +x /etc/profile.d/wolfctf-audit.sh

echo "wolfctf audit hook installed"
