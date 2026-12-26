---
name: deploy
description: Como cada peça do projeto vai para produção. Usar depois do merge, conforme as aprovações do projeto.
---

# Deploy

Siga a tabela **Aprovações** de `CLAUDE.md`; quando pede ok, ele vale para um disparo só. Registre cada um em `tasks/<task>/task.md`.

**Ambientes:** {{ENVIRONMENTS}}

| Peça | Como sobe | Como conferir |
|---|---|---|
{{DEPLOY_TABLE}}

## Regras

- Ordem: a de dependência em `products/<produto>/PRODUCT.md`. Espere cada passo terminar com sucesso antes do próximo.
- Mudança de infraestrutura: mostre o plano (`add / change / destroy`) ao usuário e espere o ok, sempre. `destroy` inesperado: pare.
- Depois do deploy, confira em produção e comente no card.
- **Rollback:** {{ROLLBACK}}
- Erro de credencial: pare e avise o usuário. Não contorne.
- Deploy por comando local (sem GitHub Actions) precisa estar em `DEPLOY_COMMANDS` no `.claude/project.conf`.
