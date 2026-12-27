# {{PROJECT_NAME}}

{{PROJECT_DESCRIPTION}}

Abra o `claude` nesta pasta e converse: quem atende é o `ceo`, que faz a triagem, convoca os outros agentes e chama
você quando a decisão for sua.

| O quê | Onde |
|---|---|
| Regras, tipos de trabalho, aprovações, fluxos | `CLAUDE.md` |
| O que é bloqueado ou pede ok de fato | `.claude/project.conf` e `.claude/settings.json` |
| Quem existe, de quem é cada área e o que pode | `.claude/company.json` |
| Agentes (gerados, não edite) e skills | `.claude/agents/`, `.claude/skills/` |
| Jobs agendados e acesso remoto | `ops/jobs/`, ativados com `ops/service.sh` |
| Respostas dadas na instalação | `setup/answers.md` |

Depois de mudar algo, rode `ops/check.sh`: ele confere se a configuração está completa e coerente. Para um ajuste guiado,
use o projeto instalador.

O guard aplica os limites por reconhecimento de padrão nos comandos: evita acidentes, mas não é um sandbox. Mantenha
também a proteção de branch no GitHub e credenciais com permissão mínima.
