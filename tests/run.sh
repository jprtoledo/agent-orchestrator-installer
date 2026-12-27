#!/usr/bin/env bash
# Tests for the generator, the guard and the install flow. Uses a copy of the project in a temporary folder.
# No tested command is executed: the guard only reads it.
set -uo pipefail
src="$(cd "$(dirname "$0")/.." && pwd -P)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
home="$work/installer"; mkdir -p "$home/drafts"
cp -r "$src/bin" "$src/template" "$src/setup" "$home/"
pass=0; fails=0
ok() { pass=$((pass + 1)); }
no() { fails=$((fails + 1)); echo "✗ $*"; }

# ------------------------------------------------------------ install flow
orch="$home/bin/orchestrator.sh"
"$orch" new acme >/dev/null || no "new"
draft="$home/drafts/acme"
cp "$src/tests/fixtures/company.json" "$draft/claude/company.json"
"$orch" check acme >/dev/null 2>&1 && no "check aceitou lacunas" || ok
for p in loja app; do [ -f "$draft/products/$p/PRODUCT.md" ] && ok || no "PRODUCT.md de $p não foi criado"; done
# Fill the interview placeholders, but not the ones that belong to the generator.
fill() {
  grep -rlE '\{\{' "$1" --include='*.md' | xargs sed -i -E \
    '/\{\{(> [a-z-]+|NAME|PRODUCT|REPORTS_TO|REPOS|AREAS|NOTES)\}\}/!s/\{\{[A-Z0-9_]+\}\}/x/g'
}
fill "$draft"
if out="$("$orch" check acme 2>&1)"; then ok; else no "check: $out"; fi
root="$work/acme"
if out="$("$orch" install acme "$root" --git 2>&1)"; then ok; else no "install: $out"; exit 1; fi

# ----------------------------------------------------------- generated agents
has() { if grep -Fq -- "$2" "$root/.claude/agents/$1"; then ok; else no "$1 sem: $2"; fi; }
hasnt() { if grep -Fq -- "$2" "$root/.claude/agents/$1"; then no "$1 não devia ter: $2"; else ok; fi; }
has loja/front-loja.md "name: front-loja"
has loja/front-loja.md "- React & TypeScript"
has loja/front-loja.md "disallowedTools: Agent"
has loja/front-loja.md "## Limites"
has app/front-app.md "Flutter"
hasnt app/front-app.md "React"
hasnt loja/front-loja.md "can: ["
hasnt loja/front-loja.md "{{"
has company/ceo.md '| `back-app` | backend | app |'
hasnt company/ceo.md "disallowedTools"
has loja/pm-loja.md "PM** do produto \`loja\`"
has loja/pm-loja.md "disallowedTools: Agent, Bash"
has loja/front-loja.md "products/loja/PRODUCT.md"
has company/contador.md '`company/finance`'
[ "$(find "$root/.claude/agents" -name '*.md' | wc -l)" = 11 ] && ok || no "número de agentes gerados"

# Loading an installation and installing it again changes nothing.
"$orch" load copia "$root" >/dev/null 2>&1 && ok || no "load"
if out="$("$orch" install copia "$root" 2>&1)"; then ok; else no "reinstalar sem mudança: $out"; fi

# Hire and dismiss: the new agent appears, the old one goes to the backup, and edited product documents survive.
echo "regra nova" >>"$root/products/loja/PRODUCT.md"
"$orch" load mudanca "$root" >/dev/null 2>&1 && ok || no "load para contratar"
c="$home/drafts/mudanca/claude/company.json"
jq '.agents |= map(select(.name != "tester")) | .agents += [{name:"designer",role:"designer",areas:["company/design"]}]' "$c" >"$work/c.json" && cp "$work/c.json" "$c"
"$orch" install mudanca "$root" >/dev/null 2>&1 && no "instalou por cima sem --overwrite" || ok
"$orch" install mudanca "$root" --overwrite >/dev/null 2>&1 && ok || no "contratar e demitir"
[ -f "$root/.claude/agents/company/designer.md" ] && ok || no "designer não foi criado"
[ ! -e "$root/.claude/agents/company/tester.md" ] && ls "$root"/.orchestrator-backup/*/.claude/agents/company/tester.md >/dev/null 2>&1 && ok || no "tester não foi para o backup"
grep -q "regra nova" "$root/products/loja/PRODUCT.md" && ok || no "PRODUCT.md editado foi perdido"
"$orch" install copia "$root" --overwrite >/dev/null 2>&1 && ok || no "voltar ao quadro anterior"

# Migration: an installation with the previous team
old="$work/antiga"; mkdir -p "$old"/{setup,ops/jobs,tasks/fix-a} "$old/.claude"/{agents/core,skills/boletim,skills/pr,hooks}
for f in lead dev; do printf -- '---\nname: %s\ndescription: x\n---\ntexto antigo\n' $f >"$old/.claude/agents/core/$f.md"; done
echo '{"agent":"lead"}' >"$old/.claude/settings.json"; echo "regras antigas" >"$old/CLAUDE.md"; echo "antiga" >"$old/.claude/skills/pr/SKILL.md"
printf -- '---\nname: boletim\ndescription: x\n---\n' >"$old/.claude/skills/boletim/SKILL.md"
sed 's/^PROJECT_SLUG=.*/PROJECT_SLUG="antiga"/; s/^APPROVAL_PR=.*/APPROVAL_PR="deny"/' "$src/template/claude/project.conf" >"$old/.claude/project.conf"
echo "respostas" >"$old/setup/answers.md"; echo "andamento" >"$old/tasks/fix-a/task.md"
(cd "$old" && find . -type f -not -path './tasks/*' | sed 's|^\./||' | sort >"$work/m" && mv "$work/m" setup/manifest.txt)
"$orch" load antiga "$old" >/dev/null 2>&1 && ok || no "load de instalação antiga"
m="$home/drafts/antiga"
[ -f "$m/previous/.claude/agents/core/lead.md" ] && [ -f "$m/previous/CLAUDE.md" ] && [ -f "$m/previous/.claude/skills/pr/SKILL.md" ] && ok || no "previous incompleto"
grep -q 'APPROVAL_PR="deny"' "$m/claude/project.conf" && [ -f "$m/claude/skills/boletim/SKILL.md" ] && grep -qx respostas "$m/setup/answers.md" && ok || no "personalização não veio"
grep -q '"agent": "ceo"' "$m/claude/settings.json" && ok || no "settings antigo ficou no rascunho"
fill "$m"
if out="$("$orch" install antiga "$old" --overwrite 2>&1)"; then ok; else no "instalar migração: $out"; fi
[ ! -e "$old/.claude/agents/core/lead.md" ] && [ ! -e "$old/previous" ] && [ -f "$old/.claude/agents/company/ceo.md" ] && grep -qx andamento "$old/tasks/fix-a/task.md" && ok || no "resultado da migração"
ls "$old"/.orchestrator-backup/*/.claude/agents/core/lead.md >/dev/null 2>&1 && ok || no "backup da migração"

# A company without code: no products, no engineering.
d="$work/semcodigo"; mkdir -p "$d/.claude" "$d/setup"; cp -r "$draft/setup/roles" "$d/setup/"
echo '{"agents":[{"name":"ceo","role":"ceo"},{"name":"contador","role":"contador","areas":["company/finance"]}]}' >"$d/.claude/company.json"
if out="$("$home/bin/generate.sh" "$d" 2>&1)"; then ok; else no "sem código: $out"; fi

# The example shown to the interviewer is valid and uses every role of the catalog.
d="$work/example"; mkdir -p "$d/.claude" "$d/setup"; cp -r "$src/template/setup/roles" "$d/setup/"
cp "$src/setup/company.example.json" "$d/.claude/company.json"
if out="$("$home/bin/generate.sh" "$d" 2>&1)"; then ok; else no "exemplo: $out"; fi
for r in "$src"/template/setup/roles/*.md; do
  r="$(basename "$r" .md)"
  jq -e --arg r "$r" 'any(.agents[]; .role == $r)' "$d/.claude/company.json" >/dev/null && ok || no "o exemplo não usa o papel $r"
done
grep -rq '{{\(NAME\|PRODUCT\|REPORTS_TO\|REPOS\|AREAS\|NOTES\|>\)' "$d/.claude/agents" && no "lacuna do gerador sobrou" || ok

# ------------------------------------------------------- invalid companies
invalid() { # invalid <expected message> <jq filter>
  local d="$work/bad"; rm -rf "$d"; mkdir -p "$d/.claude" "$d/setup"
  cp -r "$draft/setup/roles" "$d/setup/"
  jq "$2" "$src/tests/fixtures/company.json" >"$d/.claude/company.json"
  if out="$("$home/bin/generate.sh" "$d" 2>&1)"; then no "aceitou: $1"
  elif grep -Fq -- "$1" <<<"$out"; then ok; else no "esperava '$1', veio: $out"; fi
}
invalid "nome repetido: contador" '.agents += [.agents[1]]'
invalid "exatamente um agente" '.agents |= map(select(.role != "ceo"))'
invalid "nome de agente inválido" '.agents[5].name = "front--2"'
invalid "nome reservado a um ajudante" '.agents[5].name = "web-fetch"'
invalid "não existe em setup/roles" '.agents[5].role = "mago"'
invalid "responde a ninguem" '.agents[5].reportsTo = "ninguem"'
invalid "dá voltas" '.agents[4].reportsTo = "front-loja"'
invalid "não é do produto loja" '.agents[5].repos = ["app-mono"]'
invalid "não está em nenhum produto" '.agents[5].repos = ["outro"]'
invalid "escrevem no mesmo lugar" '.agents[6].repos = ["loja-web"]'
invalid "escrevem no mesmo lugar" '.agents[8].repos = ["app-mono"]'
invalid "precisa da lista repos" 'del(.agents[5].repos)'
invalid "têm a mesma área" '.agents[2].areas = ["company/finance/notas"]'
invalid "área inválida" '.agents[2].areas = ["../fora"]'
invalid "área inválida" '.agents[2].areas = [".claude"]'
invalid "área reservada sem dono" '.private += ["company/rh"]'
invalid "capacidade desconhecida" '.agents[5].can = ["tudo"]'
invalid "precisa de areas" 'del(.agents[1].areas) | .private = ["company/legal"] | del(.agents[2].reads)'
invalid "precisa de product" 'del(.agents[4].product)'
invalid "produto x não existe" '.agents[5].product = "x"'

# ------------------------------------------------------------------ guard
guard="$root/.claude/hooks/guard.sh"
# try <allow|deny|ask> <agent> <tool> <tool_input json> [agent_id] [cwd]
try() {
  local out code got
  out="$(jq -n --arg a "$2" --arg t "$3" --argjson i "$4" --arg id "${5-}" --arg d "${6:-$root}" \
    '{tool_name:$t,tool_input:$i,cwd:$d} + (if $a == "" then {} else {agent_type:$a} end) + (if $id == "" then {} else {agent_id:$id} end)' \
    | CLAUDE_PROJECT_DIR="$root" "$guard" 2>"$work/err")"; code=$?
  case "$code" in
    0) got=allow; [ "$(jq -r '.hookSpecificOutput.permissionDecision // ""' <<<"${out:-null}")" = ask ] && got=ask ;;
    2) got=deny ;;
    *) got="erro $code" ;;
  esac
  if [ "$got" = "$1" ]; then ok; else no "guard: esperava $1, deu $got: $2 $3 $4 $(cat "$work/err")"; fi
}
sh() { try "$1" "$2" Bash "$(jq -n --arg c "$3" '{command:$c}')" "${4-id}" "${5-}"; }
wr() { try "$1" "$2" Write "$(jq -n --arg p "$3" '{file_path:$p}')" "${4-id}"; }
rd() { try "$1" "$2" Read "$(jq -n --arg p "$3" '{file_path:$p}')" id; }
wt="$root/worktrees/fix-a"

# Identity
sh deny "" "git status" ""
sh deny visitante "git status"
sh deny ceo "git status" id            # a teammate named ceo
sh allow ceo "git status" ""
sh allow front-loja "git status" ""    # scheduled job: --agent, without agent_id
sh allow front-loja--2 "git status"
sh deny front-loja--x "git status"
try deny visitante TodoWrite '{}' id

# Spawning
sp() { try "$1" "$2" Agent "$3" "${4-}"; }
sp allow ceo '{"subagent_type":"front-loja","name":"front-loja"}'
sp allow ceo '{"subagent_type":"front-loja","name":"front-loja--2"}'
sp allow ceo '{"subagent_type":"front-loja"}'
sp deny ceo '{"subagent_type":"back-loja","name":"contador"}'
sp deny ceo '{"name":"visitante"}'
sp deny ceo '{"subagent_type":"general-purpose"}'
sp deny ceo '{"subagent_type":"ceo","name":"ceo"}'
sp deny ceo '{"subagent_type":"front-loja","isolation":"worktree"}'
sp deny front-loja '{"subagent_type":"back-loja"}' id

# Claude Code's read-only helpers
sp allow ceo '{"subagent_type":"web-fetch"}'
sp allow ceo '{"subagent_type":"Explore","name":"Explore"}'
sp allow front-loja '{"subagent_type":"web-fetch"}' id
sp allow contador '{"subagent_type":"claude-code-guide"}' id
sp deny ceo '{"subagent_type":"web-fetch","name":"front-loja"}'
sp deny ceo '{"subagent_type":"Plan","isolation":"worktree"}'
sp deny ceo '{"subagent_type":"statusline-setup"}'
try allow web-fetch WebFetch '{"url":"https://example.com"}' id
try allow Explore Grep '{"pattern":"x","path":"repos"}' id
try allow Plan Read "$(jq -n --arg p "$root/tasks/fix-a/task.md" '{file_path:$p}')" id
try deny Explore Read "$(jq -n --arg p "$root/company/legal/contrato.md" '{file_path:$p}')" id
try deny Explore Bash '{"command":"git status"}' id
try deny web-fetch Write "$(jq -n --arg p "$root/tasks/x.md" '{file_path:$p}')" id
try deny claude-code-guide Agent '{"subagent_type":"web-fetch"}' id
try deny web-fetch mcp__linear__create_issue '{}' id
try deny web-fetch WebFetch '{"url":"https://example.com"}' ""

# MCP
try allow ceo mcp__linear__create_issue '{}'
try deny ceo mcp__banco__get_balance '{}'
try allow contador mcp__banco__get_balance '{}' id
try deny contador mcp__banco__transfer '{}' id
try deny front-loja mcp__linear__create_issue '{}' id

# Writing files
wr allow front-loja "$wt/loja-web/src/a.ts"
wr allow front-loja--2 "$wt/loja-web/src/a.ts"
wr deny front-loja "$wt/loja-api/a.go"
wr deny front-loja "$wt/loja-web/../loja-api/a.go"
wr deny front-loja "$wt/loja-web-outro/a.ts"
wr allow front-app "$wt/app-mono/web/a.dart"
wr deny front-app "$wt/app-mono/api/a.go"
wr deny contador "$wt/loja-web/src/a.ts"
wr deny ceo "$wt/loja-web/src/a.ts" ""
wr allow tester "$wt/loja-web/src/a.test.ts"
wr deny tester "$wt/loja-web/src/a.ts"
wr deny reviewer "$root/tasks/fix-a/review.md"
wr deny reviewer /tmp/x
wr allow contador "$root/company/finance/2026.md"
wr deny contador "$root/company/legal/contrato.md"
wr allow advogado "$root/company/legal/contrato.md"
wr deny advogado "$root/company/finance/2026.md"
wr deny front-loja "$root/company/finance/2026.md"
wr allow pm-loja "$root/tasks/fix-a/dossie-loja-web.md"
wr allow pm-loja "$root/products/loja/PRODUCT.md"
wr deny pm-loja "$root/products/app/PRODUCT.md"
wr allow po "$root/products/app/PRODUCT.md"
wr allow po "$root/tasks/fix-a/task.md"
wr deny po "$wt/loja-web/src/a.ts"
wr deny po "$root/company/finance/2026.md"
wr deny pm-loja "$root/meetings/cupom.md"
wr allow ceo "$root/meetings/cupom.md" ""
wr deny ceo "$root/repos/loja-web/a.ts" ""
wr allow front-loja "$root/reports/front-loja/x.md"
wr deny front-loja "$root/reports/contador/x.md"
for f in .claude/hooks/guard.sh .claude/company.json .claude/project.conf CLAUDE.md ops/check.sh setup/answers.md; do
  wr deny contador "$root/$f"; wr deny front-loja "$root/$f"; wr ask ceo "$root/$f" ""
done
wr allow ceo "$root/.claude/agent-memory/ceo/MEMORY.md" ""

# Reserved areas
rd deny front-loja "$root/company/finance/saldo.md"
rd deny front-loja company/finance/saldo.md
rd allow contador "$root/company/finance/saldo.md"
rd deny contador "$root/company/legal/contrato.md"
rd allow advogado "$root/company/finance/saldo.md"
try allow ceo Read "{\"file_path\":\"$root/company/finance/saldo.md\"}"
rd allow front-loja "$wt/loja-web/src/a.ts"
try deny front-loja Grep '{"pattern":"saldo"}' id
try deny front-loja Grep "{\"pattern\":\"saldo\",\"path\":\"$root/company\"}" id
try allow front-loja Grep "{\"pattern\":\"saldo\",\"path\":\"$wt/loja-web\"}" id
try deny front-loja Glob '{"pattern":"company/finance/**"}' id
sh deny front-loja "cat company/finance/saldo.md"
sh deny front-loja "grep -r saldo company/"
sh allow contador "cat company/finance/saldo.md"

# Company configuration through the terminal
sh deny front-loja "echo x >> .claude/project.conf"
sh deny front-loja "sed -i s/a/b/ .claude/company.json"
sh deny front-loja "cd .claude && echo x > project.conf"
sh deny front-loja "python3 -c \"open('.claude/company.json','w')\""
sh deny contador "rm -rf $root/.claude/hooks"
sh ask ceo "sed -i s/a/b/ .claude/company.json" ""
sh allow front-loja "cat .claude/project.conf > /tmp/x"
sh allow front-loja "ls ops 2>/dev/null"

# Git and worktrees
sh allow front-loja "git -C $wt/loja-web commit -m 'fix ops and setup'"
sh allow front-loja "git -C worktrees/fix-a/loja-web push -u origin HEAD"
sh allow front-app "git -C $wt/app-mono commit -m x"
sh allow front-loja "git commit -m x" id "$wt/loja-web"
sh deny front-loja "git commit -m x"
sh deny front-loja "git commit -m x" id "$wt/loja-api"
sh deny front-loja "echo x > a.go" id "$wt/loja-api"
sh allow front-loja "git -C $wt/loja-web add a.ts" id "$wt/loja-api"
sh allow front-loja "W=$wt/loja-web; git -C \$W commit -m x" id "$wt/loja-api"
sh deny front-loja "git -C $wt/loja-api commit -m x"
sh deny front-loja "rm $wt/loja-api/a.go"
sh deny front-loja "echo x > $wt/loja-api/a.go"
sh allow front-loja "cat $wt/loja-api/a.go > /tmp/a.go"
sh deny front-loja "git -C $wt/loja-web push origin main"
sh deny front-loja "git -C $wt/loja-web push --force origin HEAD"
sh deny contador "echo x > $wt/loja-web/a.ts"
sh deny ceo "echo x > $wt/loja-web/a.ts" ""
sh deny ceo "git push origin main" ""
sh deny ceo "git worktree add x" ""
sh allow ceo ".claude/skills/workspace/scripts/workspace.sh add fix a loja-web" ""
sh deny front-loja ".claude/skills/workspace/scripts/workspace.sh add fix a loja-web"
sh allow front-loja "git -C repos/loja-api log --oneline"
sh deny front-loja "git -C repos/loja-api checkout x"
sh deny back-loja "cd repos/loja-api && npm install"

# PR, merge, deploy and cloud
sh allow ceo "gh pr create -t x" ""
sh ask ceo "gh pr merge 1" ""
sh ask ceo "gh workflow run deploy.yml" ""
sh ask ceo "gh pr merge 1 && gh pr create -t x" ""
sh deny ceo "gh pr merge 1 && git push origin main" ""   # deny wins over ask
sh deny front-loja "gh pr create -t x"
sh deny contador "gh pr merge 1"
sh deny back-loja "gh api repos/x/y/pulls -X POST"
sh deny back-loja "aws s3 cp a s3://b"
sh deny ceo "terraform apply" ""
try deny back-loja Monitor '{"command":"gh pr merge 1"}' id

# Read-only agents
sh allow reviewer "git -C $wt/loja-web diff origin/main...HEAD"
sh deny reviewer "git -C $wt/loja-web commit -m x"
sh deny reviewer "echo x > $wt/loja-web/a"
sh allow reviewer "npm test > /tmp/saida.txt"
sh deny reviewer "aws s3 ls"

# Session start: open meetings are listed, decided ones are not
start() { CLAUDE_PROJECT_DIR="$root" "$root/.claude/hooks/session-start.sh" </dev/null; }
sed 's/Situação:\*\* em andamento/Situação:** decidida/' "$root/.claude/skills/meeting/templates/ata.md" >"$root/meetings/a.md"
grep -q 'Reuniões em aberto' <<<"$(start)" && no "listou reunião decidida" || ok
cp "$root/.claude/skills/meeting/templates/ata.md" "$root/meetings/b.md"
grep -q 'Reuniões em aberto: meetings/b.md' <<<"$(start)" && ok || no "não listou reunião em aberto"

# Broken environment: everything is denied
broken() { # broken <label> <env and command...>
  local label="$1"; shift
  jq -n --arg d "$root" '{agent_type:"ceo",cwd:$d,tool_name:"Bash",tool_input:{command:"git status"}}' | "$@" >/dev/null 2>&1
  [ $? = 2 ] && ok || no "não barrou com $label"
}
mkdir "$work/bin"; for b in bash cat realpath grep sed; do ln -s "$(command -v $b)" "$work/bin/$b"; done
broken "jq ausente" env PATH="$work/bin" CLAUDE_PROJECT_DIR="$root" bash "$guard"
printf 'lixo' | CLAUDE_PROJECT_DIR="$root" "$guard" >/dev/null 2>&1; [ $? = 2 ] && ok || no "não barrou entrada inválida"
cp "$root/.claude/company.json" "$work/c.json"; echo '{' >"$root/.claude/company.json"
broken "company.json inválido" env CLAUDE_PROJECT_DIR="$root" "$guard"
rm "$root/.claude/company.json"; broken "company.json ausente" env CLAUDE_PROJECT_DIR="$root" "$guard"
cp "$work/c.json" "$root/.claude/company.json"
sh ask front-loja "git -C worktrees/fix-a/loja-web -c core.pager=x log"
sh ask front-loja "git -C worktrees/fix-a/loja-web log --output=/tmp/x"
sh ask front-loja "git -C worktrees/fix-a/loja-web fetch --upload-pack=x origin"

# Delivery without pull requests: one exact command, only by the ceo, following APPROVAL_MERGE.
cp "$root/.claude/project.conf" "$work/p.conf"
d1="git -C worktrees/fix-a/loja-web push origin HEAD:main"
sh deny ceo "$d1" ""
sed -i 's/^MERGE_MODE=.*/MERGE_MODE="push"/' "$root/.claude/project.conf"
sh ask ceo "$d1" ""
sh ask ceo "git -C $wt/loja-web push origin HEAD:main" ""
sh deny front-loja "$d1"
sh deny reviewer "$d1"
sh deny ceo "$d1 --force" ""
sh deny ceo "$d1 && git -C worktrees/fix-a/loja-api push origin HEAD:main" ""
sh deny ceo "$d1; echo ok" ""
sh deny ceo "git -C worktrees/fix-a/loja-web push origin +HEAD:main" ""
sh deny ceo "git -C worktrees/fix-a/loja-web commit -m x" ""
sh allow front-loja "git -C worktrees/fix-a/loja-web push -u origin HEAD"
sed -i 's/^APPROVAL_MERGE=.*/APPROVAL_MERGE="deny"/' "$root/.claude/project.conf"
sh deny ceo "$d1" ""
sed -i 's/^APPROVAL_MERGE=.*/APPROVAL_MERGE="auto"/' "$root/.claude/project.conf"
sh allow ceo "$d1" ""
cp "$work/p.conf" "$root/.claude/project.conf"

cp "$root/.claude/project.conf" "$work/p.conf"; rm "$root/.claude/project.conf"
broken "project.conf ausente" env CLAUDE_PROJECT_DIR="$root" "$guard"
echo 'X="' >"$root/.claude/project.conf"; broken "project.conf quebrado" env CLAUDE_PROJECT_DIR="$root" "$guard"
cp "$work/p.conf" "$root/.claude/project.conf"
[ "$(jq -r '.hooks.PreToolUse[0].hooks[0].onFailure' "$root/.claude/settings.json")" = block ] && ok || no "onFailure"

echo "$pass ok, $fails falha(s)"
[ "$fails" = 0 ]
