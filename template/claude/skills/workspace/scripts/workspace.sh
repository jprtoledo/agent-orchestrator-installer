#!/usr/bin/env bash
# Manage task worktrees: worktrees/<prefix>-<slug>/<repo> on branch <prefix>/<slug>, created from the remote default branch.
#   workspace.sh add <prefix> <slug> <repo>...   create (or extend) a task's worktrees
#   workspace.sh status [<task>]                 branch, dirty state and push state of each worktree
#   workspace.sh list                            tasks that have worktrees
#   workspace.sh remove <task> [--force]         remove a task's worktrees (refuses unpublished work)
set -euo pipefail

root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../../../.." && pwd)}"
repos="$root/repos"
wts="$root/worktrees"
tasks="$root/tasks"
template="$root/.claude/skills/workspace/templates/task.md"
BRANCH_PREFIXES=""
[ -f "$root/.claude/project.conf" ] && . "$root/.claude/project.conf"
prefixes="$BRANCH_PREFIXES"

die() { echo "erro: $*" >&2; exit 1; }

# Default branch of a clone or worktree (origin/HEAD, or main).
base_of() { git -C "$1" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main; }

valid_prefix() { for p in $prefixes; do [ "$1" = "$p" ] && return 0; done; return 1; }

cmd_add() {
  [ $# -ge 3 ] || die "uso: add <prefixo> <slug> <repo>..."
  local prefix="$1" slug="$2"; shift 2
  valid_prefix "$prefix" || die "prefixo inválido '$prefix' (use: $prefixes)"
  [[ "$slug" =~ ^[A-Za-z0-9][A-Za-z0-9-]{1,60}$ ]] || die "slug inválido '$slug' (letras, números e hífen)"
  local task="$prefix-$slug" branch="$prefix/$slug"
  local dir="$wts/$task"

  # Validate every repo before touching anything.
  local repo
  for repo in "$@"; do
    [ -d "$repos/$repo/.git" ] || die "repositório '$repo' não existe em repos/"
    [ -z "$(git -C "$repos/$repo" status --porcelain)" ] || die "repos/$repo tem alterações locais: avise o usuário, não limpe"
  done

  mkdir -p "$dir" "$tasks/$task"
  for repo in "$@"; do
    local target="$dir/$repo"
    if [ -e "$target" ]; then
      echo "= $repo: já existe em worktrees/$task/$repo ($(git -C "$target" branch --show-current))"
      continue
    fi
    git -C "$repos/$repo" fetch --quiet origin
    local base; base="$(base_of "$repos/$repo")"
    if git -C "$repos/$repo" show-ref --verify --quiet "refs/heads/$branch"; then
      die "branch '$branch' já existe localmente em repos/$repo"
    fi
    if [ -n "$(git -C "$repos/$repo" ls-remote --heads origin "$branch")" ]; then
      die "branch '$branch' já existe no remoto de $repo"
    fi
    git -C "$repos/$repo" worktree add --quiet --no-track -b "$branch" "$target" "$base"
    echo "+ $repo: worktrees/$task/$repo em $branch (de $base $(git -C "$target" rev-parse --short HEAD))"
  done

  if [ ! -f "$tasks/$task/task.md" ]; then
    sed -e "s|<prefixo>/<slug>|$branch|g" -e "s|<prefixo>-<slug>|$task|g" "$template" >"$tasks/$task/task.md"
    echo "+ tasks/$task/task.md criado"
  fi
}

status_one() {
  local wt="$1" rel="${1#"$root"/}"
  local branch dirty push
  branch="$(git -C "$wt" branch --show-current)"
  dirty="limpa"; [ -n "$(git -C "$wt" status --porcelain)" ] && dirty="ALTERAÇÕES NÃO COMMITADAS"
  if git -C "$wt" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
    local ahead; ahead="$(git -C "$wt" rev-list --count '@{u}..HEAD')"
    push="publicada"; [ "$ahead" != "0" ] && push="$ahead COMMIT(S) SEM PUSH"
  elif [ -n "$(git -C "$wt" log --oneline "$(base_of "$wt")"..HEAD | head -1)" ]; then
    push="COMMITS SEM UPSTREAM"
  else
    push="sem commits"
  fi
  printf '%s  [%s]  %s, %s\n' "$rel" "$branch" "$dirty" "$push"
}

cmd_status() {
  local pattern="${1:-*}" found=false wt
  for wt in "$wts"/$pattern/*/; do
    [ -e "$wt/.git" ] || continue
    found=true
    status_one "${wt%/}"
  done
  $found || echo "nenhuma worktree${1:+ para $1}"
}

cmd_list() {
  local d found=false
  for d in "$wts"/*/; do
    [ -d "$d" ] || continue
    found=true
    echo "$(basename "$d"): $(ls "$d" | tr '\n' ' ')"
  done
  $found || echo "nenhuma task com worktrees"
}

cmd_remove() {
  [ $# -ge 1 ] || die "uso: remove <task> [--force]"
  local task="$1" force="${2:-}" dir="$wts/$1" wt
  [ -d "$dir" ] || die "worktrees/$task não existe"
  for wt in "$dir"/*/; do
    [ -e "$wt/.git" ] || continue
    wt="${wt%/}"
    if [ "$force" != "--force" ]; then
      [ -z "$(git -C "$wt" status --porcelain)" ] || die "${wt#"$root"/} tem alterações não commitadas"
      if git -C "$wt" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
        [ "$(git -C "$wt" rev-list --count '@{u}..HEAD')" = "0" ] || die "${wt#"$root"/} tem commits sem push"
      elif [ -n "$(git -C "$wt" log --oneline "$(base_of "$wt")"..HEAD | head -1)" ]; then
        die "${wt#"$root"/} tem commits que nunca foram publicados"
      fi
    fi
    local repo; repo="$(basename "$wt")"
    git -C "$repos/$repo" worktree remove ${force:+--force} "$wt"
    echo "- ${wt#"$root"/} removida (a branch continua no repositório)"
  done
  rmdir "$dir" 2>/dev/null || true
}

sub="${1:-}"; shift || true
case "$sub" in
  add) cmd_add "$@" ;;
  status) cmd_status "$@" ;;
  list) cmd_list ;;
  remove) cmd_remove "$@" ;;
  *) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
