#!/usr/bin/env bash
# Run a scheduled agent job headless: ops/run-job.sh <job> [--dry-run]
# ops/jobs/<job>.md starts with a 4-line header, then the prompt:
#   agent: <name>
#   schedule: <systemd OnCalendar expression>
#   allow: <comma-separated tools the job may use without a prompt>
#   write: <comma-separated tools that change something, blocked by --dry-run; "none" if there are none>
# The report goes to reports/<agent>/<date>-<job>.md and stderr to reports/<agent>/logs/.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
job="${1:?usage: run-job.sh <job> [--dry-run]}"
mode="${2:-}"
[ -z "$mode" ] || [ "$mode" = "--dry-run" ] || { echo "unknown option: $mode" >&2; exit 1; }
[[ "$job" =~ ^[a-z0-9-]+$ ]] || { echo "invalid job name: $job" >&2; exit 1; }
file="$root/ops/jobs/$job.md"
[ -f "$file" ] || { echo "job not found: $file" >&2; exit 1; }

field() { sed -n "1,4s/^$1:[[:space:]]*//p" "$file"; }
agent="$(field agent)"; allow="$(field allow)"; write="$(field write)"
if [ -z "$agent" ] || [ -z "$allow" ] || [ -z "$write" ]; then
  echo "$file needs agent:, schedule:, allow: and write: as its first 4 lines" >&2; exit 1
fi
if grep -rqF '{{' "$file" "$root/CLAUDE.md" "$root/.claude/agents" --include='*.md'; then
  echo "project not configured yet: finish it from the installer project" >&2; exit 1
fi
prompt="$(tail -n +5 "$file")"
args=(--agent "$agent" --permission-mode dontAsk --allowedTools "$allow")
if [ "$mode" = "--dry-run" ]; then
  [ "$write" = "none" ] || args+=(--disallowedTools "$write")
  prompt+=$'\n\nEnsaio: não crie nada. No relatório, escreva por inteiro o que você criaria.'
fi

out="$root/reports/$agent"
name="$(date +%Y-%m-%d-%H%M)-$job${mode:+-dry-run}"
mkdir -p "$out/logs"
cd "$root"
claude -p "${args[@]}" >"$out/$name.md" 2>"$out/logs/$name.log" <<<"$prompt"
echo "reports/$agent/$name.md"
