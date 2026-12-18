#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/../ask_sudo.sh"
source "$SCRIPT_DIR/../check_package_manager.sh"

#   | 1        | 2    | 3           | 4           | 5      |
#   | apt:     | name | description |             |        |
#   -- or
#   | dnf:     | name | description |             |        |
#   | flatpak: | name | description | ref         | origin |
fzf_args=(
    --multi
    --delimiter '\t'
    --with-nth "1..3" # show only fields 1-3
    --nth "2"         # only fuzzy search fields name
    --tiebreak "chunk,begin,length"
    --tabstop 1 # render a tab as 1 space
    --preview 'case {1} in apt:*) apt-cache show {2} ;; dnf:*) dnf --cacheonly -q info {2} ;; flatpak:*) flatpak remote-info {5} {4} ;; esac'
    --preview-window 'down:65%:wrap:hidden'
    --header $'alt-p: toggle description'
    --preview-label 'alt-j/k: description-down/up, alt-d/u: description-half-page-down/up'
    --preview-label-pos='bottom'
    --bind 'alt-d:preview-half-page-down,alt-u:preview-half-page-up,alt-k:preview-up,alt-j:preview-down,alt-p:toggle-preview'
)

list_apt() {
    apt-cache search . |
        awk '{pkg = $1; sub(/^[^ ]+ - /, ""); printf "%-8s\t%-30s\t%s\t\t\n", "apt:", pkg, $0}'
}

list_dnf() {
    dnf --cacheonly repoquery -q --latest-limit=1 --qf $'%{name}\t%{summary}\n' |
        awk -F'\t' '!seen[$1]++ {printf "dnf:\t%-30s\t%s\n", $1, $2}'
}

list_flatpak() {
    flatpak remote-ls --columns=name,description,ref,origin |
        awk -F'\t' '{printf "%-8s\t%-30s\t%s\t%s\t%s\n", "flatpak:", $1, $2, $3, $4}'
}

if [[ $PKG_MANAGER = "apt" ]]; then
    list_package_manager="list_apt"
elif [[ $PKG_MANAGER = "dnf" ]]; then
    list_package_manager="list_dnf"
fi

list_packages() {
    cat <("$list_package_manager") <(list_flatpak)
}

# Doing it like this will allow the user to select apt first and don't have to wait for flatpak to also finish searching
picks=$(fzf "${fzf_args[@]}" < <(list_packages))

install_package_manager() {
    if [[ $PKG_MANAGER = "apt" ]]; then
        apt_pkgs=$(awk -F'\t' '$1 ~ /^apt:/ {print $2}' <<<"$picks")

        if [[ -n $apt_pkgs ]]; then
            ask_for_sudo
            echo "$apt_pkgs" | xargs sudo apt-get install -y
        fi
    elif [[ $PKG_MANAGER = "dnf" ]]; then
        dnf_pkgs=$(awk -F'\t' '$1 ~ /^dnf:/ {print $2}' <<<"$picks")

        if [[ -n $dnf_pkgs ]]; then
            ask_for_sudo
            echo "$dnf_pkgs" | xargs sudo dnf install -y
        fi
    fi
}

install_package_manager

# flatpak install takes only one remote per call, so group the refs by origin
declare -A flatpak_refs_by_origin
while IFS=$'\t' read -r ref origin; do
    flatpak_refs_by_origin[$origin]+="$ref "
done < <(awk -F'\t' '$1 ~ /^flatpak:/ {print $4 "\t" $5}' <<<"$picks")

for origin in "${!flatpak_refs_by_origin[@]}"; do
    # split the space separated refs into an array so each ref is its own arg
    read -ra refs <<<"${flatpak_refs_by_origin[$origin]}"
    flatpak install -y "$origin" "${refs[@]}"
done

read -rn 1 -s -p "Press any key..."

exit 0
