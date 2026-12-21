# Como aplicar as respostas

Trabalhe só em `drafts/<slug>/`. Abaixo, os caminhos são os da versão instalada; no rascunho, `.claude/` é `claude/`,
`CLAUDE.md` é `CLAUDE.tpl.md` e `.gitignore` é `gitignore`. Dentro dos textos, escreva sempre o caminho instalado.

Lacunas `{{NOME}}` marcam o que falta. Liste com `bin/orchestrator.sh check <slug>`. Ao
preencher, escreva regra curta e concreta, no idioma do usuário, sem copiar a conversa.

## Onde cada resposta entra

| Resposta | Onde |
|---|---|
| Projeto, repositórios, idiomas, git, produção | `CLAUDE.md` (nome e descrição também no `README.md`) |
| Pasta e Git da configuração | opções do `install`; se mudanças vão por PR, regra em `CLAUDE.md` |
| Regras invioláveis | `CLAUDE.md`, com o tipo de garantia; mais o bloqueio, se houver |
| Tipos de trabalho | tabela em `CLAUDE.md` **e** `BRANCH_PREFIXES` em `.claude/project.conf` (os mesmos) |
| PR, merge e deploy | tabela de aprovações em `CLAUDE.md` **e** `APPROVAL_*` em `.claude/project.conf` |
| Estilo de conversa, autonomia, o que lembrar | `.claude/agents/core/lead.md` |
| Notas de stack | `.claude/agents/core/dev.md` |
| Definição de pronto | `CLAUDE.md` |
| Cards, PR, deploy, ambiente local | a skill de mesmo nome |
| Fluxo do usuário | nova skill `.claude/skills/<fluxo>/SKILL.md` e uma linha em "Fluxos" no `CLAUDE.md` |
| Fluxo agendado | a skill, um job em `ops/jobs/<fluxo>.md` e um agente com só as ferramentas necessárias |
| Papel novo | `.claude/agents/<nome>.md` e uma linha em "Delegação" no `lead` |

Skill de fluxo: `name` e `description` (o que faz e quando usar) no frontmatter; no corpo, gatilho, passos, ferramentas,
aprovações, resultado esperado e o que fazer se falhar.

## Transformar regra em bloqueio

| A regra fala de | Mecanismo |
|---|---|
| comando que ninguém pode rodar | `DENY_COMMANDS` |
| comando que sempre pede ok | `ASK_COMMANDS` |
| comando de deploy, só do `lead` | `DEPLOY_COMMANDS` (segue `APPROVAL_DEPLOY`) |
| branch protegida | `PROTECTED_BRANCHES` |
| nuvem somente leitura | `READONLY_CLOUD` |
| ferramenta de MCP proibida ou com ok | `permissions.deny` / `permissions.ask` em `.claude/settings.json`: `mcp__<servidor>__<tool>` |
| arquivo que ninguém edita | `permissions.deny`: `Edit(/worktrees/*/<repo>/<caminho>/**)` |
| MCP só para alguns agentes | `tools` ou `disallowedTools` no frontmatter de cada agente |

Regexes em `project.conf` são ERE entre aspas simples. Teste cada bloqueio novo mandando ao guard um comando que deve
ser barrado e um parecido que deve passar, sem executar nenhum dos dois. O guard lê `.claude/project.conf`: rode na
pasta instalada, logo depois do `install`:

```bash
jq -n --arg c "<comando>" '{agent_type:"dev",tool_name:"Bash",tool_input:{command:$c}}' \
  | CLAUDE_PROJECT_DIR="$PWD" .claude/hooks/guard.sh; echo "saída: $?"   # 2 = barrado; JSON com "ask" = pede ok
```

O guard reconhece padrões; não é um sandbox. Regra crítica pede também a trava no serviço (proteção de branch,
credencial sem permissão de escrita).

## MCPs e cards

- Use os nomes exatos das tools que aparecem na sessão. Dê a cada agente o mínimo.
- Só o `lead` escreve nos cards. `dev` e `tester`: `disallowedTools: mcp__<servidor>`. `investigator` tem lista fechada
  em `tools`: acrescente só as de leitura.
- MCP novo: mostre o comando `claude mcp add` e rode só com ok. Autenticação é com o usuário.

## Remover o que não se aplica

Apague em vez de deixar vazio, junto com as menções no `lead`, no `CLAUDE.md` e nas outras skills.

- **Sem gerenciador de cards:** skill `card`. `tasks/` é o registro.
- **Sem ambiente local:** skill `local-testing` e a entrada em `skills:` do `tester`.
- **Sem deploy:** skill `deploy`.
- **Sem código:** `dev`, `reviewer`, `tester`, `investigator` e as skills `workspace`, `pr`, `deploy`, `local-testing`;
  deixe `BRANCH_PREFIXES=""` e tire a tabela de tipos. Os papéis passam a ser os dos fluxos do usuário.
- **GitLab, Bitbucket:** adapte a skill `pr`. O guard só reconhece o `gh`: ponha os comandos de merge em `ASK_COMMANDS`
  ou `DENY_COMMANDS`.

## Pasta e Git

- `install --git` só inicia o repositório. O commit inicial, com ok, leva a mensagem no idioma combinado.
- Remoto: `gh repo create <dono>/<nome> --private --source <pasta> --push`, com ok para o nome e o dono.
- `repos/`, `worktrees/`, `tasks/` e `reports/` ficam fora do Git da configuração.
- Pasta com arquivos próprios: junte no rascunho o conteúdo útil do `CLAUDE.md`, `.claude/settings.json`, `.gitignore` e
  `README.md` existentes antes de `--overwrite`.
