#!/usr/bin/env bash
# herdr-app port of herdr-sessiongod.sh: pick a project, focus or create its space, then close this picker tab.
dirs=()
for d in ~/Github ~/Projects; do [[ -d "$d" ]] && dirs+=("$d"); done
selected=${1:-$(find "${dirs[@]}" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | fzf)}

if [[ -n $selected ]]; then
    name=$(basename "$selected" | tr . _)
    existing=$(herdr-app ls | NAME="$name" python3 -c '
import json,os,sys
for s in json.load(sys.stdin)["spaces"]:
    if s["name"] == os.environ["NAME"]: print(s["id"]); break')
    if [[ -n $existing ]]; then
        herdr-app do space.select --id "$existing" >/dev/null
    else
        herdr-app do space.new --name "$name" --folder "$selected" >/dev/null
    fi
fi

me=$(herdr-app ls | python3 -c '
import json,os,sys
me=os.environ.get("HC_TERMINAL_ID")
for s in json.load(sys.stdin)["spaces"]:
    for t in s["tabs"]:
        if any(x["terminal"]==me for x in t["terminals"]): print(t["id"])')
[[ -n $me ]] && herdr-app do tab.close --id "$me" --confirmed true >/dev/null
