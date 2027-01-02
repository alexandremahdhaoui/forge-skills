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

set -u
hooks=$(cd "$(dirname "$0")" && pwd)
place=$(mktemp -d)
trap 'rm -rf "$place"' EXIT
mkdir "$place/bin" "$place/cake" "$place/ada's big cake"
touch "$place/cake/forge.yaml" "$place/cake/notes.txt" "$place/ada's big cake/forge.yaml"
system_path=$PATH
failed=0

program() {
  printf '#!/bin/sh\n%s\n' "$2" >"$place/bin/$1"
  chmod +x "$place/bin/$1"
}

forge_ls_answers() {
  program forge-ls "[ \"\$1\" = lsp ] && { case \"\$3\" in *forge.yaml) exit 0 ;; *) exit 1 ;; esac; }
$1"
}

edit() {
  printf '{"tool_name":"Edit","tool_input":{"file_path":"%s","new_string":"\\"file_path\\":\\"/wrong\\""}}' "$place/${2-cake}/$1" |
    PATH="$place/bin:$system_path" sh "$hooks/lint-after-edit.sh" 2>&1
  printf 'exit %s' "$?"
}

expect() {
  if [ "$2" = "$3" ]; then
    printf 'ok      %s\n' "$1"
  else
    printf 'FAILED  %s\nwanted  %s\ngot     %s\n' "$1" "$2" "$3"
    failed=1
  fi
}

forge_ls_answers 'echo "$2 $3 unknown key"; exit 1'
expect 'a mistake reaches the agent, and only the edited file is linted' "The edit is saved. forge-ls lint answers:
$place/cake --only=forge.yaml unknown key
exit 2" "$(edit forge.yaml)"
expect 'a file that forge-ls does not know stays silent' 'exit 0' "$(edit notes.txt)"
expect 'a deleted file stays silent' 'exit 0' "$(edit gone.yaml)"

forge_ls_answers 'echo "$2/forge.yaml:1:1: warning: old"; exit 0'
expect 'a warning alone stays silent' 'exit 0' "$(edit forge.yaml)"

forge_ls_answers 'seq 25; exit 1'
expect 'the hook names the number of lines that it leaves out' "The edit is saved. forge-ls lint answers:
$(seq 20)
5 more lines are left out. Run: forge-ls lint '$place/cake' --only='forge.yaml'
exit 2" "$(edit forge.yaml)"

proposed=$(edit forge.yaml "ada's big cake" | sed -n 's/.* Run: //p')
forge_ls_answers 'printf "[%s]" "$@"'
expect 'the proposed command works for a path with spaces and an apostrophe' "[lint][$place/ada's big cake][--only=forge.yaml]" "$(PATH="$place/bin:$system_path" sh -c "$proposed")"

program timeout 'echo "timeout: not found"; exit 127'
forge_ls_answers 'exit 0'
expect 'a correct file stays silent on a computer without the program timeout' 'exit 0' "$(edit forge.yaml)"

program sleep "echo \$\$ >'$place/sleep.pid'; exec /bin/sleep 25"
forge_ls_answers "until [ -s '$place/sleep.pid' ]; do /bin/sleep 0.1; done"
edit forge.yaml >/dev/null
expect 'the clock of the time limit ends together with the lint' 'ended' "$(kill -0 "$(cat "$place/sleep.pid")" 2>/dev/null && echo 'still runs' || echo 'ended')"

forge_ls_answers 'exec /bin/sleep 10'
program sleep 'exit 0'
expect 'a lint without an answer in time says that nothing is linted' "Nothing is linted: forge-ls lint needed more than 25 seconds. The edit of $place/cake/forge.yaml can hold mistakes. Run: forge-ls lint '$place/cake' --only='forge.yaml'
exit 2" "$(edit forge.yaml)"

starts() {
  PATH="$place/bin:/usr/bin:/bin" CLAUDE_PROJECT_DIR="$place/cake" sh "$hooks/forge-workspace.sh" "$1" | grep -c 'forge-ls is not in PATH'
}
expect 'a session with forge-ls gets no message about the program' 0 "$(starts session)"
rm "$place/bin/forge-ls"
expect 'a session without forge-ls gets one message' 1 "$(starts session)"
expect 'a subagent without forge-ls gets no message, because it cannot speak to the user' 0 "$(starts subagent)"
expect 'an edit without forge-ls stays silent' 'exit 0' "$(PATH=/usr/bin:/bin system_path=/usr/bin:/bin edit forge.yaml)"

exit "$failed"
