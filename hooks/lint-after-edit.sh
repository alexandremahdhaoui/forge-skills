#!/bin/sh

# Copyright 2026 Alexandre Mahdhaoui
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

command -v forge-ls >/dev/null || exit 0
file=$(sed -n 's/.*"file_path" *: *"\([^"]*\)".*/\1/p' | head -n 1)
[ -f "$file" ] || exit 0
forge-ls lsp --handles "$file" >/dev/null 2>&1 || exit 0
directory=$(dirname "$file")
name=$(basename "$file")
quoted() { printf '%s\n' "$1" | sed "s/'/'\\\\''/g; s/^/'/; s/\$/'/"; }
again="Run: forge-ls lint $(quoted "$directory") --only=$(quoted "$name")"
answer=$(mktemp) || exit 2
trap 'rm -f "$answer"' EXIT
forge-ls lint "$directory" --only="$name" >"$answer" 2>&1 &
lint=$!
(trap 'kill $!; wait $!; exit' TERM; sleep 25 & wait $! && kill "$lint") >/dev/null 2>&1 &
limit=$!
{
  wait "$lint"
  code=$?
  kill "$limit"
  wait "$limit"
} 2>/dev/null
[ "$code" -ne 0 ] || exit 0
if [ "$code" -eq 143 ]; then
  printf '%s\n' "Nothing is linted: forge-ls lint needed more than 25 seconds. The edit of $file can hold mistakes. $again" >&2
  exit 2
fi
count=$(wc -l <"$answer")
printf '%s\n' "The edit is saved. forge-ls lint answers:" >&2
head -n 20 "$answer" >&2
[ "$count" -le 20 ] || printf '%s\n' "$((count - 20)) more lines are left out. $again" >&2
exit 2
