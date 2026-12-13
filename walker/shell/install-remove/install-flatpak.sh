#!/usr/bin/env bash

#   | 1        | 2    | 3           | 4           | 5      |
#   | flatpak: | name | description | ref         | origin |
fzf_args=(
    --multi
    --delimiter '\t'
    --with-nth "1,2,3,5" # show only 1,2,3,5 separated field
    --nth "2"            # Only perform fuzzy on the name field
    --accept-nth "4,5"   # get "ref<TAB>origin" use ref instead of application because ref is more accurate and allow us to choose a specific branch if nightly is needed
    --tabstop 1          # render tab only as 1 space
    --tiebreak "chunk,begin,length"
    --preview 'flatpak remote-info {5} {4}'
    --preview-window 'down:65%:wrap:hidden'
    --header $'alt-p: toggle description'
    --preview-label 'alt-j/k: description-down/up, alt-d/u: description-half-page-down/up'
    --preview-label-pos='bottom'
    --bind 'alt-d:preview-half-page-down,alt-u:preview-half-page-up,alt-k:preview-up,alt-j:preview-down,alt-p:toggle-preview'
)

pkg_names=$(flatpak remote-ls --columns=name,description,ref,origin |
    awk -F'\t' '{printf "flatpak:\t%-25s\t%-50s\t%s\t%s\n", $1, $2, $3, $4}' |
    fzf "${fzf_args[@]}")

if [[ -n $pkg_names ]]; then
    # flatpak install takes only one remote per call, so group the refs by origin
    declare -A refs_by_origin
    while IFS=$'\t' read -r ref origin; do
        refs_by_origin[$origin]+="$ref "
    done <<<"$pkg_names"

    for origin in "${!refs_by_origin[@]}"; do
        # split the space separated refs into an array so each ref is its own arg
        read -ra refs <<<"${refs_by_origin[$origin]}"
        flatpak install -y "$origin" "${refs[@]}"
    done
fi

read -rn 1 -s -p "Press any key..."

exit 0
