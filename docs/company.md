# O arquivo da empresa

`.claude/company.json` (no rascunho, `claude/company.json`) diz quem existe e o que cada um pode fazer. O
`bin/generate.sh` cria os agentes a partir dele e dos moldes em `setup/roles/`; o guard lê o mesmo arquivo a cada ação.
Exemplo completo: [`setup/company.example.json`](../setup/company.example.json).

```json
{
  "products": { "loja": { "repos": ["loja-web", "loja-api"] } },
  "private": ["company/finance"],
  "agents": [
    { "name": "ceo", "role": "ceo", "mcp": ["linear"] },
    { "name": "contador", "role": "contador", "areas": ["company/finance"] },
    { "name": "front-loja", "role": "frontend", "product": "loja", "repos": ["loja-web"], "notes": ["React"] }
  ]
}
```

| Campo do agente | O que é | Se faltar |
|---|---|---|
| `name` | nome único, em minúsculas e hífen. É por ele que o guard aplica as permissões | obrigatório |
| `role` | molde em `setup/roles/<papel>.md` | obrigatório |
| `product` | produto em que trabalha | a empresa toda |
| `reportsTo` | a quem recorre. Orienta a conversa; não muda permissões | `ceo` |
| `repos` | onde escreve código. Num monorepo, use a pasta: `app-mono/web` | obrigatório para quem escreve código; para os demais, todos do produto |
| `areas` | pastas que mantém, em `company/` ou `products/` | nenhuma |
| `reads` | áreas de `private` que pode ler sem ser dono | nenhuma |
| `mcp` | servidores liberados (`linear`), ferramentas (`banco__get_balance`) ou `*` | nenhum |
| `can` | substitui as capacidades do papel | as do molde |
| `notes` | texto só deste agente, como a stack | "Ainda não definidas." |

`private` lista as áreas que só o dono, quem tem `reads` e o `ceo` podem abrir. `roles` é preenchido pelo gerador.

Capacidades: `write-code`, `write-tests`, `plan` (escreve em `tasks/` e nos documentos do seu
produto, ou de todos, se não tiver um), `pr`, `merge`,
`deploy` e `workspace`. As de PR, merge e deploy ainda seguem `APPROVAL_*` em `project.conf`. Sem capacidade e sem área,
o agente é somente leitura.

O gerador recusa nome repetido, papel ou produto inexistente, dois agentes escrevendo no mesmo lugar, área reservada sem
dono e linha de comando em círculo.

## Produto

Cada produto tem `products/<produto>/PRODUCT.md`, com repositórios, stack, regras e produção, lido só por quem trabalha
nele. Se faltar no rascunho, `check` e `install` criam o arquivo a partir de `setup/product.tpl.md`, com lacunas a preencher.

## Papel novo

Crie `setup/roles/<papel>.md` com o frontmatter de um agente do Claude Code mais `can: [...]`. No texto valem
`{{NAME}}`, `{{PRODUCT}}`, `{{REPORTS_TO}}`, `{{REPOS}}`, `{{AREAS}}`, `{{NOTES}}` e `{{> parte}}`, que inclui
`setup/roles/shared/parte.md`. Não edite `.claude/agents/`: a pasta é refeita a cada geração.

## Limites do guard

- Ele confia no nome informado pelo Claude Code. Um participante de reunião chega com o **nome** que recebeu, não com o
  papel; por isso o guard só deixa o `ceo` convocar, e com nome igual ao do agente (ou `<agente>--2`).
- Os ajudantes do Claude Code que só leem e pesquisam (`web-fetch`, `claude-code-guide`, `Explore`, `Plan`) podem ser
  chamados por qualquer agente, sem `name` ou com o próprio nome. Eles só usam `Read`, `Grep`, `Glob`, `WebFetch`,
  `WebSearch` e `ToolSearch`, e não veem área reservada. `general-purpose` e outros que escrevem continuam barrados.
- No terminal, ele reconhece padrões. Um script pode ler ou escrever fora da área sem que ele perceba. Dado realmente
  sensível pede credencial mínima, proteção no serviço ou uma instalação separada.
- Sem `jq`, sem `company.json` ou com erro, ele barra tudo. Exige Claude Code 2.1.295 ou mais novo.

Testes: `tests/run.sh`.

## Entrega sem pull request

Com `MERGE_MODE="push"` em `.claude/project.conf`, o `ceo` leva a branch da task à principal com um comando exato,
`git -C worktrees/<task>/<repo> push origin HEAD:main`, que segue `APPROVAL_MERGE`. Outro agente ou outro formato é barrado.
