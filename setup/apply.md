# Como aplicar as respostas

Trabalhe só em `drafts/<slug>/`. Abaixo, os caminhos são os da versão instalada; no rascunho, `.claude/` é `claude/`,
`CLAUDE.md` é `CLAUDE.tpl.md` e `.gitignore` é `gitignore`. Dentro dos textos, escreva sempre o caminho instalado.

## Ordem

1. **Quadro:** escreva `.claude/company.json` a partir do organograma aprovado. Campos em `docs/company.md`; exemplo de
   empresa com dois produtos em `setup/company.example.json`. Não copie agente que o usuário não pediu.
2. Rode `bin/orchestrator.sh check <slug>`. Ele recusa quadro incoerente e cria `products/<produto>/PRODUCT.md` com lacunas.
3. Preencha as lacunas `{{NOME}}` que o `check` listar, e os moldes em `setup/roles/` que tiverem lacuna. Regra curta e
   concreta, no idioma do usuário, sem copiar a conversa.
4. Repita o `check` até passar.

Edite o rascunho com as ferramentas de arquivo, que já estão liberadas em `drafts/`. Script no terminal para trocar texto
interrompe o usuário com um pedido de permissão que ele não tem como avaliar.

Os agentes em `.claude/agents/` são **gerados** a cada `check` e `install`. Não os escreva: mude o `company.json` ou o molde
do papel. Não mexa nos moldes para dizer algo de um agente só; isso vai em `notes`.

## Onde cada resposta entra

| Resposta | Onde |
|---|---|
| Quem existe, produto, repositórios, a quem recorre | `.claude/company.json` |
| Stack e particularidades de um agente (regime de imposto, público, linguagem) | `notes` do agente em `company.json` |
| O que é reservado e quem vê | `private` em `company.json`; exceção de leitura em `reads` |
| O **conteúdo** reservado (orçamento, faturamento, contrato, nome de cliente) | só um arquivo na pasta reservada, como `company/finance/contexto.md` |
| Quem usa cada MCP | `mcp` do agente em `company.json` |
| Um produto: descrição, repositórios, dependência, regras, produção | `products/<produto>/PRODUCT.md` |
| Empresa, idiomas, Git, definição de pronto, regras comuns | `CLAUDE.md` (nome e descrição também no `README.md`) |
| Pasta e Git da configuração | opções do `install`; se mudanças vão por PR, regra em `CLAUDE.md` |
| Regras invioláveis | `CLAUDE.md`, com o tipo de garantia; mais o bloqueio, se houver |
| Tipos de trabalho | tabela em `CLAUDE.md` **e** `BRANCH_PREFIXES` em `.claude/project.conf` (os mesmos) |
| PR, merge e deploy | tabela de aprovações em `CLAUDE.md` **e** `APPROVAL_*` em `.claude/project.conf` |
| Quanto o Claude Code pergunta | o modo é do usuário, não da pasta: `auto` em `.claude/settings.json` é ignorado. Comandos de teste e build entram em `permissions.allow`, numa forma que valha também para caminho absoluto: `Bash(npm --prefix * test*)` |
| Estilo de conversa, autonomia, o que lembrar | `setup/roles/ceo.md` |
| Cards, PR, deploy, ambiente local | a skill de mesmo nome |
| Guia de marca, sistema de design, documentos existentes | cópia na área do agente, em `company/<área>/`, com ok do usuário |
| Fluxo do usuário | nova skill `.claude/skills/<fluxo>/SKILL.md` e uma linha em "Fluxos" no `CLAUDE.md` |
| Fluxo agendado | a skill, um job em `ops/jobs/<fluxo>.md` e o agente do quadro que o executa |
| Papel que não está no catálogo | `setup/roles/<papel>.md` (ver `docs/company.md`) e o agente em `company.json` |

**Dado reservado não entra em `notes`, `CLAUDE.md`, `PRODUCT.md`, `ceo.md` nem skill**: todos os agentes leem esses arquivos
e eles vão para o Git. Escreva ali só a regra ("desconto passa pelo contador"), sem o valor. O mesmo vale para
`setup/answers.md`: registre "teto informado, está em company/finance".

Skill de fluxo: `name` e `description` (o que faz e quando usar) no frontmatter; no corpo, gatilho, passos, ferramentas,
aprovações, resultado esperado e o que fazer se falhar.

## Transformar regra em bloqueio

| A regra fala de | Mecanismo |
|---|---|
| onde um agente escreve | `repos` e `areas` em `company.json` |
| o que um agente não pode ver | `private` em `company.json` |
| MCP só para alguns agentes | `mcp` em `company.json`: `linear` (servidor) ou `banco__get_balance` (uma ferramenta) |
| ação de MCP que pede ok ou é proibida para todos | `permissions.ask` / `permissions.deny` em `.claude/settings.json`: `mcp__<servidor>__<tool>` |
| quem abre PR, faz merge ou deploy | `can` em `company.json` (padrão: só o `ceo`) e `APPROVAL_*` |
| comando que ninguém pode rodar | `DENY_COMMANDS` |
| comando que sempre pede ok | `ASK_COMMANDS` |
| comando de deploy | `DEPLOY_COMMANDS` (segue `APPROVAL_DEPLOY`) |
| branch protegida | `PROTECTED_BRANCHES` |
| nuvem somente leitura | `READONLY_CLOUD` |
| arquivo que ninguém edita | `permissions.deny`: `Edit(/worktrees/*/<repo>/<caminho>/**)` |

Regexes em `project.conf` são ERE entre aspas simples. Teste cada bloqueio novo mandando ao guard uma ação que deve ser
barrada e uma parecida que deve passar, sem executar nenhuma. Rode na pasta instalada, logo depois do `install`:

```bash
jq -n --arg a "<agente>" --arg c "<comando>" --arg d "$PWD" \
  '{agent_type:$a,cwd:$d,tool_name:"Bash",tool_input:{command:$c}}' \
  | CLAUDE_PROJECT_DIR="$PWD" .claude/hooks/guard.sh; echo "saída: $?"   # 2 = barrado; JSON com "ask" = pede ok
```

O guard reconhece padrões; não é um sandbox. Regra crítica pede também a trava no serviço (proteção de branch,
credencial sem permissão de escrita).

## MCPs e cards

- Use os nomes exatos das tools que aparecem na sessão. Dê a cada agente o mínimo: de banco e finanças, só as de leitura.
- Só o `ceo` escreve nos cards. PM e PO entregam o texto a ele; se precisarem consultar, libere só as tools de leitura.
- Papel com `tools:` no molde só enxerga o que está na lista: para dar um MCP a `reviewer` ou `investigator`, acrescente a
  tool também ali.
- MCP novo: mostre o comando `claude mcp add` e rode só com ok. Autenticação é com o usuário.

## Remover o que não se aplica

Apague em vez de deixar vazio, junto com as menções no `CLAUDE.md` e nas outras skills. Molde de papel não usado pode ficar:
sem agente no quadro, não vira nada, e serve para uma contratação futura.

- **Sem gerenciador de cards:** skill `card`. `tasks/` é o registro.
- **Sem ambiente local:** skill `local-testing` e a entrada em `skills:` do molde `tester`.
- **Sem deploy:** skill `deploy`.
- **Sem código:** nenhum agente de engenharia nem de qualidade; skills `workspace`, `pr`, `deploy` e `local-testing`; deixe
  `BRANCH_PREFIXES=""` e tire a tabela de tipos. `products` pode ficar sem `repos`, ou vazio.
- **Sem GitHub, sem PR:** `MERGE_MODE="push"` e `APPROVAL_PR="deny"` em `project.conf`; apague da skill `pr` as seções de PR,
  CI e merge e deixe "Sem pull request". Quem entrega é o `ceo`, com `APPROVAL_MERGE`. O servidor Git não terá proteção
  própria: diga isso ao usuário.
- **GitLab, Bitbucket:** adapte a skill `pr`. O guard só reconhece o `gh`: ponha os comandos de merge em `ASK_COMMANDS`
  ou `DENY_COMMANDS`.

## Pasta e Git

- `install --git` só inicia o repositório. O commit inicial, com ok, leva a mensagem no idioma combinado.
- Remoto: `gh repo create <dono>/<nome> --private --source <pasta> --push`, com ok para o nome e o dono.
- `repos/`, `worktrees/`, `tasks/` e `reports/` ficam fora do Git da configuração. Atas, produtos e áreas entram.
- **Áreas reservadas:** acrescente cada pasta de `private` ao `.gitignore` (`/company/finance/`), salvo pedido explícito do
  usuário. Confira antes do primeiro commit: `git check-ignore company/finance`.
- Pasta com arquivos próprios: junte no rascunho o conteúdo útil do `CLAUDE.md`, `.claude/settings.json`, `.gitignore` e
  `README.md` existentes antes de `--overwrite`.

## Contratar, demitir e mudar depois

`bin/orchestrator.sh load <slug> <pasta>`, mude o `company.json` e instale de novo com `--overwrite`, com ok. O arquivo de
quem saiu vai para o backup; os documentos da área dele continuam na pasta. Decida com o usuário quem passa a cuidar dela,
porque área reservada precisa de dono.

## Migrar uma instalação antiga

Instalações com `lead` e `dev` não têm `company.json`. O `load` cria um rascunho novo e deixa os arquivos antigos em
`drafts/<slug>/previous/`, só para leitura: a pasta não é instalada. `project.conf`, respostas, jobs e skills próprias do
usuário já vêm no lugar.

1. Leia `previous/` e as respostas. Proponha o quadro a partir do que já existe:

   | Antes | Agora |
   |---|---|
   | `lead` | `ceo` |
   | `dev` | um agente de engenharia por repositório ou grupo de repositórios |
   | `reviewer`, `tester`, `investigator` | os mesmos |
   | papel criado pelo usuário | molde em `setup/roles/`, com `can` e, no quadro, `areas` ou `mcp` |

2. Pergunte só o que falta: quais produtos, que áreas contratar, o que é reservado.
3. Passe para os lugares novos o que o usuário personalizou: regras e tabelas do `CLAUDE.md`, repositórios e produção para o
   `PRODUCT.md`, estilo e autonomia do `lead` para `setup/roles/ceo.md`, notas de stack do `dev` para `notes`, permissões do
   `settings.json` e o que ele mudou nas skills padrão.
4. Nos jobs, troque `agent: lead` ou `agent: dev` por alguém do quadro.
5. Mostre o que muda e instale com `--overwrite`, com ok. Os arquivos antigos vão para `.orchestrator-backup/`; `repos/`,
   `worktrees/`, `tasks/` e `reports/` não são tocados. Tasks em andamento continuam valendo.
