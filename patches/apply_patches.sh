#!/usr/bin/env bash
# Puts the local fixes back after run_all.sh / run_all.ps1 has re-cloned the repos.
# There is one patch per repo, patches/<section>/<repo>.patch. A patch that is already
# applied is skipped, and one that no longer fits changes nothing and is reported.
#
# Usage: apply_patches.sh [-n] [-R] [--show-cmd] [REPO...]
#
#   REPO            only the patches with this in their name (case insensitive)
#   -n, --dry-run   only show what would happen
#   -R, --reverse   take the fixes out again
#   --show-cmd      print the git commands instead of running them
#   -h, --help      show this help
#
# Usage examples:
# all patches:
#   ./patches/apply_patches.sh
#
# only check if they still fit:
#   ./patches/apply_patches.sh -n
#
# a single repo:
#   ./patches/apply_patches.sh lua-battlepass
#
# undo a single repo:
#   ./patches/apply_patches.sh -R socketeer
#
# print the git commands:
#   ./patches/apply_patches.sh --show-cmd

RESET='\033[0m'
RED='\033[31m'
GREEN='\033[32m'
YELLOW='\033[33m'
CYAN='\033[36m'
DARKGRAY='\033[90m'

write_ok()   { echo -e "${GREEN}${1}${RESET}"; }
write_err()  { echo -e "${RED}${1}${RESET}"; }
write_warn() { echo -e "${YELLOW}${1}${RESET}"; }
write_info() { echo -e "${CYAN}${1}${RESET}"; }
write_dim()  { echo -e "${DARKGRAY}${1}${RESET}"; }

EXIT_FAILED=1
EXIT_USAGE=2

show_usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"; }

dry_run=false
reverse=false
show_cmd=false
filters=()
for arg in "$@"; do
    case "$arg" in
        -n|--dry-run) dry_run=true ;;
        -R|--reverse) reverse=true ;;
        --show-cmd)   show_cmd=true ;;
        -h|--help)    show_usage; exit 0 ;;
        -*)           write_err "Unknown option: $arg" >&2; show_usage >&2; exit "$EXIT_USAGE" ;;
        *)            filters+=("${arg,,}") ;;
    esac
done

patches_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(dirname "$patches_dir")"
patches_name="$(basename "$patches_dir")"
cd "$repo_root" || exit "$EXIT_FAILED"

# --whitespace=nowarn: the patched repos have trailing spaces and CRLF files of their own
forward=(git apply --whitespace=nowarn)
backward=(git apply --whitespace=nowarn -R)
done_word="applied"
if $reverse; then
    forward=("${backward[@]}")
    backward=(git apply --whitespace=nowarn)
    done_word="reversed"
fi

matches_filter() {
    local name="${1,,}" filter
    ((${#filters[@]} == 0)) && return 0
    for filter in "${filters[@]}"; do
        [[ "$name" == *"$filter"* ]] && return 0
    done
    return 1
}

changed=0
skipped=0
failed=0
$show_cmd && printf '# %s %s\ncd %q\n' "$patches_name/$(basename "$0")" "$*" "$repo_root"
while IFS= read -r patch; do
    name="${patch#"$patches_name"/}"
    name="${name%.patch}"
    matches_filter "$name" || continue

    if errors="$("${forward[@]}" --check "$patch" 2>&1)"; then
        if $show_cmd; then
            printf '%q ' "${forward[@]}"; printf '%q\n' "$patch"
        elif $dry_run; then
            write_info "would be $done_word: $name"
        elif errors="$("${forward[@]}" "$patch" 2>&1)"; then
            write_ok "$done_word: $name"
        else
            write_err "failed: $name"; echo "$errors"
            failed=$((failed + 1))
            continue
        fi
        changed=$((changed + 1))
    elif "${backward[@]}" --check "$patch" >/dev/null 2>&1; then
        $show_cmd || write_dim "already $done_word: $name"
        skipped=$((skipped + 1))
    else
        write_err "does not fit: $name" >&2
        echo "$errors" >&2
        failed=$((failed + 1))
    fi
done < <(find "$patches_name" -name '*.patch' | LC_ALL=C sort)

if ((changed + skipped + failed == 0)); then
    write_err "No patch matches: ${filters[*]}" >&2
    exit "$EXIT_USAGE"
fi
if ! $show_cmd; then
    $dry_run && done_word="would be $done_word"
    write_info "$changed $done_word, $skipped skipped, $failed failed"
fi
if ((failed > 0)); then
    write_warn "Upstream changed the files above, so their patches need an update (see $patches_name/README.md)." >&2
    exit "$EXIT_FAILED"
fi
