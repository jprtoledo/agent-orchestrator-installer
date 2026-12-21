# Roteiro da entrevista

Guia, não formulário: pule o que já foi respondido ou não se aplica, e aprofunde o que for importante para o usuário.
**(E)** marca o essencial do caminho rápido.

## 1. Pessoa e projeto (E)

- O que é o projeto, para quem, em que fase está (ideia, em construção, em produção com clientes)?
- Qual o papel do usuário? Trabalha sozinho ou em equipe? Quem mais revisa, aprova ou é afetado?
- Quanto ele quer acompanhar: detalhes técnicos ou só decisões e resultados? Idioma e tom.
- Já existe `CLAUDE.md`, `AGENTS.md`, guia de contribuição ou documentação de processo para aproveitar?

## 1b. Onde instalar (E)

- Em qual pasta? Sugira uma nova, só do orquestrador, ao lado do código: os repositórios são clonados dentro dela, em
  `repos/`. Não recomende instalar dentro de um repositório de código, porque a configuração se mistura com ele.
- A pasta já existe? Olhe o que há nela e combine o que manter.
- Versionar a configuração com Git?
  - **sem Git:** funciona igual; sem histórico nem cópia fora da máquina;
  - **Git local:** histórico de mudanças (recomendado para uso pessoal);
  - **Git com remoto privado:** também cópia e uso em outra máquina ou equipe. Qual conta ou organização, e que nome?
  - **repositório que já existe:** qual?
- Commit inicial: o usuário faz ou o instalador? Mudanças futuras na configuração vão direto ou por PR?

## 2. Fluxos de trabalho (E)

- Como é uma semana típica? O que ele faz repetidamente, inclusive fora do código: atendimento, relatórios, publicação,
  reuniões, revisão, financeiro?
- Para cada fluxo que valha automatizar: o que dispara, passos, ferramentas, resultado esperado, quem recebe, o que
  costuma dar errado.
- O que ele mais quer parar de fazer? O que não quer delegar de jeito nenhum?
- Algum deveria rodar sozinho, por horário?

## 3. Repositórios (E)

- Quais são, onde ficam, qual a conta do GitHub? O que cada um faz e qual depende de qual?
- Descubra nos arquivos: linguagem, comandos de lint, teste e build, CI, branch padrão.
- Há áreas frágeis ou proibidas de mexer? Código de terceiros ou gerado?
- Sem código no projeto: confirme e siga; `apply.md` diz o que remover.

## 4. Ferramentas e MCPs (E)

- Liste os MCPs já configurados (`claude mcp list`) e mostre. Quais ele usa neste projeto? Falta algum?
- Para cada um: para quê, quais agentes podem usar, só leitura ou também escrita, e quais ações pedem ok (enviar
  mensagem, apagar, publicar, gastar dinheiro).
- Onde ficam cards e documentação? Estados e labels reais. Ou nenhum: `tasks/` basta.
- CLIs e serviços fora de MCP (nuvem, banco, hospedagem). Existe acesso somente leitura?

## 5. Regras invioláveis (E)

- O que **nunca** pode acontecer? Que erro já causou problema ou causaria um grave?
- Instruções a seguir à risca: segurança, dados pessoais, contrato, marca, legislação, arquitetura.
- Para cada uma: vale sempre ou tem exceção? Quem autoriza a exceção?
- Classifique com o usuário:
  - **bloqueio técnico:** dá para reconhecer num comando, caminho ou ferramenta;
  - **verificação:** o `reviewer` confere em toda revisão;
  - **instrução:** orienta, mas nada impede.
  Se ele exigir garantia e só houver instrução, diga isso com clareza.

## 6. Rigor (E)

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

## 7. Aprovações e autonomia (E)

- Para PR, merge e deploy: sozinho (`auto`), pede ok (`ask`) ou proibido para os agentes (`deny`)?
- Outras ações que pedem ok: criar ou alterar card, instalar dependência, mudar banco, mensagem para fora, gasto.
- Quando ele demorar a responder: esperar, seguir com o que não depende dele ou assumir o padrão?
- O que fazer em emergência? O que pode ser pulado?

## 8. Tipos de trabalho e branches

- Mostre o padrão: `hotfix`, `fix`, `change`, `feature`. Quer manter, renomear, juntar ou criar outros
  (`docs`, `chore`, `experiment`)? A equipe já usa uma convenção?
- Para cada tipo: quando usar, quanto de card, revisão e testes.
- Formato: `<prefixo>/<slug>`. A chave do card pode ir no slug (`feature/ABC-12-export`).
- Padrão de commit, título de PR, método de merge, branches protegidas.

## 9. Equipe de agentes

- Apresente `lead`, `dev`, `reviewer`, `tester` e `investigator`. Algum não faz sentido?
- Os fluxos da etapa 2 pedem um papel novo (escritor, designer, analista, suporte)? Crie só se tiver ferramentas,
  permissões ou conhecimento próprios; senão, uma skill basta.
- Custo e qualidade: manter os modelos recomendados ou economizar em algum papel?

## 10. Produção e ambiente local

- Ambientes. Como cada peça vai ao ar, como conferir, como voltar atrás.
- Horários proibidos para deploy?
- Como subir, testar de ponta a ponta e derrubar o ambiente local?

## 11. Qualidade e memória

- O que significa "pronto" para ele? O que o faria devolver um trabalho?
- Um exemplo de entrega boa e um de ruim, se tiver.
- O que os agentes devem lembrar entre conversas, e o que nunca devem guardar?
- Como quer saber do andamento: por etapa, só no fim ou só quando precisar decidir?

## 12. Acesso e rotina

- Quer usar pelo celular ou pelo claude.ai (`ops/service.sh remote-control`)?
- Confirme horários dos fluxos agendados e onde ler o resultado (`reports/`).

## Para encerrar

- "O que eu não perguntei e deveria saber?"
- "Me dê 2 ou 3 pedidos que você faria amanhã." Eles alimentam o ensaio.
