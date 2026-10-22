#!/usr/bin/env bash

# Prints markdown release notes for <tag>, built from the conventional commits
# in <prev_tag>..<tag>. Only breaking changes, feat, fix and perf are listed.
#
# usage: release-notes.sh <tag> [<prev_tag>] [<owner/repo>]

set -euo pipefail

tag="${1:?usage: release-notes.sh <tag> [<prev_tag>] [<owner/repo>]}"
prev="${2:-}"
repo="${3:-}"

for ref in "$tag" $prev; do
  if ! git rev-parse --verify --quiet "$ref^{commit}" >/dev/null; then
    echo "error: unknown ref '$ref'" >&2
    exit 1
  fi
done

range="$tag"
[ -n "$prev" ] && range="$prev..$tag"

breaking=()
features=()
fixes=()
perf=()

re='^([a-z]+)(\(([^)]*)\))?(!)?: (.+)$'

while IFS=$'\x1f' read -r -d $'\x1e' sha subject body; do
  sha="${sha#$'\n'}"
  [[ "$subject" =~ $re ]] || continue

  type="${BASH_REMATCH[1]}"
  scope="${BASH_REMATCH[3]}"
  bang="${BASH_REMATCH[4]}"
  desc="${BASH_REMATCH[5]}"

  line="- ${scope:+**$scope:** }$desc ($sha)"

  if [ -n "$bang" ] || [[ "$body" == *"BREAKING CHANGE:"* ]]; then
    breaking+=("$line")
    continue
  fi

  case "$type" in
    feat) features+=("$line") ;;
    fix) fixes+=("$line") ;;
    perf) perf+=("$line") ;;
  esac
done < <(git log --no-merges --format='%h%x1f%s%x1f%b%x1e' "$range")

print_section() {
  local title="$1"
  shift
  [ "$#" -eq 0 ] && return
  printf '## %s\n\n' "$title"
  printf '%s\n' "$@"
  printf '\n'
}

if [ $((${#breaking[@]} + ${#features[@]} + ${#fixes[@]} + ${#perf[@]})) -eq 0 ]; then
  printf 'Maintenance release.\n\n'
else
  print_section "⚠ Breaking changes" "${breaking[@]}"
  print_section "Features" "${features[@]}"
  print_section "Fixes" "${fixes[@]}"
  print_section "Performance" "${perf[@]}"
fi

if [ -n "$repo" ] && [ -n "$prev" ]; then
  printf '**Full changelog**: https://github.com/%s/compare/%s...%s\n' "$repo" "$prev" "$tag"
fi
