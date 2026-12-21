---
name: local-testing
description: Sobe e derruba o ambiente local do projeto apontando para as worktrees de uma task e roda os testes de ponta a ponta. Usar para reproduzir bugs que cruzam serviços ou validar um fluxo completo.
---

# Ambiente local

É uma forma de testar, não uma etapa obrigatória. Nunca rode em `repos/`: use worktrees (skill `workspace`).

**Pré-requisitos:** {{LOCAL_PREREQUISITES}} Confira as portas antes (`ss -ltn`).

1. **Subir**, com os repositórios da task vindo das worktrees: {{LOCAL_UP}}
2. **Testar:** {{E2E_COMMAND}}
3. **Sempre derrubar o que você subiu:** {{LOCAL_DOWN}}
4. Registre o resultado em `tasks/<task>/task.md` (o `tester` devolve no relatório).
