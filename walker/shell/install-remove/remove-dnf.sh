#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/../ask_sudo.sh"

#   | 1    | 2    | 3           |
#   | dnf: | name | description |
fzf_args=(
    --multi
    --delimiter '\t'
    --nth "2"      # Only perform fuzzy on the name field
    --accept-nth 2 # only get the package name
    --tabstop 1    # render tab only as 1 space
    --tiebreak "chunk,begin,length"
    --preview 'rpm -qi {2}'
    --preview-window 'down:65%:wrap:hidden'
    --header $'alt-p: toggle description'
    --preview-label 'alt-j/k: description-down/up, alt-d/u: description-half-page-down/up'
    --preview-label-pos='bottom'
    --bind 'alt-d:preview-half-page-down,alt-u:preview-half-page-up,alt-k:preview-up,alt-j:preview-down,alt-p:toggle-preview'
)

# Skip the gpg-pubkey entries (they are repo keys, not packages) and only show
# each name once, multi-version packages like the kernel are listed per version
pkg_names=$(rpm -qa --qf '%{NAME}\t%{SUMMARY}\n' |
    sort -u -t $'\t' -k1,1 |
    awk -F'\t' '$1 != "gpg-pubkey" {printf "dnf:\t%-30s\t%s\n", $1, $2}' |
    fzf "${fzf_args[@]}")

if [[ -n $pkg_names ]]; then
    ask_for_sudo
    echo "$pkg_names" | xargs sudo dnf remove -y
    sudo dnf autoremove -y
fi

read -rn 1 -s -p "Press any key..."

exit 0
