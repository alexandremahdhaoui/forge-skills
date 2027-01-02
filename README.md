# forge-skills

forge-skills is a plugin for Claude Code. The skills teach an agent how to work in a
workspace that uses forge, and four hooks run by themselves. A hook is a command that
Claude Code starts at a fixed moment.

| Hook | What it does |
|---|---|
| `hooks/forge-workspace.sh` at the start of a session | Tells the agent to load the skill `meta` first |
| `hooks/forge-workspace.sh` at the start of a subagent | Tells the subagent the same |
| `hooks/agent-brief.sh` before the tool `Agent` | Refuses a brief that does not name the skill `meta` or the model opus |
| `hooks/lint-after-edit.sh` after the tools `Edit` and `Write` | Lints the edited forge file and shows the mistakes to the agent |

## Lint after an edit

The hook needs the program [forge-ls](https://github.com/alexandremahdhaoui/forge-ls) in
`PATH`. Without the program, a session gets one message at its start and no file is linted.
The hook also needs a `forge-ls` with the flag `--only`, and this command installs the newest one:

```sh
cargo install --locked --git https://github.com/alexandremahdhaoui/forge-ls
```

- The hook never blocks an edit. The file is saved before the hook starts.
- The agent and every subagent see the mistakes in their next step.
- The hook stays silent for a correct file, for a file with warnings only and for a file
  that `forge-ls` does not know.
- A lint that needs more than 25 seconds is stopped, and the message says that nothing is
  linted. This can happen in `forge-dev-codegen`, because forge first compiles the
  generators of this repository after a change of their code.
- An edit through the tool `Bash` does not start the hook.

Nobody has measured the effect of the hook on a complete task. The tests only show that the
mistakes reach the agent.

## Tests

```sh
forge test-all
```
