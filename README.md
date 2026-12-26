![Conte como você trabalha. Receba uma empresa. Um "oi" chega ao CEO, que convoca contador, advogado, marketing, designer, PO e, em cada produto, um PM com front, back e dados.](docs/images/hero.png)

# Agent Orchestrator Installer

Pedir um trabalho para uma IA é fácil. Difícil é explicar, toda vez, como **você** trabalha: o que precisa de revisão, o que
ninguém pode tocar, quando parar e perguntar.

Este projeto pergunta uma vez. Ele entrevista você, desenha o organograma e instala, na pasta que você escolher, uma
empresa de agentes do [Claude Code](https://code.claude.com/docs) que já conhece as suas regras: um CEO que fala com você e
os agentes de cada área e produto que você precisar.

> *An interview-driven installer that sets up a company of Claude Code agents tailored to how you work. The docs are in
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

![Exemplos: "O merge é sempre comigo" vira APPROVAL_MERGE=ask; "a gente também usa branch docs/" vira um novo prefixo; "só o contador vê as finanças" vira uma área reservada; "toda sexta escrevo as novidades da semana" vira uma skill.](docs/images/respostas.png)

A entrevista passa pelo organograma, pela sua rotina, áreas, produtos, repositórios, MCPs, aprovações, tipos de branch, produção e pelo que "pronto"
significa para você. O que dá para descobrir sozinho, ele descobre e só pede confirmação.

Cada regra importante sai com um rótulo honesto:

- **Bloqueio:** a ação é barrada ou pede o seu ok antes de acontecer.
- **Verificação:** o `reviewer` confere em toda revisão.
- **Instrução:** orienta os agentes, mas nada impede tecnicamente.

## A empresa

![CEO decide e convoca, sem escrever código; PO e PM definem prioridade e escopo; front, back e dados escrevem só nos próprios repositórios; qualidade não altera o código; contador e advogado trabalham numa área reservada; marketing e designer, na própria área.](docs/images/equipe.png)

Você conversa só com o CEO. O quadro começa pequeno e cresce quando precisar: um produto só pode ter CEO, engenharia e
revisão; dois produtos que disputam o seu tempo pedem um PM para cada e um PO acima. Cada agente pode ter a própria
linguagem, os próprios repositórios e as próprias ferramentas, e papéis novos entram também.

A hierarquia diz a quem cada um recorre. Quem convoca é sempre o CEO, e tudo está escrito num arquivo só:

```json
{ "name": "front-loja", "role": "frontend", "product": "loja", "reportsTo": "pm-loja", "repos": ["loja-web"] }
```

Com isso, o guard sabe que o `front-loja` escreve só em `loja-web`, e que o contador não mexe em código. Os campos estão em
[`docs/company.md`](docs/company.md).

> Contador e advogado **preparam** o trabalho. Cálculo oficial, declaração, contrato e parecer continuam com um
> profissional habilitado.

## Reuniões

Quando uma decisão envolve mais de uma área, o CEO reúne quem precisa participar. Eles opinam, discordam entre si e
respondem uns aos outros; o CEO decide o que é dele, traz para você o que é seu e deixa uma ata em `meetings/`.

Num teste, "quero um cupom de 10%" virou uma reunião com PM, contador, designer e marketing. Voltou com o que mostrar na
tela, o que ficava de fora e duas perguntas: até quando vale e qual o desconto máximo por pedido.

## O caminho de um pedido

```mermaid
flowchart TD
    P(["Seu pedido"]) --> C["CEO<br/>define o tipo e quem participa"]
    C -->|"várias áreas"| M["reunião e ata"]
    M --> C
    C -->|"não sei a causa"| I["investigator"]
    I --> C
    C -->|"texto, conta, contrato"| A["agente da área"]
    A --> E(["Entrega para você"])
    C --> PM["PM<br/>plano e critérios"]
    PM --> D["front, back, dados<br/>worktree isolada"]
    D --> R{"reviewer"}
    R -->|"problema"| D
    R -->|"ok"| T{"tester<br/>se o tipo pedir"}
    T -->|"defeito"| D
    T -->|"ok"| OK{"Seu ok"}
    OK --> F(["PR, merge e deploy"])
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

Mais rigor e mais gente na reunião usam mais agentes por pedido, portanto mais tempo e mais do seu plano. Só gasta quem é
chamado.

## O que acontece com a sua pasta

- **Rascunho primeiro.** Tudo é montado em `drafts/`, fora do Git, e verificado antes de ser copiado.
- **Nada é sobrescrito em silêncio.** Se já houver arquivos diferentes, a instalação para e mostra a lista. Com o seu ok,
  os antigos vão para um backup.
- **Git do seu jeito:** sem Git, só local, com remoto privado ou num repositório que já existe.
- **O instalador não vai junto.** Para contratar, demitir ou mudar uma regra, volte aqui e diga o que quer.
- **Já usa uma versão com `lead` e `dev`?** Volte aqui também: ele migra a instalação e guarda a antiga num backup.

## Requisitos

- Claude Code 2.1.295 ou mais novo, `git`, `jq`, bash e ferramentas GNU (Linux ou WSL).
- `gh`, se o projeto usar GitHub. Sem GitHub, o CEO envia direto para a branch principal, com o seu ok.
- systemd, só para tarefas agendadas e acesso remoto.

## Bom saber

- **O guard não é um sandbox.** Ele reconhece padrões nos comandos e evita acidentes. Para o que é crítico, use também
  proteção de branch e credenciais com permissão mínima.
- **As reuniões usam um recurso experimental** do Claude Code, os *agent teams*. Eles não sobrevivem ao fechar a sessão: o
  que fica é a ata, e o CEO retoma por ela.
- **O projeto é novo.** Os bloqueios têm testes automáticos, e uma empresa fictícia foi instalada e usada de ponta a
  ponta, mas a entrevista ainda tem pouca estrada. Se algo sair estranho,
  [abra uma issue](https://github.com/jprtoledo/agent-orchestrator-installer/issues).

## Por dentro

| Caminho | O que é |
|---|---|
| [`AGENTS.md`](AGENTS.md) | como o instalador conduz a conversa |
| [`setup/guide.md`](setup/guide.md) | roteiro da entrevista |
| [`setup/apply.md`](setup/apply.md) | onde cada resposta entra |
| [`setup/company.example.json`](setup/company.example.json) | empresa de exemplo, com dois produtos |
| [`docs/company.md`](docs/company.md) | o arquivo que descreve a empresa |
| [`template/`](template) | a versão instalada: papéis, skills, hooks e scripts |
| [`bin/orchestrator.sh`](bin/orchestrator.sh) | cria o rascunho, verifica e instala |
| [`tests/run.sh`](tests/run.sh) | testes do instalador e do guard |
| [`docs/images/src/`](docs/images/src) | fontes das imagens deste README |

Em `template/`, `claude/`, `CLAUDE.tpl.md` e `gitignore` têm nome neutro para não valerem aqui. Na instalação, viram
`.claude/`, `CLAUDE.md` e `.gitignore`.

## Licença

[MIT](LICENSE). Use, modifique e compartilhe à vontade, mantendo o aviso de licença.
