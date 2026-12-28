#!/usr/bin/env bash
# Install or update henrybot's skills into ~/.claude/skills.
# Each skill is symlinked to this checkout, so `git pull` is all an update needs.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills_dir="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
backup_dir="$HOME/.claude/skills-backup/$(date +%Y%m%d-%H%M%S)"

if [[ "${1:-}" == "update" ]]; then
  git -C "$repo" pull --ff-only
fi

mkdir -p "$skills_dir"
for skill_path in "$repo"/skills/*/; do
  name="$(basename "$skill_path")"
  target="$skills_dir/$name"
  # Back up a real directory outside the skills dir, so it isn't loaded twice.
  if [[ -e "$target" && ! -L "$target" ]]; then
    mkdir -p "$backup_dir"
    mv "$target" "$backup_dir/$name"
    echo "backed up $target to $backup_dir/$name"
  fi
  ln -sfn "${skill_path%/}" "$target"
  echo "linked /$name"
done
