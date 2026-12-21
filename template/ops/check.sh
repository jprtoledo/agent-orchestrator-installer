#!/usr/bin/env bash
# Check that the orchestrator is fully and consistently configured. Read-only.
# Covers placeholders, project.conf, change types, agents, skills and the guard.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root" || exit 1
fails=0
bad() { echo "✗ $*"; fails=$((fails + 1)); }

# 1. Placeholders
left="$(grep -rnoE '\{\{[^}]+\}\}' CLAUDE.md README.md .claude/agents .claude/skills ops/jobs --include='*.md' 2>/dev/null)"
[ -z "$left" ] || { bad "lacunas por preencher:"; sed 's/^/    /' <<<"$left"; }

# 2. project.conf
conf=.claude/project.conf
bash -n "$conf" 2>/dev/null || { bad "$conf tem erro de sintaxe"; echo "$fails problema(s)"; exit 1; }
. "$root/$conf"
[[ "${PROJECT_SLUG:-}" =~ ^[a-z0-9][a-z0-9-]*$ ]] || bad "PROJECT_SLUG vazio ou inválido"
for v in APPROVAL_PR APPROVAL_MERGE APPROVAL_DEPLOY; do
  case "${!v:-}" in auto|ask|deny) ;; *) bad "$v deve ser auto, ask ou deny" ;; esac
done
for v in PROTECTED_BRANCHES DENY_COMMANDS ASK_COMMANDS DEPLOY_COMMANDS READONLY_CLOUD TEST_PATHS; do
  grep -Eq "${!v:-}" <<<"" 2>/dev/null
  [ $? -le 1 ] || bad "$v não é uma regex válida: o guard deixaria passar"
done
[ -n "${PROTECTED_BRANCHES:-}" ] || bad "PROTECTED_BRANCHES vazio"

# 3. Change types: the same prefixes in project.conf and in the CLAUDE.md table
types="$(sed -n '/^## Tipos de alteração/,/^## [^T]/p' CLAUDE.md)"
for p in ${BRANCH_PREFIXES:-}; do
  [[ "$p" =~ ^[a-z0-9][a-z0-9-]*$ ]] || bad "prefixo inválido em BRANCH_PREFIXES: $p"
  grep -Eq "^\| \`$p/\` \|" <<<"$types" || bad "o prefixo '$p' não está na tabela de tipos do CLAUDE.md"
done
while read -r p; do
  [ -z "$p" ] && continue
  case " ${BRANCH_PREFIXES:-} " in *" $p "*) ;; *) bad "'$p/' está no CLAUDE.md, mas não em BRANCH_PREFIXES" ;; esac
done < <(sed -nE 's/^\| `([a-z0-9-]+)\/` \|.*/\1/p' <<<"$types")

# 4. Settings, agents and skills
if jq empty .claude/settings.json 2>/dev/null; then
  main="$(jq -r '.agent // ""' .claude/settings.json)"
  grep -rqx "name: $main" .claude/agents || bad "agente principal '$main' não existe"
else
  bad ".claude/settings.json não é JSON válido"
fi
while IFS= read -r f; do
  for k in name description; do
    [ "$(sed -n '1p' "$f")" = "---" ] && sed -n '2,/^---$/p' "$f" | grep -q "^$k: ." || bad "$f sem '$k' no frontmatter"
  done
  while read -r s; do
    [ -z "$s" ] || [ -f ".claude/skills/$s/SKILL.md" ] || bad "$f usa a skill '$s', que não existe"
  done < <(sed -n '2,/^---$/p' "$f" | sed -n '/^skills:/,/^[a-z-]*:.*[^:]$/p' | sed -nE 's/^ +- ([a-z0-9-]+)$/\1/p')
done < <(find .claude/agents .claude/skills -name '*.md' -not -path '*/templates/*')

# 5. Guard smoke test (nothing is executed)
guard() {
  jq -n --arg a "$1" --arg c "$2" '{agent_type:$a,tool_name:"Bash",tool_input:{command:$c}}' \
    | CLAUDE_PROJECT_DIR="$root" .claude/hooks/guard.sh >/dev/null 2>&1
  echo $?
}
branch="${PROTECTED_BRANCHES%%|*}"
[ "$(guard dev "git push origin $branch")" = 2 ] || bad "o guard não barrou push em $branch"
[ "$(guard dev "gh pr merge 1")" = 2 ] || bad "o guard não barrou merge pelo dev"
[ "$(guard dev "git status")" = 0 ] || bad "o guard barrou um comando inofensivo"

if [ "$fails" = 0 ]; then echo "✓ configuração completa"; else echo "$fails problema(s)"; exit 1; fi
