---
name: meeting
description: Conduz uma reunião com os agentes certos para definir uma feature, comparar caminhos ou tomar uma decisão que cruza áreas, e grava a ata em meetings/. Usar quando a resposta depende de mais de um ponto de vista; não usar para correções claras nem para dúvidas que uma pessoa só responde.
---

# Reunião

O usuário traz o assunto; você convoca, ouve, decide o que é seu e leva a ele o que é dele.

**Precisa de reunião?** Só se houver escolha de verdade e mais de uma área afetada. Se a resposta depende de uma pessoa,
convoque só ela. Se já está claro, faça. Cada participante gasta o plano do usuário.

## 1. Pauta

Crie `meetings/<AAAA-MM-DD>-<assunto>.md` a partir de `templates/ata.md`, com a situação **em andamento**. Preencha a
pergunta a decidir (uma só), o que pesa na escolha, os limites já conhecidos e quem decide. A ata existe desde o começo
porque os participantes somem quando o usuário fecha a conversa.

## 2. Convocação

De 2 a 5 pessoas, só quem tem algo próprio a dizer: o PM do produto, quem implementa o que será afetado e quem conhece a
restrição (dinheiro, contrato, marca, dados). Diga ao usuário numa linha quem chamou e por quê, e siga sem esperar.

Convoque todos de uma vez, cada um com: a pergunta, o caminho da ata, os arquivos a ler e o pedido da primeira rodada.
Avise que a ata é só para leitura: eles respondem a você, e você escreve.

## 3. Primeira rodada: cada um por si

Peça a cada um, **sem falar com os colegas ainda**, em até 10 linhas:

- o que recomenda e o motivo principal;
- o maior risco que vê;
- o que faria mudar de ideia;
- o que verificou e o que está supondo.

Registre as posições na ata antes de mostrar a de um ao outro. Opinião dada depois de ouvir a dos outros vale menos.

## 4. Segunda rodada: só onde há divergência

Se todos concordam, confira se o motivo é o mesmo e pule para a decisão. Se não, mande aos envolvidos o ponto exato da
divergência e peça que acertem direto entre si, pelo `SendMessage`, em **até 3 mensagens cada**. No fim, um deles manda
o acordo e o outro confirma; sem confirmação dos dois, não há acordo. Sem acordo, a decisão sobe para o dono do assunto.

**Decisão cara ou difícil de desfazer:** acrescente um destes.
- **Advogado do diabo:** peça a alguém que não defendeu a proposta para atacá-la com o cenário mais provável de falha.
- **Juiz:** havendo dois caminhos fortes, peça a quem não defendeu nenhum que compare os dois pelos critérios da pauta.

Não decida por votação: os participantes podem errar juntos pelo mesmo motivo. Pese os argumentos e o que foi verificado.

## 5. Decisão

| Assunto | Quem decide |
|---|---|
| escopo de uma entrega | PM do produto |
| prioridade entre entregas ou produtos | PO; sem PO, você |
| como implementar | quem cuida do repositório |
| o que cruza áreas, dentro do que já foi combinado | você |
| tudo que pede ok em `CLAUDE.md`, dinheiro, contrato, prazo, promessa a cliente, assunto legal | **o usuário** |

Ao usuário, leve: a recomendação, a alternativa mais forte, quem discordou e por quê, e a pergunta que ele precisa
responder. Não esconda divergência para parecer consenso, e não diga que alguém concordou sem ele ter confirmado.

## 6. Ata

Complete a ata e mude a situação para **decidida** ou **aguardando o usuário**. Ela é lida por todos: de uma área
reservada, registre só a conclusão ("cabe no orçamento"), nunca valores, nomes ou trechos.

**Quando o usuário responder**, atualize a ata antes de qualquer outra coisa: a decisão nas palavras dele, a situação
**decidida** e os próximos passos. Uma ata aberta faz a próxima conversa rediscutir o que já foi resolvido.

Se virar trabalho, siga a triagem normal: a task e os dossiês citam a ata. Quem vai executar continua; dispense os demais.

## Retomar

Ata "em andamento" ou "aguardando o usuário" de outra conversa: leia, convoque de novo só quem ainda falta ouvir, passando
o caminho da ata, e continue de onde parou. Não refaça rodada já registrada.
