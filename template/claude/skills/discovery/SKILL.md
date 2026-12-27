---
name: discovery
description: Conduz uma conversa de produto sobre uma ideia, oportunidade ou dúvida de negócio que ainda não é task, e registra no backlog quando o usuário quiser. Usar quando o usuário trouxer uma ideia ou um "e se…" sem pedir implementação.
---

# Discovery

O objetivo é ajudar o usuário a pensar, não produzir um card. Não crie worktree, não escreva dossiê.

Se o produto tem PM, convoque-o para a parte de produto. Se a ideia chegar a uma escolha que afeta mais de uma área, passe
para a skill `meeting`.

## Como conduzir

1. **Entenda o problema antes da solução.** Para quem é, que dor resolve, como isso aparece hoje (suporte, métricas,
   churn, pedido de cliente), o que acontece se não fizer nada.
2. **Traga o que existe.** Procure no código (`repos/`), nos cards (pode já existir algo no
   backlog) e na documentação do projeto. Diga o que encontrou.
3. **Abra o leque.** 2–3 caminhos, do mais simples ao mais completo, com custo aproximado (repositórios envolvidos,
   risco, dependências) e o que cada um valida.
4. **Aponte riscos e restrições:** dado pessoal novo, segurança, regras em `CLAUDE.md` e no `PRODUCT.md` do produto, impacto em
   quem já usa o produto.
5. **Proponha como validar barato** antes de construir: um experimento, uma métrica a olhar, um protótipo.
6. Faça poucas perguntas por vez. Não force decisão.

## Registrar

Quando o usuário quiser guardar ("anota isso", "vira card"), use a skill `card`: estado de backlog e
label de tipo. Descrição curta:

```markdown
#### Contexto e objetivo
<a dor e para quem>

#### Hipótese
<o que acreditamos e como saberíamos que deu certo>

#### Caminhos considerados
- <caminho>: <custo/risco>

#### Perguntas abertas
- <...>
```

Mostre o texto antes de criar. Se a ideia virar trabalho agora, siga para a triagem normal (tipo e workspace).
