#!/usr/bin/env bash
# SessionStart: show active tasks and worktrees with unpublished work. Output goes into the session context.
set -uo pipefail
cat >/dev/null
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" || exit 0

pending="$(grep -rlE '\{\{[^}]+\}\}' CLAUDE.md .claude/agents .claude/skills products ops/jobs --include='*.md' 2>/dev/null | tr '\n' ' ')"
[ -n "$pending" ] && echo "Projeto ainda não configurado (lacunas {{...}} em: $pending). Termine a configuração pelo projeto instalador antes de qualquer task."

# Meetings that ended without a decision: their participants are gone, only the notes remain.
open="$(grep -lE '^- \*\*Situação:\*\* (em andamento|aguardando)' meetings/*.md 2>/dev/null | tr '\n' ' ')"
[ -n "$open" ] && echo "Reuniões em aberto: $open"

tasks=()
for d in tasks/*/; do
  [ -f "$d/task.md" ] || continue
  tasks+=("$(basename "$d")")
done

alerts=()
for wt in worktrees/*/*/; do
  [ -e "$wt/.git" ] || continue
  wt="${wt%/}"
  base="$(git -C "$wt" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
  dirty="$(git -C "$wt" status --porcelain 2>/dev/null | head -1)"
  [ -n "$dirty" ] && alerts+=("$wt: alterações não commitadas")
  if git -C "$wt" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
    ahead="$(git -C "$wt" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
    [ "$ahead" != "0" ] && alerts+=("$wt: $ahead commit(s) sem push")
  elif [ -n "$(git -C "$wt" log --oneline "$base"..HEAD 2>/dev/null | head -1)" ]; then
    alerts+=("$wt: branch com commits e sem upstream (nunca publicada)")
  fi
done

if [ ${#tasks[@]} -eq 0 ] && [ ${#alerts[@]} -eq 0 ]; then
  echo "Nenhuma task ativa em tasks/."
  exit 0
fi
[ ${#tasks[@]} -gt 0 ] && echo "Tasks ativas em tasks/: ${tasks[*]}"
if [ ${#alerts[@]} -gt 0 ]; then
  echo "Atenção nas worktrees:"
  printf -- '- %s\n' "${alerts[@]}"
fi
exit 0
