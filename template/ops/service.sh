#!/usr/bin/env bash
# Generate and enable systemd user units for this project (names start with PROJECT_SLUG).
#   ops/service.sh job <job> [--print]          timer that runs ops/run-job.sh <job>
#   ops/service.sh remote-control [--print]     keeps the project reachable from claude.ai/code and the mobile app
# --print shows the units without installing anything.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
. "$root/.claude/project.conf"
[[ "$PROJECT_SLUG" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo "set PROJECT_SLUG in .claude/project.conf first" >&2; exit 1; }
[[ "$root" != *[[:space:]%]* ]] || { echo "project path cannot contain spaces or %" >&2; exit 1; }
units="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
kind="${1:-}"; shift || true
path="Environment=PATH=%h/.local/bin:%h/.bun/bin:/usr/local/bin:/usr/bin:/bin"

case "$kind" in
  job)
    job="${1:?usage: service.sh job <job> [--print]}"; shift
    [[ "$job" =~ ^[a-z0-9-]+$ ]] && [ -f "$root/ops/jobs/$job.md" ] || { echo "job not found: $job" >&2; exit 1; }
    schedule="$(sed -n '1,4s/^schedule:[[:space:]]*//p' "$root/ops/jobs/$job.md")"
    [ -n "$schedule" ] || { echo "$job has no schedule:" >&2; exit 1; }
    name="$PROJECT_SLUG-job-$job"; enable="$name.timer"
    service="[Unit]
Description=$PROJECT_SLUG agent job $job

[Service]
Type=oneshot
WorkingDirectory=$root
$path
ExecStart=$root/ops/run-job.sh $job"
    timer="[Unit]
Description=Schedule of $name

[Timer]
OnCalendar=$schedule
Persistent=true

[Install]
WantedBy=timers.target"
    ;;
  remote-control)
    name="$PROJECT_SLUG-remote-control"; enable="$name.service"; timer=""
    service="[Unit]
Description=Claude Code Remote Control - $PROJECT_SLUG
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=$root
$path
ExecStart=%h/.local/bin/claude remote-control --spawn same-dir --remote-control-session-name-prefix $PROJECT_SLUG
Restart=on-failure
RestartSec=10

[Install]
WantedBy=default.target"
    ;;
  *) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1 ;;
esac

if [ "${1:-}" = "--print" ]; then
  echo "# $name.service"; echo "$service"
  [ -z "$timer" ] || { echo; echo "# $name.timer"; echo "$timer"; }
  exit 0
fi
[ $# -eq 0 ] || { echo "unknown option: $1" >&2; exit 1; }
mkdir -p "$units"
echo "$service" >"$units/$name.service"
[ -z "$timer" ] || echo "$timer" >"$units/$name.timer"
systemctl --user daemon-reload
systemctl --user enable --now "$enable"
echo "enabled: $enable"
