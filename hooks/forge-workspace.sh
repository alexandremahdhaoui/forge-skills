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

root="${CLAUDE_PROJECT_DIR:-$PWD}"
marker=$(find "$root" -maxdepth 3 \( -name forge.yaml -o -name forge-factory.yaml \) -not -path '*/.forge/*' -print 2>/dev/null | head -n 1)
[ -n "$marker" ] || exit 0
context="This is a forge workspace. Before your first response invoke the forge-skills:meta skill, then the skill it names for the task kind. Read the workspace CLAUDE.md and FOLLOWUP.md as the meta skill says. Every agent you spawn gets this same instruction in the first paragraph of its brief and runs on model opus."
case "$1" in
  subagent)
    printf '{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"%s"}}' "$context"
    ;;
  *)
    printf '%s\n' "$context"
    command -v forge-ls >/dev/null || printf '%s\n' "No forge file is linted after an edit, because the program forge-ls is not in PATH. Tell the user to install it: https://github.com/alexandremahdhaoui/forge-ls"
    ;;
esac
