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
mistakes=$(timeout 25 forge-ls lint "$directory" 2>&1)
code=$?
[ "$code" -ne 0 ] || exit 0
if [ "$code" -eq 124 ]; then
  printf '%s\n' "Nothing is linted: forge-ls lint needed more than 25 seconds for $directory. The edit of $file can hold mistakes. Run: forge-ls lint $directory" >&2
  exit 2
fi
count=$(printf '%s\n' "$mistakes" | wc -l)
printf '%s\n' "The edit is saved, and forge-ls found mistakes:" >&2
printf '%s\n' "$mistakes" | head -n 20 >&2
[ "$count" -le 20 ] || printf '%s\n' "$((count - 20)) more lines are left out. Run: forge-ls lint $directory" >&2
exit 2
