![Conte como você trabalha. Receba uma equipe. Um "oi" chega ao lead, que coordena dev, reviewer, tester, investigator e os papéis que você criar.](docs/images/hero.png)

# Agent Orchestrator Installer

Pedir código para uma IA é fácil. Difícil é explicar, toda vez, como **você** trabalha: o que precisa de revisão, o que
ninguém pode tocar, quando parar e perguntar.

Este projeto pergunta uma vez. Ele entrevista você, desenha a configuração e instala, na pasta que você escolher, uma
equipe de agentes do [Claude Code](https://code.claude.com/docs) que já conhece as suas regras.

> *An interview-driven installer that sets up a team of Claude Code agents tailored to how you work. The docs are in
> Portuguese, but you can ask for the interview in your language.*

## Comece com um "oi"

```bash
git clone https://github.com/jprtoledo/agent-orchestrator-installer.git
cd agent-orchestrator-installer
claude
```

Diga "oi" e responda. Há um caminho **rápido**, só com o essencial, e um **completo**. Dá para parar no meio e retomar
depois.

Antes de instalar, ele pega dois ou três pedidos que você faria de verdade e narra o que aconteceria em cada um,
mostrando onde você seria chamado. Se não parecer o seu jeito de trabalhar, vocês ajustam. A sua pasta só é tocada
depois do seu ok.

## Suas respostas viram regras

![Exemplos: "O merge é sempre comigo" vira APPROVAL_MERGE=ask; "a gente também usa branch docs/" vira um novo prefixo; "ninguém roda terraform na mão" vira um comando barrado; "toda sexta escrevo as novidades da semana" vira uma skill.](docs/images/respostas.png)

A entrevista passa pela sua rotina, repositórios, MCPs, aprovações, tipos de branch, produção e pelo que "pronto"
significa para você. O que dá para descobrir sozinho, ele descobre e só pede confirmação.

Cada regra importante sai com um rótulo honesto:

- **Bloqueio:** a ação é barrada ou pede o seu ok antes de acontecer.
- **Verificação:** o `reviewer` confere em toda revisão.
- **Instrução:** orienta os agentes, mas nada impede tecnicamente.

## A equipe

![lead delega e não escreve código; dev escreve só na worktree da task; reviewer e investigator são somente leitura; tester escreve só arquivos de teste.](docs/images/equipe.png)

Você conversa só com o `lead`. Papéis que não servem saem, e novos entram: se o seu trabalho inclui escrever, atender ou
analisar, a equipe pode incluir também.

## O caminho de um pedido

```mermaid
flowchart TD
    P(["Seu pedido"]) --> L["lead<br/>define o tipo"]
    L -->|"não sei a causa"| I["investigator"]
    I --> L
    L --> D["dev<br/>worktree isolada"]
    D --> R{"reviewer"}
    R -->|"problema"| D
    R -->|"ok"| T{"tester<br/>se o tipo pedir"}
    T -->|"defeito"| D
    T -->|"ok"| PR["PR e CI"]
    PR --> OK{"Seu ok"}
    OK --> F(["Merge e deploy"])
```

O tamanho do processo acompanha o risco. Corrigir um texto não passa pelo mesmo caminho que mudar o banco, e você escolhe
o ponto de partida:

| | Leve | Equilibrado | Rigoroso |
|---|---|---|---|
| **Bom para** | protótipo, projeto pessoal | produto em uso | clientes, dinheiro, dados sensíveis |
| **Revisão** | mudanças grandes | todas, menos emergência | todas |
| **Plano antes de codar** | nunca | mudanças grandes | tudo, menos emergência |
| **Merge** | sozinho, com CI verde | pede ok | pede ok |
| **Deploy** | pede ok | pede ok | pede ok, com plano de volta |

Mais rigor usa mais agentes por pedido, portanto mais tempo e mais do seu plano.

## O que acontece com a sua pasta

- **Rascunho primeiro.** Tudo é montado em `drafts/`, fora do Git, e verificado antes de ser copiado.
- **Nada é sobrescrito em silêncio.** Se já houver arquivos diferentes, a instalação para e mostra a lista. Com o seu ok,
  os antigos vão para um backup.
- **Git do seu jeito:** sem Git, só local, com remoto privado ou num repositório que já existe.
- **O instalador não vai junto.** Para ajustar depois, volte aqui e diga o que quer mudar.

## Requisitos

- Claude Code, `git`, `jq`, bash e ferramentas GNU (Linux ou WSL).
- `gh`, se o projeto usar GitHub. Outros serviços exigem adaptar o fluxo de PR.
- systemd, só para tarefas agendadas e acesso remoto.

## Bom saber

- **O guard não é um sandbox.** Ele reconhece padrões nos comandos e evita acidentes. Para o que é crítico, use também
  proteção de branch e credenciais com permissão mínima.
- **O projeto é novo.** A instalação e os bloqueios foram testados com scripts; a entrevista ainda tem pouca estrada. Se
  algo sair estranho, [abra uma issue](https://github.com/jprtoledo/agent-orchestrator-installer/issues).

## Por dentro

| Caminho | O que é |
|---|---|
| [`AGENTS.md`](AGENTS.md) | como o instalador conduz a conversa |
| [`setup/guide.md`](setup/guide.md) | roteiro da entrevista |
| [`setup/apply.md`](setup/apply.md) | onde cada resposta entra |
| [`template/`](template) | a versão instalada: agentes, skills, hooks e scripts |
| [`bin/orchestrator.sh`](bin/orchestrator.sh) | cria o rascunho, verifica e instala |
| [`docs/images/src/`](docs/images/src) | fontes das imagens deste README |

Em `template/`, `claude/`, `CLAUDE.tpl.md` e `gitignore` têm nome neutro para não valerem aqui. Na instalação, viram
`.claude/`, `CLAUDE.md` e `.gitignore`.

## Licença

[MIT](LICENSE). Use, modifique e compartilhe à vontade, mantendo o aviso de licença.
