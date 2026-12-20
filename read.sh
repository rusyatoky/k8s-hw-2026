#!/usr/bin/env bash
set -e

if [[ $# != 1 || -z "$1" || "$1" == */* || "$1" == "." || "$1" == ".." ]]; then
    echo "Использование: ./read.sh <имя файла>" >&2
    exit 1
fi

mkdir -p downloads
temp="downloads/.note.$$.part"
curl -fsS --remove-on-error --get --data-urlencode "name=$1" http://localhost:7272/notes -o "$temp"
mv -- "$temp" "downloads/$1"
echo "Скачан downloads/$1"
