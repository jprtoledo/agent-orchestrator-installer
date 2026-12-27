#!/usr/bin/env bash
# PreToolUse guard for every agent of the company (main session, teammates and subagents).
# Who may do what comes from .claude/company.json; command rules come from .claude/project.conf.
# Deny: exit 2 with the reason on stderr. Ask: JSON permissionDecision "ask". Allow: exit 0 silently.
# Anything this script cannot identify or read is denied. It recognizes patterns; it is not a sandbox.
set -uo pipefail
set -f   # lists below are split on spaces and may hold a literal *

stop() { echo "Bloqueado pelo guard: $1" >&2; exit 2; }
for bin in jq realpath grep sed; do command -v "$bin" >/dev/null 2>&1 || stop "falta o programa '$bin' nesta máquina."; done

input="$(cat)"
root="$(realpath -m "${CLAUDE_PROJECT_DIR:-$(pwd)}")"
company="$root/.claude/company.json"

mapfile -t head < <(jq -r '(.tool_name // ""), (.agent_type // ""), (.agent_id // ""), (.cwd // "")' <<<"$input" 2>/dev/null)
[ "${#head[@]}" = 4 ] && [ -n "${head[0]}" ] || stop "não entendi a chamada recebida do Claude Code."
tool="${head[0]}"; agent="${head[1]}"; agent_id="${head[2]}"; cwd="${head[3]:-$root}"

# ---------------------------------------------------------------- identity
# A teammate reports the name it was given, not its role, so names are checked when it is spawned (Agent, below).
# A second copy of an agent is called <agent>--2.
me="$agent"
[[ "$agent" =~ ^(.+)--[0-9]+$ ]] && me="${BASH_REMATCH[1]}"
[ -n "$agent" ] || stop "sessão sem agente. Abra o claude nesta pasta com o agente padrão (ceo)."
[ -r "$company" ] || stop ".claude/company.json não existe: não sei o que cada agente pode fazer."

# Claude Code's own helpers that only read and search: web-fetch reads a page when the session has no WebFetch of its own.
# Any agent may call one; it gets these tools only and never sees a reserved area. general-purpose and the like stay out.
HELPERS="web-fetch claude-code-guide Explore Plan"
HELPER_TOOLS="Read Grep Glob WebFetch WebSearch ToolSearch"
is_helper() { case " $HELPERS " in *" $1 "*) return 0 ;; esac; return 1; }

if is_helper "$agent"; then
  [ -n "$agent_id" ] || stop "o ajudante '$agent' só roda convocado por um agente."
  case " $HELPER_TOOLS " in *" $tool "*) ;; *) stop "o ajudante '$agent' só lê e pesquisa ($HELPER_TOOLS)." ;; esac
  mapfile -t profile < <(printf '%s\n' helper "" "" "" "" "$(jq -r '(.private // []) | join(" ")' "$company" 2>/dev/null)" "")
else
mapfile -t profile < <(jq -r --arg a "$me" '
  . as $c
  | [.agents[] | select(.name == $a)]
  | if length != 1 then empty else .[0] end
  | . as $g
  | ([$c.products[]?.repos[]?]) as $all
  | (($g.repos // ["*"]) | if index("*") then (if $g.product then $c.products[$g.product].repos // [] else $all end) else . end) as $repos
  | ($g.areas // []) as $areas
  | $g.role,
    (($g.can // $c.roles[$g.role].can // []) | join(" ")),
    ($repos | join(" ")),
    ($areas | join(" ")),
    (($g.mcp // []) | join(" ")),
    ([$c.private[]? | . as $p | select($g.role != "ceo" and ((($areas + ($g.reads // [])) | index($p)) | not))] | join(" ")),
    ($g.product // "")
' "$company" 2>/dev/null)
fi
[ "${#profile[@]}" = 7 ] || stop "'$agent' não está cadastrado em .claude/company.json."
role="${profile[0]}"; caps="${profile[1]}"; repos="${profile[2]}"; areas="${profile[3]}"
mcp="${profile[4]}"; hidden="${profile[5]}"; product="${profile[6]}"
[ "$role" != ceo ] || [ -z "$agent_id" ] || stop "só a sessão principal pode ser o ceo."

# Defaults; .claude/project.conf overrides them.
PROTECTED_BRANCHES="main|master"; DENY_COMMANDS=""; ASK_COMMANDS=""; DEPLOY_COMMANDS=""; READONLY_CLOUD=""
MERGE_MODE="pr"; APPROVAL_PR="ask"; APPROVAL_MERGE="ask"; APPROVAL_DEPLOY="ask"
TEST_PATHS='(\.test\.|\.spec\.|/tests?/)'
conf="$root/.claude/project.conf"
[ -r "$conf" ] || stop ".claude/project.conf não existe."
# shellcheck disable=SC1090
. "$conf" || stop ".claude/project.conf tem erro."

# ----------------------------------------------------------------- helpers
asks=()
deny() { echo "Bloqueado pelo guard ($agent): $1" >&2; exit 2; }
ask() { asks+=("$1"); }   # reported only at the end, so that a later deny still wins
finish() {
  [ ${#asks[@]} -gt 0 ] || exit 0
  local reason; reason="$(printf '%s ' "${asks[@]}")"
  jq -n --arg r "$agent: $reason" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:$r}}' || exit 2
  exit 0
}
can() { case " $caps " in *" $1 "*) return 0 ;; esac; return 1; }
# under <path> <list>: the path is one of the listed folders or inside one.
under() { local p; for p in $2; do case "$1/" in "$p"/*) return 0 ;; esac; done; return 1; }
# holds <path> <list>: the path is a parent of a listed folder.
holds() { local p; for p in $2; do case "$p/" in "$1"/*) return 0 ;; esac; done; return 1; }
owner_of() { # owner_of repos|areas <path>
  jq -r --arg k "$1" --arg p "$2" '
    first(.agents[] | select(any(.[$k][]?; . as $e | ($p + "/") | startswith($e + "/"))) | .name) // ""' "$company" 2>/dev/null
}
hint() { local o; o="$(owner_of "$1" "$2")"; [ -z "$o" ] || [ "$o" = "$me" ] || echo " Fale com \`$o\`, que cuida disso."; }
absolute() { case "$1" in "~"|"~/"*) realpath -m "$HOME${1#"~"}" ;; /*) realpath -m "$1" ;; *) realpath -m "$cwd/$1" ;; esac; }

readonly_agent=false
[ -n "$caps$areas" ] || readonly_agent=true

# ------------------------------------------------------------ who joins in
case "$tool" in
  Agent|Task)
    mapfile -t spawn < <(jq -r '(.tool_input.subagent_type // ""), (.tool_input.name // ""), (.tool_input.isolation // "")' <<<"$input")
    type="${spawn[0]:-}"; name="${spawn[1]:-}"
    if is_helper "$type"; then
      [ -z "$name" ] || [ "$name" = "$type" ] || deny "o ajudante $type entra sem name (ou com name '$type')."
      [ -z "${spawn[2]:-}" ] || deny "worktrees só pela skill workspace, sem isolation."
      exit 0
    fi
    [ "$role" = ceo ] || deny "só o ceo convoca agentes. Peça a ele, ou fale com um colega pelo SendMessage."
    known="$(jq -r --arg a "$type" '[.agents[] | select(.name == $a and .role != "ceo")] | length' "$company" 2>/dev/null)"
    [ "$known" = 1 ] || deny "subagent_type '${type:-vazio}' não é um agente da empresa (.claude/company.json)."
    [ -z "$name" ] || [ "$name" = "$type" ] || [[ "$name" =~ ^"$type"--[0-9]+$ ]] \
      || deny "o name deve ser '$type' (ou '$type--2' para uma segunda cópia): é por ele que as permissões são aplicadas."
    [ -z "${spawn[2]:-}" ] || deny "worktrees só pela skill workspace, sem isolation."
    exit 0
    ;;
  EnterWorktree) deny "worktrees só pela skill workspace." ;;
  Workflow) deny "agentes só entram pela convocação do ceo." ;;
  mcp__*)
    for m in $mcp; do
      [ "$m" != "*" ] || exit 0
      case "$tool" in "mcp__$m"|"mcp__${m}__"*) exit 0 ;; esac
    done
    deny "a ferramenta $tool não está liberada para este agente (campo mcp em .claude/company.json)."
    ;;
esac

# ------------------------------------------------------------------- read
case "$tool" in
  Read|Grep|Glob)
    [ -n "$hidden" ] || exit 0
    path="$(jq -r '.tool_input.file_path // .tool_input.path // ""' <<<"$input")"
    pattern=""; [ "$tool" = Glob ] && pattern="$(jq -r '.tool_input.pattern // ""' <<<"$input")"
    path="$(absolute "${path:-.}")"
    case "$pattern" in /*) path="$(realpath -m "${pattern%%[*?[\{]*}")" ;; ?*) path="$(realpath -m "$path/${pattern%%[*?[\{]*}")" ;; esac
    if [ "$path" = "$root" ]; then rel=""; else rel="${path#"$root"/}"; fi
    case "$path" in "$root"|"$root"/*) ;; *)
      case "$root/" in "$path"/*|/) [ "$tool" = Read ] || deny "restrinja a busca a uma pasta do seu trabalho." ;; esac
      exit 0 ;;
    esac
    under "$rel" "$hidden" && deny "$rel é uma área reservada.$(hint areas "$rel")"
    if [ "$tool" != Read ]; then
      { [ -z "$rel" ] || holds "$rel" "$hidden"; } && deny "essa busca passaria por uma área reservada: restrinja a uma pasta do seu trabalho."
    fi
    exit 0
    ;;
esac

# ------------------------------------------------------------------ write
case "$tool" in
  Edit|Write|MultiEdit|NotebookEdit)
    path="$(jq -r '.tool_input.file_path // .tool_input.notebook_path // ""' <<<"$input")"
    [ -n "$path" ] || deny "escrita sem caminho."
    path="$(absolute "$path")"

    case "$path" in
      "$root"/*) rel="${path#"$root"/}" ;;
      *)
        $readonly_agent && deny "este agente é somente leitura."
        case "$path" in /tmp/*) exit 0 ;; esac
        [ "$role" = ceo ] || deny "este agente só escreve dentro da pasta da empresa (ou em /tmp)."
        exit 0
        ;;
    esac

    case "$rel" in ".claude/agent-memory/$me/"*) exit 0 ;; esac
    $readonly_agent && deny "este agente é somente leitura."

    case "$rel" in
      .claude/*|.git/*|ops/*|setup/*|CLAUDE.md|.gitignore|.mcp.json)
        [ "$role" = ceo ] || deny "a configuração da empresa só muda com o usuário."
        ask "Alterar a configuração da empresa ($rel): confirme que o usuário pediu."
        finish
        ;;
      repos/*) deny "repos/ é somente leitura (clones base). Trabalhe em worktrees/." ;;
      worktrees/*/*/*)
        inner="${rel#worktrees/*/}"
        can write-code || can write-tests || deny "este agente não edita código.$(hint repos "$inner")"
        under "$inner" "$repos" || deny "$inner não é da sua área.$(hint repos "$inner")"
        can write-code && exit 0
        grep -Eq "$TEST_PATHS" <<<"$path" && exit 0
        deny "este agente só escreve arquivos de teste.$(hint repos "$inner")"
        ;;
      worktrees/*) deny "worktrees só pela skill workspace." ;;
    esac
    under "$rel" "$areas" && exit 0
    under "$rel" "reports/$me" && exit 0
    [ "$role" = ceo ] && exit 0
    if can plan; then
      case "$rel" in tasks/*) exit 0 ;; esac
      under "$rel" "products${product:+/$product}" && exit 0
    fi
    deny "$rel não é da sua área.$(hint areas "$rel")"
    ;;
esac

# --------------------------------------------------------------- commands
case "$tool" in Bash|Monitor) ;; *) exit 0 ;; esac
cmd="$(jq -r '.tool_input.command // ""' <<<"$input")"
[ -n "$cmd" ] || exit 0
# Same command without quoted strings, for checks that would misfire on patterns like grep "=> {".
noq="$(sed -E "s/'[^']*'//g; s/\"[^\"]*\"//g" <<<"$cmd")"
# Same command without harmless redirections and without this agent's own memory, for the write checks.
plain="$(sed -E "s#[0-9&]?>{1,2}[[:space:]]*(/dev/[a-z]+|&[0-9])##g; s#\.claude/agent-memory/$me/##g" <<<"$cmd")"

rootre="$(sed 's/[][\\.^$*+?(){}|/]/\\&/g' <<<"$root")"
start="(^|[[:space:]\"'=:(>;&|])((\./)?|$rootre/)"
mentions() { grep -Eq "${start}($1)([/[:space:]\"';&|)*]|\$)" <<<"${2:-$cmd}"; }
refs_repos=false; mentions 'repos' && refs_repos=true

git_cmd='git([[:space:]]+(-[cC][[:space:]]+[^[:space:]]+|--[a-z-]+=[^[:space:]]+))*[[:space:]]+'
git_write="$git_cmd"'(commit|checkout|switch|merge|rebase|reset|stash|add|rm|mv|restore|clean|cherry-pick|revert|am|apply|tag|push|worktree[[:space:]]+(add|remove|move|prune|repair)|branch[[:space:]]+-[dDmMcC])\b'
file_verb='(^|[;&|([:space:]])(rm|mv|cp|truncate|chmod|chown|ln|tee|dd|rsync|patch|install)[[:space:]]|sed[[:space:]]+(-[a-zA-Z]*i|--in-place)|perl[[:space:]]+-[a-zA-Z]*i|(^|[;&|([:space:]])(python3?|node|perl|ruby)[[:space:]]+-[ce]'
is_git_write=false; grep -Eq "$git_write" <<<"$cmd" && is_git_write=true
is_file_verb=false; grep -Eq "$file_verb" <<<"$plain" && is_file_verb=true
# Redirection into a path: writes_into <regex of the path>
writes_into() { grep -Eq ">[|]?[[:space:]]*[\"']?((\./)?|$rootre/)($1)" <<<"$plain"; }

# Repositories touched by the command, from worktrees/<task>/<repo>/... and from the current folder.
trees="$(grep -oE "worktrees/[^/[:space:]\"';&|]+/[^[:space:]\"';&|)]+" <<<"$cmd" | sed -E 's#^worktrees/[^/]+/##; s#/+$##' | sort -u)"
# The folder only counts when the command names no worktree: agents leave the terminal in a repository they were reading.
here=""
[ -n "$trees" ] || case "$cwd/" in "$root"/worktrees/*/*/*) here="${cwd#"$root"/worktrees/*/}" ;; esac

# Reserved areas: the folder itself, or a parent of it given as a whole.
for p in $hidden; do
  if grep -Fq -- "$p" <<<"$cmd"; then deny "$p é uma área reservada.$(hint areas "$p")"; fi
  parent="${p%/*}"
  if [ "$parent" != "$p" ] && grep -Eq "${start}${parent//./\\.}/?([[:space:]\"';&|)*]|\$)" <<<"$cmd"; then
    deny "esse comando passaria por uma área reservada ($p)."
  fi
done

# Company configuration.
config='\.claude|ops|setup|CLAUDE\.md|\.gitignore|\.mcp\.json|\.git'
touches_config=false
$is_file_verb && mentions "$config" "$plain" && touches_config=true
writes_into "(\.claude|ops|setup|\.git)/|CLAUDE\.md|\.gitignore|\.mcp\.json" && touches_config=true
grep -Eq "cd[[:space:]]+[\"']?((\./)?|$rootre/)(\.claude|ops|setup|\.git)([/[:space:]\"';&|]|\$)" <<<"$plain" && grep -q '>' <<<"$plain" && touches_config=true
$is_git_write && [ -z "$trees$here" ] && mentions '\.claude|ops/|setup/|CLAUDE\.md|\.gitignore|\.mcp\.json' "$noq" && touches_config=true
if $touches_config; then
  [ "$role" = ceo ] || deny "a configuração da empresa só muda com o usuário. Num repositório, use o caminho completo da worktree."
  ask "Este comando pode alterar a configuração da empresa: confirme que o usuário pediu."
fi

# Worktrees and base clones.
if grep -Eq "$git_cmd"'worktree[[:space:]]+(add|remove|move|prune|repair)\b' <<<"$cmd"; then
  deny "worktrees só pela skill workspace (.claude/skills/workspace/scripts/workspace.sh)."
fi
if grep -Eq 'workspace\.sh[[:space:]"'"'"']+(add|remove)\b' <<<"$cmd"; then
  can workspace || deny "este agente não cria nem remove worktrees."
fi
if $refs_repos; then
  $is_git_write && deny "em repos/ só git de leitura (fetch, pull --ff-only, show, log, diff, status)."
  grep -Eq '(^|[;&|[:space:]])(pnpm|npm|npx|yarn|bun|corepack|terraform|pip|poetry|uv|cargo|mvn|gradle|composer)[[:space:]]' <<<"$cmd" && deny "nada de install, build ou testes em repos/. Use uma worktree."
  grep -Eq '(^|[;&|[:space:]])(rm|mv|truncate|chmod|chown)[[:space:]]|sed[[:space:]]+-i|(^|[[:space:]])tee[[:space:]]' <<<"$cmd" && deny "repos/ é somente leitura."
  grep -Eq ">[[:space:]]*[\"']?((\./)?|$rootre/)repos/" <<<"$cmd" && deny "repos/ é somente leitura."
fi

# Without pull requests, the delivery is this exact command, and it follows the merge approval.
delivery=false
if [ "$MERGE_MODE" = push ] && [[ "$cmd" != *$'\n'* ]] &&
  grep -Eq "^git -C ((\./)?|$rootre/)worktrees/[^/[:space:]]+/[^[:space:];&|<>\$\`()]+ push origin HEAD:($PROTECTED_BRANCHES)\$" <<<"$cmd"; then
  delivery=true
fi

# Writing in a worktree: only in the repositories of this agent.
if $delivery; then :; elif $is_git_write || $is_file_verb || writes_into 'worktrees/' || { [ -n "$here" ] && grep -q '>' <<<"$plain"; }; then
  for t in $trees ${here:+"$here"}; do
    can write-code || can write-tests || deny "este agente não edita código.$(hint repos "$t")"
    under "$t" "$repos" || holds "$t" "$repos" || deny "$t não é da sua área.$(hint repos "$t")"
  done
fi
if $is_git_write && [ "$role" != ceo ] && [ -z "$trees$here" ]; then
  deny "use git -C <caminho da worktree>: fora dela, este agente não altera o Git."
fi

if ! $delivery && grep -Eq "$git_cmd"'push\b' <<<"$cmd"; then
  if grep -Eq 'push\b.*([[:space:]:]|HEAD:|refs/heads/)('"$PROTECTED_BRANCHES"')([[:space:]]|$)' <<<"$cmd"; then deny "push em branch protegida ($PROTECTED_BRANCHES) é proibido."; fi
  if grep -Eq 'push\b.*([[:space:]](-f|--force)([[:space:]]|$)|[[:space:]]\+[^[:space:]]+)' <<<"$cmd"; then deny "push --force é proibido (use --force-with-lease na própria branch)."; fi
fi

# Git options that run other programs or write anywhere: common git commands are pre-approved in settings.json.
if grep -Eq 'git([[:space:]]+-C[[:space:]]+[^[:space:]]+)*[[:space:]]+(-c|--config-env|--exec-path)|git[[:space:]].*[[:space:]]--(output|upload-p|receive-p|exec|ext-diff)' <<<"$noq"; then
  ask "Opção do git que pode executar outro programa ou gravar fora da worktree."
fi

[ -n "$DENY_COMMANDS" ] && grep -Eq "$DENY_COMMANDS" <<<"$cmd" \
  && deny "comando proibido aos agentes (DENY_COMMANDS em .claude/project.conf)."

# ----------------------------------------------------- PR, merge, deploy
cloud_cli='(^|[;&|(/[:space:]])(aws|gcloud|az|kubectl|helm|doctl|flyctl|fly|heroku|vercel|wrangler)[[:space:]]'
cloud_write='(^|[;&|(/[:space:]])(aws[[:space:]](.*[[:space:]])?(put-|create-|delete-|update-|invoke|start-|stop-|terminate-|deploy|s3[[:space:]]+(cp|mv|rm|sync))|(gcloud|az|doctl|flyctl|fly|heroku|vercel|wrangler)[[:space:]](.*[[:space:]])?(create|delete|update|deploy|set|start|stop|restart|destroy|scale|promote|rollback)\b|kubectl[[:space:]](.*[[:space:]])?(apply|create|delete|edit|patch|replace|scale|rollout|exec|set|drain|cordon)\b|helm[[:space:]](.*[[:space:]])?(install|upgrade|uninstall|rollback)\b)'
cloud_secret='get-secret-value|with-decryption|rds-data|kms[[:space:]]+decrypt|sts[[:space:]]+assume-role|secrets[[:space:]]+versions[[:space:]]+access|keyvault[[:space:]]+secret|kubectl[[:space:]].*secrets?\b'
gh_other='gh[[:space:]]+(pr[[:space:]]+(close|reopen|edit|comment|review|ready)|workflow[[:space:]]+(enable|disable)|run[[:space:]]+(rerun|cancel)|release[[:space:]]+(create|edit|delete|upload)|issue[[:space:]]+(create|edit|close|comment)|repo[[:space:]]+(create|delete|edit)|secret|variable)\b'

# gate <capability> <approval> <label>: who has the capability, then what the user decided.
gate() {
  can "$1" || deny "$3 não cabe a este agente."
  case "$2" in
    auto) ;;
    deny) deny "$3: proibido aos agentes em .claude/project.conf." ;;
    *) ask "$3: confirme que o usuário deu ok agora." ;;
  esac
}
grep -Eq 'gh[[:space:]]+pr[[:space:]]+create\b' <<<"$cmd" && gate pr "$APPROVAL_PR" "Abrir PR"
grep -Eq 'gh[[:space:]]+pr[[:space:]]+merge\b' <<<"$cmd" && gate merge "$APPROVAL_MERGE" "Merge de PR"
$delivery && gate merge "$APPROVAL_MERGE" "Entrega na branch principal"
if grep -Eq 'gh[[:space:]]+workflow[[:space:]]+run\b' <<<"$cmd" || { [ -n "$DEPLOY_COMMANDS" ] && grep -Eq "$DEPLOY_COMMANDS" <<<"$cmd"; }; then
  gate deploy "$APPROVAL_DEPLOY" "Deploy"
fi
if ! can pr; then
  grep -Eq "$gh_other" <<<"$cmd" && deny "alterações no GitHub não cabem a este agente."
  grep -Eq 'gh[[:space:]]+api\b.*(-X|--method)[[:space:]=]*(POST|PUT|PATCH|DELETE)' <<<"$cmd" && deny "alterações no GitHub não cabem a este agente."
fi
if ! can deploy; then
  grep -Eq "$cloud_write" <<<"$noq" && deny "escrita na nuvem não é permitida a este agente."
fi

# ------------------------------------------------------- read-only agents
if $readonly_agent; then
  $is_git_write && deny "agente somente leitura: git de escrita bloqueado."
  # Cloud only through the read-only access in project.conf, and never secrets or the database.
  if grep -Eq "$cloud_cli" <<<"$noq"; then
    [ -n "$READONLY_CLOUD" ] || deny "sem acesso à nuvem: READONLY_CLOUD não está configurado em .claude/project.conf."
    grep -Eq "$READONLY_CLOUD" <<<"$cmd" || deny "use o acesso somente leitura definido em .claude/project.conf."
    grep -Eq "$cloud_secret" <<<"$cmd" && deny "segredos e banco estão fora do alcance deste agente."
  fi
  grep -Eq '(^|[;&|[:space:]])(rm|mv|cp|truncate|chmod|chown|ln)[[:space:]]|sed[[:space:]]+-i|(^|[[:space:]])tee[[:space:]]' <<<"$noq" && deny "agente somente leitura."
  # Output redirection only to /dev/* or /tmp.
  if grep -Eo '(^|[^0-9&<=])>{1,2}[[:space:]]*[^[:space:]&|;]+' <<<"$noq" | grep -Evq '>{1,2}[[:space:]]*(/dev/|/tmp/)'; then
    deny "agente somente leitura: redirecione saída só para /tmp ou /dev/null."
  fi
fi

if [ -n "$ASK_COMMANDS" ] && grep -Eq "$ASK_COMMANDS" <<<"$cmd"; then
  ask "Este comando pede ok do usuário (ASK_COMMANDS em .claude/project.conf)."
fi
finish
