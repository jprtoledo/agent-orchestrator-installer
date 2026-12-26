---
name: pr
description: Abre os PRs de uma task, acompanha o CI e faz o merge conforme as aprovações do projeto. Usar quando a engenharia entregar com push feito e a revisão (se o tipo exigir) estiver resolvida.
---

# PR, CI e merge

## Abrir

Um PR por repositório, contra a branch padrão, a partir do rascunho de quem implementou. Corpo em `tasks/<task>/pr-<repo>.md`:

```bash
gh pr create -R {{GITHUB_ORG}}/<repo> --base <branch padrão> --head <prefixo>/<slug> \
  --title "[<chave>] <resumo>" --body-file tasks/<task>/pr-<repo>.md
```

- Sem card: título `[<prefixo>] <resumo>`.
- Achados não bloqueantes da revisão vão numa seção do corpo do PR.
- Confira a conta com `gh auth status` (deve ser `{{GITHUB_ACCOUNT}}`).
- Depois: registre o PR em `tasks/<task>/task.md`, anexe o link ao card e comente (skill `card`).

## Acompanhar o CI

```bash
gh pr checks -R {{GITHUB_ORG}}/<repo> <n>
gh run view -R {{GITHUB_ORG}}/<repo> <run-id> --log-failed
```

Para esperar sem bloquear a conversa, rode `gh pr checks --watch` em segundo plano. Falha no CI: leia o log e devolva
a quem implementou, com o trecho relevante. Repositório sem CI: diga isso ao usuário antes do merge.

## Merge

- **Só depois que o CI passou**, com ok do usuário se a tabela Aprovações de `CLAUDE.md` pedir.
- Vários repositórios: na ordem de dependência de `products/<produto>/PRODUCT.md`, um de cada vez, conferindo que o anterior entrou.
- Método: `gh pr merge -R {{GITHUB_ORG}}/<repo> <n> {{MERGE_FLAG}}`, depois `git -C repos/<repo> pull --ff-only`.
- Se o merge publica algo sozinho (pacote, bundle), confira o run antes do próximo repositório.

## Sem pull request

Só quando `MERGE_MODE="push"` em `.claude/project.conf`. No lugar de abrir PR, depois da revisão e dos testes:

1. Quem implementou atualiza a branch: `git -C <worktree> fetch origin`, `rebase origin/<branch padrão>` se ela andou, e
   roda as verificações de novo. Conflito que muda comportamento volta para a revisão.
2. Mostre ao usuário o que muda, em linguagem comum, e o resultado dos testes. Peça o ok se a tabela Aprovações pedir.
3. Entregue você mesmo, um repositório por vez, na ordem de dependência, exatamente assim:
   `git -C worktrees/<task>/<repo> push origin HEAD:<branch padrão>`. Qualquer outro formato é bloqueado.
4. Recusado porque a branch andou: volte ao passo 1. Nunca `--force`.
5. Confira com `git -C repos/<repo> pull --ff-only` e registre o commit em `tasks/<task>/task.md`.
