#!/usr/bin/env bash
# Build a configured orchestrator from template/ and install it in the user's folder.
#   orchestrator.sh new <slug>                         start drafts/<slug>/ from template/
#   orchestrator.sh load <slug> <installed folder>     start drafts/<slug>/ from an existing installation
#       (one made before company.json starts from template/, with the old files in drafts/<slug>/previous/)
#   orchestrator.sh check <slug>                       verify the draft (nothing is installed)
#   orchestrator.sh install <slug> <folder> [--git] [--overwrite]
#       --git        run git init if the folder is not in a repository yet (no commit, no remote)
#       --overwrite  replace existing files, keeping a copy in <folder>/.orchestrator-backup/<date>/
# In template/ and drafts/ some names are neutral, so they are not loaded here: claude/ becomes .claude/,
# CLAUDE.tpl.md becomes CLAUDE.md and gitignore becomes .gitignore.
set -euo pipefail
home="$(cd "$(dirname "$0")/.." && pwd -P)"
manifest="setup/manifest.txt"
tmp=""
trap '[ -z "$tmp" ] || rm -rf "$tmp"' EXIT

die() { echo "erro: $*" >&2; exit 1; }
usage() { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

draft_of() {
  [[ "${1:-}" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "nome curto inválido '${1:-}' (minúsculas, números e hífen)"
  draft="$home/drafts/$1"
}

# Neutral path -> installed path, and back.
to_real() { case "$1" in claude/*) echo ".$1" ;; CLAUDE.tpl.md) echo CLAUDE.md ;; gitignore) echo .gitignore ;; *) echo "$1" ;; esac; }
to_neutral() { case "$1" in .claude/*) echo "${1#.}" ;; CLAUDE.md) echo CLAUDE.tpl.md ;; .gitignore) echo gitignore ;; *) echo "$1" ;; esac; }

# Write the draft with its installed names, the generated agents and the manifest, in $tmp.
build() {
  tmp="$(mktemp -d)"
  local f real p
  # Every product needs its PRODUCT.md: start the missing ones in the draft, to be filled in.
  while IFS= read -r p; do
    [[ "$p" =~ ^[a-z0-9-]+$ ]] || continue
    f="$draft/products/$p/PRODUCT.md"
    [ -e "$f" ] || { mkdir -p "${f%/*}"; sed "s/{{PRODUCT}}/$p/g" "$draft/setup/product.tpl.md" >"$f"; echo "criado no rascunho: products/$p/PRODUCT.md"; }
  done < <(jq -r '.products // {} | keys[]' "$draft/claude/company.json" 2>/dev/null)
  while IFS= read -r f; do
    [ "$f" = "$manifest" ] && continue
    case "$f" in previous/*) continue ;; esac   # old files kept only to be read during a migration
    real="$(to_real "$f")"
    mkdir -p "$tmp/$(dirname "$real")"
    cp -p "$draft/$f" "$tmp/$real"
  done < <(cd "$draft" && find . -type f | sed 's|^\./||')
  mkdir -p "$tmp/setup"
  "$home/bin/generate.sh" "$tmp" || die "os agentes não foram gerados: corrija claude/company.json ou setup/roles/ no rascunho"
  local list; list="$(cd "$tmp" && find . -type f | sed 's|^\./||' | sort)"
  printf '%s\n' "$list" >"$tmp/$manifest"
}

cmd_new() {
  draft_of "${1:-}"
  [ ! -e "$draft" ] || die "drafts/$1 já existe: retome por drafts/$1/setup/answers.md"
  mkdir -p "$home/drafts"
  cp -r "$home/template" "$draft"
  sed -i "s/^PROJECT_SLUG=.*/PROJECT_SLUG=\"$1\"/" "$draft/claude/project.conf"
  echo "rascunho criado em drafts/$1"
}

# An installation with the previous team (lead, dev, ...): start from the current template, carry over what still
# applies and keep the rest in previous/ for the interviewer to translate.
migrate() {
  local src="$2" f to
  mkdir -p "$home/drafts"
  cp -r "$home/template" "$draft"
  while IFS= read -r f; do
    [ -f "$src/$f" ] || continue
    to="$draft/previous/$f"
    case "$f" in
      .claude/project.conf|setup/answers.md|ops/jobs/*) to="$draft/$(to_neutral "$f")" ;;
      .claude/skills/*) [ -e "$home/template/$(to_neutral "$f")" ] || to="$draft/$(to_neutral "$f")" ;;
    esac
    mkdir -p "$(dirname "$to")"
    cp -p "$src/$f" "$to"
  done < <({ cat "$src/$manifest"; cd "$src" && find .claude/agents .claude/skills .claude/hooks ops -type f 2>/dev/null; } | sort -u | grep -vxF "$manifest")
  echo "'$src' usa a equipe anterior (lead, dev). Rascunho novo em drafts/$1, com os arquivos antigos em drafts/$1/previous"
  echo "siga 'Migrar uma instalação antiga' em setup/apply.md"
}

cmd_load() {
  draft_of "${1:-}"
  local src="${2:-}" f to
  [ -f "$src/$manifest" ] || die "'$src' não tem uma instalação feita por aqui ($manifest não existe)"
  [ ! -e "$draft" ] || die "drafts/$1 já existe: retome esse rascunho ou use outro nome"
  src="$(cd "$src" && pwd -P)"
  [ -f "$src/.claude/company.json" ] || { migrate "$1" "$src"; return; }
  # Installed files that still exist, plus roles, skills, hooks and jobs created since. Agents are generated again.
  while IFS= read -r f; do
    [ -f "$src/$f" ] || continue
    case "$f" in .claude/agents/*) continue ;; esac
    to="$draft/$(to_neutral "$f")"
    mkdir -p "$(dirname "$to")"
    cp -p "$src/$f" "$to"
  done < <({ cat "$src/$manifest"; cd "$src" && find .claude/skills .claude/hooks setup/roles ops -type f 2>/dev/null; } | sort -u)
  echo "configuração de $src carregada em drafts/$1"
}

cmd_check() {
  draft_of "${1:-}"
  [ -d "$draft" ] || die "drafts/$1 não existe"
  build
  "$tmp/ops/check.sh"
}

cmd_install() {
  local slug="${1:-}" target="${2:-}" git=false overwrite=false o
  draft_of "$slug"
  [ -d "$draft" ] || die "drafts/$slug não existe"
  [ -n "$target" ] || usage
  shift 2
  for o in "$@"; do
    case "$o" in --git) git=true ;; --overwrite) overwrite=true ;; *) die "opção desconhecida: $o" ;; esac
  done
  case "$target" in "~") target="$HOME" ;; "~/"*) target="$HOME/${target#"~/"}" ;; /*) ;; *) die "use o caminho completo da pasta" ;; esac
  target="$(realpath -m "$target")"
  [ "$target" != / ] && [ "$target" != "$(realpath -m "$HOME")" ] || die "escolha uma pasta própria para o projeto, não $target"
  case "$target/" in "$home"/*) die "a pasta não pode ficar dentro do instalador" ;; esac
  case "$home/" in "$target"/*) die "a pasta não pode conter o instalador" ;; esac
  [ ! -e "$target" ] || [ -d "$target" ] || die "$target existe e não é uma pasta"

  build
  "$tmp/ops/check.sh" || die "o rascunho não passou na verificação; nada foi instalado"

  # Existing files with different content, and files from the previous installation that are gone now.
  local f conflicts=() stale=()
  while IFS= read -r f; do
    [ -e "$target/$f" ] || [ -L "$target/$f" ] || continue
    cmp -s "$tmp/$f" "$target/$f" || conflicts+=("$f")
  done <"$tmp/$manifest"
  if [ -f "$target/$manifest" ]; then
    while IFS= read -r f; do
      case "/$f/" in *"/../"*|"//"*) continue ;; esac
      [ -f "$target/$f" ] && ! grep -Fxq -- "$f" "$tmp/$manifest" && stale+=("$f")
    done <"$target/$manifest"
  fi
  if [ $((${#conflicts[@]} + ${#stale[@]})) -gt 0 ]; then
    [ ${#conflicts[@]} -eq 0 ] || { echo "já existem com outro conteúdo:"; printf '  %s\n' "${conflicts[@]}"; }
    [ ${#stale[@]} -eq 0 ] || { echo "saem nesta versão:"; printf '  %s\n' "${stale[@]}"; }
    $overwrite || die "nada foi instalado. Junte o conteúdo no rascunho e, com ok do usuário, use --overwrite"
    local backup; backup=".orchestrator-backup/$(date +%Y-%m-%d-%H%M%S)"
    for f in "${conflicts[@]}" "${stale[@]}"; do
      mkdir -p "$target/$backup/$(dirname "$f")"
      mv "$target/$f" "$target/$backup/$f"
    done
    echo "cópia dos arquivos anteriores em $target/$backup"
  fi

  mkdir -p "$target"
  while IFS= read -r f; do
    mkdir -p "$target/$(dirname "$f")"
    cp -p "$tmp/$f" "$target/$f"
  done <"$tmp/$manifest"
  cp "$tmp/$manifest" "$target/$manifest"
  if $git && ! git -C "$target" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$target" init -q -b main
    echo "repositório Git iniciado, sem commit"
  fi
  echo "instalado em $target"
}

sub="${1:-}"; shift || true
case "$sub" in
  new) cmd_new "$@" ;;
  load) cmd_load "$@" ;;
  check) cmd_check "$@" ;;
  install) cmd_install "$@" ;;
  *) usage ;;
esac
