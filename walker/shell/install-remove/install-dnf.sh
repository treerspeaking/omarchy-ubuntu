#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/../ask_sudo.sh"

#   | 1    | 2    | 3           |
#   | dnf: | name | description |
fzf_args=(
    --multi
    --delimiter '\t'
    --nth "2"      # Only perform the filter on the name field
    --accept-nth 2 # Only get the name field
    --tabstop 1
    --tiebreak "chunk,begin,length"
    --preview 'dnf --cacheonly -q -C info {2}'
    --preview-window 'down:65%:wrap:hidden'
    --header $'alt-p: toggle description'
    --preview-label 'alt-j/k: description-down/up, alt-d/u: description-half-page-down/up'
    --preview-label-pos='bottom'
    --bind 'alt-d:preview-half-page-down,alt-u:preview-half-page-up,alt-k:preview-up,alt-j:preview-down,alt-p:toggle-preview'
)

# dnf5 doesn't expand \t in --qf so pass a real tab. The same name can show up
# once per arch (aarch64 + noarch), only keep the first one
# Could add cacheonly to speed this up
dnf makecache --refresh >/dev/null 2>&1 &
# For testing some bug so no error is pipe to null
# dnf makecache --refresh >/dev/null &

# pkg_names=$(dnf --cacheonly repoquery -q --latest-limit=1 --qf $'%{name}\t%{summary}\n' 2>/dev/null |
#     awk -F'\t' '!seen[$1]++ {printf "dnf:\t%-30s\t%s\n", $1, $2}' |
#     fzf "${fzf_args[@]}")

# For testing some bug so no error is pipe to null
pkg_names=$(dnf --cacheonly repoquery -q --latest-limit=1 --qf $'%{name}\t%{summary}\n' |
    awk -F'\t' '!seen[$1]++ {printf "dnf:\t%-30s\t%s\n", $1, $2}' |
    fzf "${fzf_args[@]}")

if [[ -n $pkg_names ]]; then
    ask_for_sudo
    # Convert the newline to space separated
    echo "$pkg_names" | xargs sudo dnf install -y
fi

read -rn 1 -s -p "Press any key..."

exit 0
