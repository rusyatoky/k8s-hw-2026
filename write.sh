#!/usr/bin/env bash
set -e

if [[ $# != 1 || ! -f "$1" ]]; then
    echo "Использование: ./write.sh <путь к файлу>" >&2
    exit 1
fi

name=$(basename -- "$1")
curl -fsS --url-query "name=$name" --data-binary "@$1" http://localhost:7272/notes
