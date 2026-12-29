#!/bin/bash
# Обновяване от Churchfront. Нищо не презаписва и не пуска програмата.
#   обнови.sh провери                      – има ли нещо по-ново при тях (само чете от GitHub)
#   обнови.sh слей <папка с новия оригинал> – слага нашите промени върху новата им версия, в НОВА папка „слята версия …“
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; OLD="$HERE/код от GitHub"; OURS="$HERE/наша версия/churchfront-screens"
case "$1" in
провери)
  while read -r repo have _; do [ -n "$have" ] || continue
    now=$(curl -sf -m 15 -A generic-client -H 'Accept: application/vnd.github.sha' "https://api.github.com/repos/Churchfront/$repo/commits/HEAD") || { echo "$repo: няма връзка с GitHub"; continue; }
    if [ "$now" = "$have" ]; then echo "$repo: имаме последната версия (${have:0:8})"
    else echo "$repo: има по-нова. Разлики: https://github.com/Churchfront/$repo/compare/${have:0:12}...${now:0:12}"; fi
  done < "$OLD/версии.txt";;
слей)
  NEW="$(cd "$2" && pwd)"; [ -f "$NEW/Package.swift" ] || { echo "в тази папка няма Churchfront Screens"; exit 2; }
  T="$(mktemp -d)"; g() { git -C "$T" -c user.name=screens -c user.email=screens@localhost -c core.quotepath=false -c commit.gpgsign=false "$@"; }
  put() { rsync -a --delete --exclude .git --exclude .build --exclude .DS_Store "$1/" "$T/"; g add -A -f; g commit -qm "$2" --allow-empty; }
  g init -q; put "$OLD/churchfront-screens" "старият оригинал"; g branch base
  put "$OURS" "нашите промени"; g branch ours
  g checkout -q base; put "$NEW" "новият оригинал"; g branch theirs; g checkout -q ours
  OUT="$HERE/слята версия $(date +%Y-%m-%d\ %H.%M.%S)/churchfront-screens"
  if g merge -q theirs -m "слято" > "$T.log" 2>&1; then echo "Слято без спорни места."; else
    echo "Спорни места за решаване на ръка (в файловете са отбелязани с <<<<<<< и >>>>>>>):"; g diff --name-only --diff-filter=U | sed 's/^/  /'; fi
  mkdir -p "$OUT"; rsync -a --exclude .git "$T/" "$OUT/"; echo "Новото е в: $OUT"
  echo "Следва: спорните места, сглобяване, всички проби на копие, и чак тогава смяна.";;
*) sed -n 2,5p "$0";;
esac
