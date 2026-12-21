#!/usr/bin/env bash
# PreToolUse guard for every agent in this project (main session and subagents).
# Deny: exit 2 with the reason on stderr. Ask: JSON permissionDecision "ask". Allow: exit 0 silently.
set -uo pipefail

input="$(cat)"
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
root="$(realpath -m "$root")"

tool="$(jq -r '.tool_name // ""' <<<"$input")"
agent="$(jq -r '.agent_type // ""' <<<"$input")"
[ -z "$agent" ] && agent="lead"

# Defaults; .claude/project.conf overrides them.
PROTECTED_BRANCHES="main|master"; DENY_COMMANDS=""; ASK_COMMANDS=""; DEPLOY_COMMANDS=""; READONLY_CLOUD=""
APPROVAL_PR="ask"; APPROVAL_MERGE="ask"; APPROVAL_DEPLOY="ask"
TEST_PATHS='(\.test\.|\.spec\.|/tests?/)'
conf="$root/.claude/project.conf"
if [ -f "$conf" ]; then . "$conf"; fi

deny() { echo "Bloqueado pelo guard ($agent): $1" >&2; exit 2; }
ask() {
  jq -n --arg r "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:$r}}'
  exit 0
}

# Agents that must never write anything.
readonly_agent=false
case "$agent" in reviewer|investigator) readonly_agent=true ;; esac

# ---------------------------------------------------------------- file tools
case "$tool" in
  Edit|Write|MultiEdit|NotebookEdit)
    path="$(jq -r '.tool_input.file_path // .tool_input.notebook_path // ""' <<<"$input")"
    [ -z "$path" ] && exit 0
    case "$path" in /*) ;; *) path="$root/$path" ;; esac
    path="$(realpath -m "$path")"

    $readonly_agent && deny "este agente é somente leitura."
    case "$path" in "$root"/repos/*) deny "repos/ é somente leitura (clones base). Trabalhe em worktrees/." ;; esac

    case "$agent" in
      dev)
        case "$path" in "$root"/worktrees/*/*/*|/tmp/*) exit 0 ;; esac
        deny "o dev só escreve dentro de worktrees/<task>/<repo>/ (ou /tmp)."
        ;;
      tester)
        case "$path" in /tmp/*) exit 0 ;; esac
        case "$path" in "$root"/worktrees/*/*/*) ;; *) deny "o tester só escreve em worktrees/ (ou /tmp)." ;; esac
        grep -Eq "$TEST_PATHS" <<<"$path" && exit 0
        deny "o tester só escreve arquivos de teste. Código de produção é do dev."
        ;;
      lead)
        case "$path" in "$root"/worktrees/*) deny "o lead não edita código: delegue ao dev." ;; esac
        exit 0
        ;;
      *)
        case "$path" in "$root"/worktrees/*) deny "só dev e tester escrevem em worktrees/." ;; esac
        exit 0
        ;;
    esac
    ;;
esac

[ "$tool" = "Bash" ] || exit 0
cmd="$(jq -r '.tool_input.command // ""' <<<"$input")"
[ -z "$cmd" ] && exit 0
# Same command without quoted strings, for checks that would misfire on patterns like grep "=> {".
noq="$(sed -E "s/'[^']*'//g; s/\"[^\"]*\"//g" <<<"$cmd")"

# Does the command reference the base clones (relative or absolute)?
refs_repos=false
if grep -Eq "(^|[[:space:]\"'=:(])(\./)?repos/|${root//./\\.}/repos/" <<<"$cmd"; then refs_repos=true; fi
refs_worktrees=false
if grep -Eq "(^|[[:space:]\"'=:(])(\./)?worktrees/|${root//./\\.}/worktrees/" <<<"$cmd"; then refs_worktrees=true; fi

git_write='git([[:space:]]+-[cC][[:space:]]+[^[:space:]]+)*[[:space:]]+(commit|checkout|switch|merge|rebase|reset|stash|add|rm|mv|restore|clean|cherry-pick|revert|am|apply|tag|push|worktree[[:space:]]+(add|remove|move|prune|repair)|branch[[:space:]]+-[dDmMcC])\b'

# ---------------------------------------------------------- common rules
if grep -Eq 'git([[:space:]]+-[cC][[:space:]]+[^[:space:]]+)*[[:space:]]+worktree[[:space:]]+(add|remove|move|prune|repair)\b' <<<"$cmd"; then
  deny "worktrees só pela skill workspace (.claude/skills/workspace/scripts/workspace.sh)."
fi

if $refs_repos; then
  grep -Eq "$git_write" <<<"$cmd" && deny "em repos/ só git de leitura (fetch, pull --ff-only, show, log, diff, status)."
  grep -Eq '(^|[;&|[:space:]])(pnpm|npm|npx|yarn|bun|corepack|terraform|pip|poetry|uv|cargo|mvn|gradle|composer)[[:space:]]' <<<"$cmd" && deny "nada de install, build ou testes em repos/. Use uma worktree."
  grep -Eq '(^|[;&|[:space:]])(rm|mv|truncate|chmod|chown)[[:space:]]|sed[[:space:]]+-i|(^|[[:space:]])tee[[:space:]]' <<<"$cmd" && deny "repos/ é somente leitura."
  if grep -Eq "(>|>>)[[:space:]]*(\./)?(repos/|${root//./\\.}/repos/)" <<<"$cmd"; then deny "repos/ é somente leitura."; fi
fi

if grep -Eq 'git([[:space:]]+-[cC][[:space:]]+[^[:space:]]+)*[[:space:]]+push\b' <<<"$cmd"; then
  if grep -Eq 'push\b.*([[:space:]:]|HEAD:|refs/heads/)('"$PROTECTED_BRANCHES"')([[:space:]]|$)' <<<"$cmd"; then deny "push em branch protegida ($PROTECTED_BRANCHES) é proibido."; fi
  if grep -Eq 'push\b.*([[:space:]](-f|--force)([[:space:]]|$)|[[:space:]]\+[^[:space:]]+)' <<<"$cmd"; then deny "push --force é proibido (use --force-with-lease na própria branch)."; fi
fi

[ -n "$DENY_COMMANDS" ] && grep -Eq "$DENY_COMMANDS" <<<"$cmd" \
  && deny "escrita em produção só pelo CI (skill deploy; DENY_COMMANDS em .claude/project.conf)."

# Apply an APPROVAL_* value: auto continues, deny blocks, anything else asks.
gate() {
  case "$1" in
    auto) ;;
    deny) deny "$2: proibido aos agentes em .claude/project.conf." ;;
    *) ask "$2: confirme que o usuário deu ok agora." ;;
  esac
}

# --------------------------------------------------------- per-agent rules
if [ "$agent" != "lead" ] && grep -Eq 'workspace\.sh[[:space:]"]+(add|remove)\b' <<<"$cmd"; then
  deny "só o lead cria ou remove worktrees."
fi

cloud_cli='(^|[;&|(/[:space:]])(aws|gcloud|az|kubectl|helm|doctl|flyctl|fly|heroku|vercel|wrangler)[[:space:]]'
cloud_write='(^|[;&|(/[:space:]])(aws[[:space:]](.*[[:space:]])?(put-|create-|delete-|update-|invoke|start-|stop-|terminate-|deploy|s3[[:space:]]+(cp|mv|rm|sync))|(gcloud|az|doctl|flyctl|fly|heroku|vercel|wrangler)[[:space:]](.*[[:space:]])?(create|delete|update|deploy|set|start|stop|restart|destroy|scale|promote|rollback)\b|kubectl[[:space:]](.*[[:space:]])?(apply|create|delete|edit|patch|replace|scale|rollout|exec|set|drain|cordon)\b|helm[[:space:]](.*[[:space:]])?(install|upgrade|uninstall|rollback)\b)'
cloud_secret='get-secret-value|with-decryption|rds-data|kms[[:space:]]+decrypt|sts[[:space:]]+assume-role|secrets[[:space:]]+versions[[:space:]]+access|keyvault[[:space:]]+secret|kubectl[[:space:]].*secrets?\b'
gh_write='gh[[:space:]]+(pr[[:space:]]+(create|merge|close|reopen|edit|comment|review|ready)|workflow[[:space:]]+(run|enable|disable)|run[[:space:]]+(rerun|cancel)|release[[:space:]]+(create|edit|delete|upload)|issue[[:space:]]+(create|edit|close|comment)|repo[[:space:]]+(create|delete|edit)|secret|variable)\b'

case "$agent" in
  lead)
    if $refs_worktrees; then
      grep -Eq 'sed[[:space:]]+-i|(^|[[:space:]])tee[[:space:]]' <<<"$cmd" && deny "o lead não edita código: delegue ao dev."
      if grep -Eq "(>|>>)[[:space:]]*(\./)?(worktrees/|${root//./\\.}/worktrees/)" <<<"$cmd"; then deny "o lead não edita código: delegue ao dev."; fi
    fi
    # The strictest action decides, so check deploy and merge before PR.
    is_deploy=false
    grep -Eq 'gh[[:space:]]+workflow[[:space:]]+run\b' <<<"$cmd" && is_deploy=true
    [ -n "$DEPLOY_COMMANDS" ] && grep -Eq "$DEPLOY_COMMANDS" <<<"$cmd" && is_deploy=true
    is_merge=false; grep -Eq 'gh[[:space:]]+pr[[:space:]]+merge\b' <<<"$cmd" && is_merge=true
    is_pr=false; grep -Eq 'gh[[:space:]]+pr[[:space:]]+create\b' <<<"$cmd" && is_pr=true
    for level in deny ask; do
      $is_deploy && [ "$APPROVAL_DEPLOY" = "$level" ] && gate "$level" "Deploy"
      $is_merge && [ "$APPROVAL_MERGE" = "$level" ] && gate "$level" "Merge de PR"
      $is_pr && [ "$APPROVAL_PR" = "$level" ] && gate "$level" "Abrir PR"
    done
    $is_deploy && gate "$APPROVAL_DEPLOY" "Deploy"
    $is_merge && gate "$APPROVAL_MERGE" "Merge de PR"
    $is_pr && gate "$APPROVAL_PR" "Abrir PR"
    ;;
  dev|tester)
    grep -Eq "$gh_write" <<<"$cmd" && deny "PR, merge e workflows são do lead."
    grep -Eq "$cloud_write" <<<"$noq" && deny "escrita na nuvem não é permitida a este agente."
    ;;
  reviewer|investigator)
    grep -Eq "$git_write" <<<"$cmd" && deny "agente somente leitura: git de escrita bloqueado."
    # Cloud only through the read-only access in project.conf, and never secrets or the database.
    if grep -Eq "$cloud_cli" <<<"$noq"; then
      [ -n "$READONLY_CLOUD" ] || deny "sem acesso à nuvem: READONLY_CLOUD não está configurado em .claude/project.conf."
      grep -Eq "$READONLY_CLOUD" <<<"$cmd" || deny "use o acesso somente leitura definido em .claude/project.conf."
      grep -Eq "$cloud_secret" <<<"$cmd" && deny "segredos e banco estão fora do alcance deste agente."
      grep -Eq "$cloud_write" <<<"$noq" && deny "agente somente leitura: escrita na nuvem bloqueada."
    fi
    grep -Eq "$gh_write" <<<"$cmd" && deny "agente somente leitura: gh de escrita bloqueado."
    grep -Eq 'gh[[:space:]]+api\b.*(-X|--method)[[:space:]]*(POST|PUT|PATCH|DELETE)' <<<"$cmd" && deny "agente somente leitura."
    grep -Eq '(^|[;&|[:space:]])(rm|mv|cp|truncate|chmod|chown|ln)[[:space:]]|sed[[:space:]]+-i|(^|[[:space:]])tee[[:space:]]' <<<"$noq" && deny "agente somente leitura."
    # Output redirection only to /dev/* or /tmp.
    if grep -Eo '(^|[^0-9&<=])>{1,2}[[:space:]]*[^[:space:]&|;]+' <<<"$noq" | grep -Evq '>{1,2}[[:space:]]*(/dev/|/tmp/)'; then
      deny "agente somente leitura: redirecione saída só para /tmp ou /dev/null."
    fi
    ;;
  *)
    grep -Eq "$gh_write" <<<"$cmd" && deny "PR, merge e workflows são do lead."
    grep -Eq "$cloud_write" <<<"$noq" && deny "escrita na nuvem não é permitida a este agente."
    ;;
esac

if [ "$agent" != "lead" ] && [ -n "$DEPLOY_COMMANDS" ] && grep -Eq "$DEPLOY_COMMANDS" <<<"$cmd"; then
  deny "deploy é do lead."
fi
if [ -n "$ASK_COMMANDS" ] && grep -Eq "$ASK_COMMANDS" <<<"$cmd"; then
  ask "Este comando pede ok do usuário (ASK_COMMANDS em .claude/project.conf)."
fi

exit 0
