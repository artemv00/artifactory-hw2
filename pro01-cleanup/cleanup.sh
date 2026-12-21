#!/usr/bin/env bash
# Из WSL: bash cleanup.sh для просмотра, bash cleanup.sh --apply для удаления.
set -euo pipefail

KEEP=2
ART_URL="http://localhost:8081/artifactory"
ROOT="myapp-local/myapp"
AUTH="admin:${ART_PASSWORD:?Задайте и экспортируйте ART_PASSWORD}"

if (( $# > 1 )) || [[ $# == 1 && ${1:-} != --apply ]]; then
  echo "Использование: bash cleanup.sh [--apply]" >&2
  exit 2
fi

# В списке children берём только папки версий. Полный URI каталога сюда не попадает.
versions=$(curl.exe -fsS -u "$AUTH" "$ART_URL/api/storage/$ROOT/" |
  python3 -c '
import json, re, sys
for item in json.load(sys.stdin)["children"]:
    uri = item["uri"]
    if item["folder"] is True and (uri == "/1.0.1-checked" or re.fullmatch(r"/[0-9]+\.[0-9]+\.[0-9]+", uri)):
        print(uri[1:])
' | sort -Vu)

# Тестовую копию из ДЗ 1 обрабатываем отдельно. Она не занимает место в KEEP.
releases=()
remove=()
while IFS= read -r v; do
  [[ -n "$v" ]] || continue
  if [[ "$v" == "1.0.1-checked" ]]; then
    remove+=("$v")
  else
    releases+=("$v")
  fi
done <<< "$versions"

total=${#releases[@]}
echo "Версий: $total. Сохраняем до $KEEP последних."
if (( total < KEEP )); then
  echo "Версий меньше $KEEP. Удалять нечего."
  exit 0
fi
count=$((total - KEEP))
remove+=("${releases[@]:0:count}")
printf 'Оставить: %s\n' "${releases[@]:count}"
if (( ${#remove[@]} == 0 )); then
  echo "Удалять нечего."
  exit 0
fi

printf 'К удалению: %s\n' "${remove[@]}"
if [[ ${1:-} != --apply ]]; then
  echo "Предпросмотр. Ничего не удалено."
  exit 0
fi

for v in "${remove[@]}"; do
  curl.exe -fsS -u "$AUTH" -X DELETE -o NUL "$ART_URL/$ROOT/$v/"
  echo "Удалено: $v"
done
