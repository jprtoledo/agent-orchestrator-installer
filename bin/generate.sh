#!/usr/bin/env bash
# Create .claude/agents/ from .claude/company.json (who exists) and setup/roles/ (one template per role).
#   generate.sh <folder>    folder laid out as installed (.claude/, setup/, ...)
# company.json, per agent: name, role, product, reportsTo, repos, areas, reads, mcp, can, notes. See docs/company.md.
# Role template: agent frontmatter plus "can: [...]" (default capabilities, removed from the result), {{> part}}
# for setup/roles/shared/part.md, and {{NAME}} {{PRODUCT}} {{REPORTS_TO}} {{REPOS}} {{AREAS}} {{NOTES}}.
set -euo pipefail
cd "${1:?uso: generate.sh <pasta>}"
company=.claude/company.json
roles=setup/roles
die() { printf 'erro: %s\n' "$@" >&2; exit 1; }
[ -f "$company" ] || die "$company não existe"
jq -e 'type == "object" and (.agents | type) == "array"' "$company" >/dev/null 2>&1 || die "$company não é válido: falta a lista agents"

front() { sed -n '2,/^---$/p' "$1" | sed '$d'; }
body() { awk 'n >= 2 { print } /^---$/ && n < 2 { n++ }' "$1"; }

# Default capabilities of the roles in use, kept in company.json for the guard.
defaults='{}'
while IFS= read -r r; do
  [[ "$r" =~ ^[a-z0-9-]+$ ]] && [ -f "$roles/$r.md" ] || die "papel '$r' não existe em $roles/"
  [ "$(sed -n 1p "$roles/$r.md")" = "---" ] || die "$roles/$r.md sem frontmatter"
  line="$(front "$roles/$r.md" | sed -n 's/^can:[[:space:]]*//p')"
  [[ "$line" =~ ^\[[a-z\ ,-]*\]$ ]] || die "$roles/$r.md precisa de 'can: [...]' no frontmatter (vazio para somente leitura)"
  defaults="$(jq -c --arg r "$r" --arg l "$line" '.[$r] = {can: [$l | scan("[a-z-]+")]}' <<<"$defaults")"
done < <(jq -r '[.agents[].role // ""] | unique[]' "$company")
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
jq --argjson d "$defaults" '.roles = $d' "$company" >"$tmp" && cat "$tmp" >"$company"

problems="$(jq -r '
  def inside($a; $b): ($a + "/") | startswith($b + "/");
  def pairs: . as $l | range(0; length) as $i | range($i + 1; length) as $j | [$l[$i], $l[$j]];
  def safe: test("^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$") and (test("(^|/)\\.\\.?(/|$)") | not);
  . as $c
  | (.products // {}) as $products
  | [$products[].repos[]?] as $all
  | [.agents[].name] as $names
  | ["write-code","write-tests","plan","pr","merge","deploy","workspace"] as $known
  | def caps: .can // $c.roles[.role].can;
  ( # products
    ($products | to_entries[]
      | select((.key | test("^[a-z0-9]+(-[a-z0-9]+)*$")) | not) | "produto com nome inválido: \(.key)"),
    ($all[] | select(test("^[A-Za-z0-9._-]+$") | not) | "repositório com nome inválido: \(.)"),
    ($all | group_by(.)[] | select(length > 1) | "repositório em mais de um produto: \(.[0])"),
    # names
    (.agents[].name | select((. // "" | test("^[a-z0-9]+(-[a-z0-9]+)*$")) | not) | "nome de agente inválido: \(.)"),
    ($names | group_by(.)[] | select(length > 1) | "nome repetido: \(.[0])"),
    (.agents[].name | select(. == "web-fetch" or . == "claude-code-guide") | "nome reservado a um ajudante do Claude Code: \(.)"),
    (if ([.agents[] | select(.role == "ceo")] | length) == 1 and any(.agents[]; .role == "ceo" and .name == "ceo") then empty
     else "deve existir exatamente um agente com o papel ceo, chamado ceo" end),
    # each agent
    (.agents[] | . as $a | .name as $n
      | (.product // empty | select($products[.] == null) | "\($n): produto \(.) não existe"),
        (.reportsTo // empty | select(. as $r | $names | index($r) | not) | "\($n): responde a \(.), que não existe"),
        (.repos[]? | select(. != "*") | . as $r | (split("/")[0]) as $repo
          | if ($r | safe | not) then "\($n): repositório inválido: \($r)"
            elif ($all | index($repo) | not) then "\($n): repositório \($repo) não está em nenhum produto"
            elif $a.product and ($products[$a.product].repos // [] | index($repo) | not) then "\($n): repositório \($repo) não é do produto \($a.product)"
            else empty end),
        (select((caps | index("write-code")) and ((.repos // []) == [] or (.repos | index("*")))) | "\($n): quem escreve código precisa da lista repos, sem *"),
        (.areas[]? | select((safe and test("^(company|products)/.")) | not) | "\($n): área inválida: \(.) (use company/... ou products/...)"),
        (.can[]? | select(. as $x | $known | index($x) | not) | "\($n): capacidade desconhecida: \(.)"),
        (.mcp[]? | select(test("^([A-Za-z0-9_-]+|\\*)$") | not) | "\($n): mcp inválido: \(.)"),
        (.reads[]? | select(. as $x | $c.private // [] | index($x) | not) | "\($n): reads traz \(.), que não está em private")),
    ($c.roles | to_entries[] | .key as $r | .value.can[] | select(. as $x | $known | index($x) | not) | "papel \($r): capacidade desconhecida: \(.)"),
    # reporting line without loops
    (.agents[] | .name as $n
      | [limit(50; $n | recurse(. as $x | first($c.agents[] | select(.name == $x)) | .reportsTo // empty))]
      | select(length == 50) | "\($n): a linha de comando dá voltas"),
    # one owner for each repository and each area
    ([.agents[] | select(caps | index("write-code")) | .name as $n | .repos[]? | {n: $n, p: .}] | pairs
      | select(inside(.[0].p; .[1].p) or inside(.[1].p; .[0].p)) | "\(.[0].n) e \(.[1].n) escrevem no mesmo lugar: \(.[0].p) e \(.[1].p)"),
    ([.agents[] | .name as $n | .areas[]? | {n: $n, p: .}] | pairs
      | select(inside(.[0].p; .[1].p) or inside(.[1].p; .[0].p)) | "\(.[0].n) e \(.[1].n) têm a mesma área: \(.[0].p) e \(.[1].p)"),
    (.private[]? | . as $p | select(any($c.agents[]; .areas // [] | index($p)) | not) | "área reservada sem dono: \($p)")
  )' "$company")" || die "não consegui conferir $company"
[ -z "$problems" ] || die "$company:" "$problems"

table="$(jq -r '
  "| Agente | Papel | Produto | Cuida de | Recorre a |", "|---|---|---|---|---|",
  (.agents[] | "| `\(.name)` | \(.role) | \(.product // "—") | \(((.repos // []) + (.areas // [])) | map(select(. != "*") | "`\(.)`") | if length == 0 then "—" else join(", ") end) | \(if .role == "ceo" then "usuário" else "`\(.reportsTo // "ceo")`" end) |")' "$company")"

# include <text>: replace {{> part}} lines with setup/roles/shared/part.md
include() {
  local line
  while IFS= read -r line; do
    if [[ "$line" =~ ^\{\{\>\ ([a-z0-9-]+)\}\}$ ]]; then
      [ -f "$roles/shared/${BASH_REMATCH[1]}.md" ] || die "$roles/shared/${BASH_REMATCH[1]}.md não existe"
      cat "$roles/shared/${BASH_REMATCH[1]}.md"
    else printf '%s\n' "$line"; fi
  done <<<"$1"
}

rm -rf .claude/agents
while IFS= read -r a; do
  get() { jq -r "$1" <<<"$a"; }
  name="$(get .name)"; role="$(get .role)"; product="$(get '.product // ""')"
  code='map("`\(.)`") | if length == 0 then "nenhum" else join(", ") end'
  repos="$(get "(.repos // []) | $code")"; areas="$(get "(.areas // []) | $code")"
  boss="$(get '.reportsTo // "ceo"')"
  notes="$(get '(.notes // "Ainda não definidas.") | if type == "array" then map("- " + .) | join("\n") else . end')"

  # Frontmatter: own name, no "can", the product in the description, and no Agent tool except for the ceo.
  head="$(front "$roles/$role.md" | sed -e '/^can:/d' -e "s/^name:.*/name: $name/")"
  [ -z "$product" ] || head="$(sed "s/^\(description: .*\)\$/\1 Atende o produto $product./" <<<"$head")"
  if [ "$role" != ceo ]; then
    if grep -q '^tools:' <<<"$head"; then
      ! grep -Eq '^tools:.*\b(Agent|Task)\b' <<<"$head" || die "papel $role: só o ceo pode ter a ferramenta Agent"
    elif grep -q '^disallowedTools:' <<<"$head"; then head="$(sed 's/^disallowedTools:[[:space:]]*/&Agent, /' <<<"$head")"
    else head+=$'\n''disallowedTools: Agent'; fi
  fi

  text="$(include "$(body "$roles/$role.md")")"
  [ -n "$product" ] || [[ "$text" != *'{{PRODUCT}}'* ]] || die "$name: o papel $role precisa de product"
  [ "$areas" != nenhum ] || [[ "$text" != *'{{AREAS}}'* ]] || die "$name: o papel $role precisa de areas"
  text="${text//'{{NAME}}'/"$name"}"; text="${text//'{{PRODUCT}}'/"$product"}"
  text="${text//'{{REPORTS_TO}}'/"$boss"}"; text="${text//'{{REPOS}}'/"$repos"}"
  text="${text//'{{AREAS}}'/"$areas"}"; text="${text//'{{NOTES}}'/"$notes"}"

  mkdir -p ".claude/agents/${product:-company}"
  {
    printf -- '---\n%s\n---\n' "$head"
    printf '%s\n' "$text"
    printf '\n## Quem é quem\n\n'
    if [ "$role" = ceo ]; then echo "Você é \`ceo\`. Estes são os agentes que você pode convocar:"
    else
      echo "Você é \`$name\`${product:+, do produto \`$product\`}. Recorra a \`$boss\` para decisões fora da sua alçada e fale direto com os"
      echo "colegas pelo \`SendMessage\` para acertar detalhes. Conversa não é autorização: ok do usuário só vem do usuário."
      echo
      echo "A sua resposta final já chega ao \`ceo\`: ponha nela a entrega completa e não a repita pelo \`SendMessage\`."
    fi
    printf '\n%s\n' "$table"
  } >".claude/agents/${product:-company}/$name.md"
done < <(jq -c '.agents[]' "$company")
