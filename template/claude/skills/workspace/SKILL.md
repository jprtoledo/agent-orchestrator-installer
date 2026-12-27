---
name: workspace
description: Cria, consulta e remove as worktrees de uma task (worktrees/<prefixo>-<slug>/<repo>) e prepara tasks/<task>/. Usar sempre que uma task precisar de código, ao adicionar um repositório a ela e ao encerrá-la.
---

# Workspace de uma task

Toda alteração de código acontece numa worktree criada por este script. Ninguém usa `git worktree` direto (o guard
bloqueia).

```bash
S=.claude/skills/workspace/scripts/workspace.sh   # a partir da raiz da empresa
"$S" add <prefixo> <slug> <repo>...   # cria as worktrees e tasks/<task>/task.md
"$S" status [<task>]                  # branch, alterações e push de cada worktree
"$S" list                             # tasks com worktrees
"$S" remove <task> [--force]          # remove; recusa trabalho não publicado
```

- **Prefixo:** um dos tipos da tabela em `CLAUDE.md`. **Slug:** curto, em inglês,
  letras, números e hífen (`login-loop`, `ABC-12-export`). A task se chama `<prefixo>-<slug>`.
- `add` busca a branch padrão do remoto, recusa se a branch já existir (local ou remota) ou se o clone em `repos/`
  tiver alterações, e cria a branch **sem upstream** (o primeiro push usa `push -u origin HEAD`).
- Adicionar um repositório a uma task existente: rode `add` de novo com o mesmo prefixo e slug.
- Erro de "alterações locais" em `repos/<repo>`: pare e avise o usuário. Não limpe o clone.
- `remove --force` só com ok explícito do usuário: descarta o que não foi publicado. A branch continua no repositório.

## Depois de criar

Com PM no produto, o `task.md` pode já existir (o script o preserva) e os dossiês são dele: passe a ele o caminho das
worktrees. Sem PM, faça você:

1. Preencha `tasks/<task>/task.md` (tipo, card, objetivo, repositórios, critérios).
2. Para cada repositório, escreva `tasks/<task>/dossie-<repo>.md` a partir de `templates/dossie.md`, com o caminho
   absoluto da worktree e só o contexto necessário.
3. Delegue ao agente que cuida do repositório, passando o caminho do dossiê.
