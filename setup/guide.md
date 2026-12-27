# Roteiro da entrevista

Guia, não formulário: pule o que já foi respondido ou não se aplica, e aprofunde o que for importante para o usuário.
**(E)** marca o essencial do caminho rápido.

## 1. Pessoa e empresa (E)

- O que a empresa faz, para quem, e em que fase está (ideia, em construção, com clientes)?
- Qual o papel do usuário? Trabalha sozinho ou em equipe? Quem mais decide, aprova ou é afetado?
- Quanto ele quer acompanhar: detalhes ou só decisões e resultados? Idioma e tom.
- Já existe `CLAUDE.md`, `AGENTS.md`, guia de marca ou documentação de processo para aproveitar?

## 1b. Onde instalar (E)

- Em qual pasta? Sugira uma nova, só da empresa, ao lado do código: os repositórios são clonados dentro dela, em
  `repos/`. Não recomende instalar dentro de um repositório de código, porque a configuração se mistura com ele.
- A pasta já existe? Olhe o que há nela e combine o que manter.
- Versionar a configuração com Git?
  - **sem Git:** funciona igual; sem histórico nem cópia fora da máquina;
  - **Git local:** histórico de mudanças (recomendado para uso pessoal);
  - **Git com remoto privado:** também cópia e uso em outra máquina ou equipe. Qual conta ou organização, e que nome?
  - **repositório que já existe:** qual?
- Commit inicial: o usuário faz ou o instalador? Mudanças futuras na configuração vão direto ou por PR?

## 2. Organograma (E)

O usuário conversa só com o **CEO**, que decide o dia a dia e convoca quem precisa. Os demais são contratados conforme a
necessidade. Pergunte:

- Quais são os **produtos**? Cada um tem usuários, código e prioridades próprios? Duas partes do mesmo produto não são
  dois produtos.
- Para cada produto: que tipo de trabalho existe (tela, API, dados) e quem faz o quê? Se um repositório reúne tudo, em que
  pastas fica cada parte?
- Fora do código, o que a empresa precisa: finanças, contratos, divulgação, design? O que ele faz hoje sozinho, a
  contragosto ou não faz?

Proponha o **menor quadro que atende** e mostre como árvore, com uma linha do que cada um faz. Ponto de partida:

| Situação | Quadro |
|---|---|
| um produto, uma pessoa | `ceo`, engenharia, `reviewer` |
| um produto com escopo em disputa | mais um `pm` |
| dois ou mais produtos | um `pm` e uma engenharia por produto |
| dois ou mais PMs disputando prioridade | mais um `po` |
| bugs difíceis ou produto em produção | mais `investigator` e `tester` |
| cobra, paga imposto ou tem orçamento | mais um `contador` |
| assina contrato, trata dado pessoal, publica termos | mais um `advogado` |
| precisa ser encontrado e entendido | mais um `marketing` |
| cria telas novas com frequência | mais um `designer` |

- Papel novo só se tiver ferramentas, permissões ou conhecimento próprios. Senão, uma skill ou uma nota basta. Contratar
  depois é fácil: basta voltar ao instalador.
- Só gasta quem é chamado, mas cada participante de uma reunião consome o plano separadamente. Diga isso.
- Deixe claro: a hierarquia diz **a quem cada um recorre**. Quem convoca é sempre o CEO.
- Nomes: `<papel>-<produto>` (`front-loja`), ou o que o usuário preferir. Mostre o quadro final e peça confirmação.

## 3. Produtos e repositórios (E)

Para cada produto:

- O que faz, para quem, e o que o diferencia dos outros?
- Quais repositórios, onde ficam, qual a conta do GitHub? O que cada um faz e qual depende de qual?
- O Git desta máquina tem nome e e-mail (`git config user.name`)? Sem isso nenhum commit funciona; quem configura é ele.
- Descubra nos arquivos: linguagem, comandos de lint, teste e build, CI, branch padrão. Repositórios de linguagens
  diferentes têm agentes com notas próprias.
- Como uma mudança pronta chega à branch principal: PR no GitHub ou, sem GitHub, envio direto com o ok dele?
- Há áreas frágeis ou proibidas de mexer? Código de terceiros ou gerado?
- Que regras valem só neste produto?

Sem código: confirme e siga; `apply.md` diz o que remover.

## 4. Áreas da empresa (E, só as contratadas)

- **Finanças:** país, tipo de empresa e regime de imposto, moeda, dia de fechamento, onde estão os dados, quem é o contador
  de verdade. Banco ou planilha: só leitura. Pagamento nunca é do agente.
- **Jurídico:** país, com quem a empresa contrata, que dados pessoais trata, quais documentos já existem, quem é o advogado
  de verdade.
- **Marketing:** público, canais, tom, o que nunca dizer, guia de marca. Publicar é do usuário ou pede ok a cada envio?
- **Design:** sistema de design existente, referências, restrições de marca, nível de acessibilidade.

Para contador e advogado, diga com clareza: eles **preparam**; cálculo oficial, declaração, contrato e parecer precisam de
um profissional habilitado.

- Que informação é **reservada**, e quem pode ver? Padrão: finanças e jurídico só para o dono da área e o CEO. Explique o
  limite: pelas ferramentas de arquivo o acesso é barrado; pelo terminal, o bloqueio é por padrão de texto e pode ser
  contornado. Se o vazamento for grave, recomende uma instalação separada só para aquela área.
- A pasta reservada entra no Git? Padrão: **não**. Combine então onde fica a cópia de segurança.

## 5. Fluxos de trabalho (E)

- Como é uma semana típica? O que ele faz repetidamente, inclusive fora do código: atendimento, relatórios, publicação,
  reuniões, revisão, financeiro?
- Para cada fluxo que valha automatizar: o que dispara, passos, ferramentas, resultado esperado, quem recebe, o que
  costuma dar errado.
- O que ele mais quer parar de fazer? O que não quer delegar de jeito nenhum?
- Algum deveria rodar sozinho, por horário? Tarefa agendada roda com **um agente só**, sem reunião. Qual?

## 6. Ferramentas e MCPs (E)

- Liste os MCPs já configurados (`claude mcp list`) e mostre. Quais a empresa usa? Falta algum?
- Nenhum agente recebe MCP sem você liberar. Para cada um: para quê, **quais agentes**, o servidor inteiro ou só algumas
  ferramentas, e quais ações pedem ok (enviar mensagem, apagar, publicar, gastar dinheiro).
- Onde ficam cards e documentação? Estados e labels reais. Ou nenhum: `tasks/` basta.
- CLIs e serviços fora de MCP (nuvem, banco, hospedagem). Existe acesso somente leitura?

## 7. Regras invioláveis (E)

- O que **nunca** pode acontecer? Que erro já causou problema ou causaria um grave?
- Instruções a seguir à risca: segurança, dados pessoais, contrato, marca, legislação, arquitetura.
- Para cada uma: vale sempre ou tem exceção? Quem autoriza a exceção?
- Classifique com o usuário:
  - **bloqueio técnico:** dá para reconhecer num comando, caminho ou ferramenta;
  - **verificação:** o `reviewer` confere em toda revisão;
  - **instrução:** orienta, mas nada impede.
  Se ele exigir garantia e só houver instrução, diga isso com clareza.

## 8. Rigor (E)

Apresente os três níveis, recomende um pela fase do projeto e deixe ajustar item a item:

| | Leve | Equilibrado | Rigoroso |
|---|---|---|---|
| Bom para | protótipo, projeto pessoal | produto em uso, equipe pequena | clientes, dinheiro ou dados sensíveis |
| Revisão | só mudanças grandes | todas, menos emergência | todas; emergência é revisada depois |
| Testes pelo `tester` | sob demanda | mudanças grandes | médias e grandes; bug exige teste que o reproduz |
| Plano aprovado antes de codar | nunca | mudanças grandes | tudo, menos emergência |
| Abrir PR | sozinho | sozinho | pede ok |
| Merge | sozinho, com CI verde | pede ok | pede ok |
| Deploy | pede ok | pede ok | pede ok, com plano de rollback |

Mais rigor significa mais agentes por task, portanto mais tempo e mais uso do plano.

## 9. Aprovações e autonomia (E)

- Para PR, merge e deploy: sozinho (`auto`), pede ok (`ask`) ou proibido para os agentes (`deny`)?
- Outras ações que pedem ok: criar ou alterar card, instalar dependência, mudar banco, mensagem para fora, gasto,
  publicação.
- Quanto quer ser interrompido por permissões do Claude Code? Padrão: **modo automático**, que já vem ligado no terminal: o
  Claude Code avalia os comandos comuns sozinho, e o que está na lista acima **continua parando e perguntando**, porque
  quem pergunta é o guard. No modo manual (Shift+Tab), cada comando novo pergunta: uma funcionalidade pequena passou de 40
  perguntas num teste.
- Quando ele demorar a responder: esperar, seguir com o que não depende dele ou assumir o padrão?
- O que fazer em emergência? O que pode ser pulado?

## 10. Tipos de trabalho e branches

- Mostre o padrão: `hotfix`, `fix`, `change`, `feature`. Quer manter, renomear, juntar ou criar outros
  (`docs`, `chore`, `experiment`)? A equipe já usa uma convenção?
- Para cada tipo: quando usar, quanto de card, revisão e testes.
- Formato: `<prefixo>/<slug>`. A chave do card pode ir no slug (`feature/ABC-12-export`).
- Padrão de commit, título de PR, método de merge, branches protegidas.

## 11. Produção e ambiente local

- Por produto: ambientes, como cada peça vai ao ar, como conferir, como voltar atrás.
- Horários proibidos para deploy?
- Como subir, testar de ponta a ponta e derrubar o ambiente local?

## 12. Qualidade e memória

- O que significa "pronto" para ele? O que o faria devolver um trabalho?
- Um exemplo de entrega boa e um de ruim, se tiver.
- O que os agentes devem lembrar entre conversas, e o que nunca devem guardar?
- Como quer saber do andamento: por etapa, só no fim ou só quando precisar decidir?

## 13. Acesso e rotina

- Quer usar pelo celular ou pelo claude.ai (`ops/service.sh remote-control`)?
- Confirme horários dos fluxos agendados e onde ler o resultado (`reports/`).

## Para encerrar

- "O que eu não perguntei e deveria saber?"
- "Me dê 2 ou 3 pedidos que você faria amanhã." Eles alimentam o ensaio.
