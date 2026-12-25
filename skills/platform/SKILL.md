---
name: platform
description: This skill should be used for anything about the toolchain rather than the product. A new repo, a forge.yaml, a forge engine, the factory, the register, CI, a release, a toolchain binary, a workspace that will not sync. Use it whenever forge, forge-dev, forge-ci, forge-factory or forge-register is involved, even for a question.
version: 0.2.0
---

# Platform

Everything builds and tests through forge. Never a Makefile. Never a loose script. What forge cannot do is a forge engine.

## Verbs

```
forge build                      every artifact. lazy
forge test run <stage> [ENV_ID]  one stage. verb before stage. an env id reuses an environment
forge test-all                   every stage. fail fast
forge test create-env <stage>    stand an environment up and stop. prints the id
forge test delete-env <stage> <ID>
forge config validate            before trusting a forge.yaml
forge clone <factory url> <dir>  the whole workspace from nothing
forge-factory sync               writes manifests and .envrc
forge-ci apply --config forge-ci.yaml --root .
```

## A repo

Every repo has a `forge.yaml` and a `.envrc`. The factory writes `.envrc`, every `go.mod` and the `Cargo.toml` at the root of the workspace. A person writes the `Cargo.toml` of a crate with the features of its layers. A member of a factory cannot build alone.

The short name `forge://NAME` means the engine `NAME` in `github.com/alexandremahdhaoui/forge/cmd`. An engine of another repo needs its full address, such as `forge://github.com/alexandremahdhaoui/forge-dev-codegen/cmd/forge-lint`.

Rust wraps cargo through `forge://generic-builder` and `forge://generic-test-runner`. Scope clippy with `-p <crate>` in a workspace. `cargo fmt` rewrites generated files, so a build entry that formats runs `rustfmt` with the names of the files that a person wrote. A build entry with `platforms:` is public and travels in the release. Windows is `x86_64-pc-windows-gnu` through `generic-builder`, never through `go-build`.

## New repository

Forge builds and tests only a repository that the user trusts. Forge trusts a repository when its remote `origin` has an allowed address, or when its directory stands in the list `allow` of `~/.config/forge/config.yaml`. Every address below `github.com/alexandremahdhaoui` is allowed. A new repository after `git init` has no remote, so `forge build` refuses the repository.

Ask the user to choose one of two ways before the first `forge build`.

- The user creates the repository on GitHub, and you set its true address as `origin`.
- The user adds the directory to the list `allow`. The message of forge prints the exact line.

The list is a decision of the user about trust. Never write the list yourself. Never set a false remote, never move the configuration with `XDG_CONFIG_HOME` and never start the engines without forge to pass the list.

The code skill lists the files of a new Rust crate under "Start a crate".

## An engine

An engine is an MCP server behind a `forge://` URI. forge-dev generates its shell from `forge-dev.yaml` and `spec.openapi.yaml`. Only the handlers are hand written. Two axes. `kind` is mcp-server, rest-api, cli or binary. `language` is go, rust, python or typescript. A testenv subengine exposes `create` and `delete` and returns files, env and managed resources. Forge owns the test id.

An engine names no project and no concrete technology it only orchestrates. If a decision cannot be written as a table test, it does not belong in an engine.

## Cells

A cell is one directory with one `forge-dev.yaml` and one generator. The generator writes only inside that directory and never above it, so the checksum of the cell stays true.

| Cell | Place | Generator | Provides |
|---|---|---|---|
| root | beside `Cargo.toml` | `hexagonal-rust` | the controller traits, the types and the adapters of `controllers.yaml`, `lib.rs`, the `mod.rs` files of the layers, the config schema, the build script and main |
| server | `src/driver/grpc`, `src/driver/rest` or another driver of the tree | one generator for each protocol | one driver. a server cell holds no controller, no port and no adapter |
| client | `src/adapter/<name>` | the generator of the protocol. the directory decides that the cell is a client | the port, the adapter and the types of the messages for another service |

The code skill shows the complete tree and the generator of each driver. A cell that emits a test target, such as the cell of `vectors-rust`, stands outside `src`.

Every cell under `src` writes the manifest `zz_generated_cell.yaml`. The manifest lists what the cell provides, with the config fields and the crates of the cell. `hexagonal-rust` reads the manifests of the cells in `layout.cells` and the file `wiring.yaml`. The key `wiring.specPath` names this file. `hexagonal-rust` refuses these mistakes by name.

- A port without an adapter.
- A driver without a controller.
- A listed cell without a manifest.
- Two drivers with one name.
- A choice in `wiring.yaml` that names nothing.

`hexagonal-rust` writes every choice and every config field into the schema `Spec`. The key `configGenerator` names the engine that writes the config loader into `src/config`.

forge-dev checks the answer of each generator. forge-dev refuses a path without `zz_generated` in its name, except `lib.rs` and `mod.rs` with the generated header. forge-dev deletes a file that the last run wrote and this run did not write. A build that a generator refuses loses this list, so look for old generated files after a refused build that removed a name from a spec. Never mount a generated file with a `path` attribute.

The generated config loader reads flags, environment variables and one config file. Every program has the config file, and no spec needs a line for it.

A UDP datagram has five parts in this order. Never invent another envelope.

| Bytes | Content |
|---|---|
| 0 to 3 | the fixed bytes `0x55554944` |
| 4 to 19 | the session id |
| 20 | the schema version, which is the number at the end of the proto package |
| 21 | the FNV-1a hash of `package.Service/Method`, folded to one byte |
| 22 to the end | one protobuf message with at most 486 bytes |

## Linters of the layout

| Engine | Question |
|---|---|
| `goldenpath-lint` | does every file stand in its place |
| `layer-check` | does every layer use only the layers it may know |
| `forge-lint` | does `forge.yaml` run both engines above |
| `rust-check` | the same questions in the editor after each save |
| `skill-lint` | does every skill name only directories, engines, port kinds and keys that exist |

`forge.yaml` of a Rust crate needs one stage with `goldenpath-lint` and one stage with `layer-check`.

`internal/goldenpath/layout.go` in forge-dev-codegen is the one list of directories. A new directory changes the list first. `skill-lint` then fails until the tree in the code skill shows the new directory.

## The factory

`forge-factory.yaml` lists every member and every shared version once. It generates `Cargo.toml`, `go.work`, every `go.mod` and every `.envrc`. Edit it only in the factory repo under `workspace/`. A member with no language gets no manifest. A member of the factory that is not in `forge-ci.yaml` builds and resolves locally and is never released from here.

`forge clone` places `FOLLOWUP.md` and `CLAUDE.md` from the factory.

## CI and release

Stages run in order. `check` validates every `forge.yaml`. `build` syncs and mints a revision after the gate passes. `publish` enters the register with that revision as provenance and releases the repos named in `releaseRepos`. One version tag. Only those repos get it.

A release is flat binaries named `name_os_arch` plus `index.json` with a sha256 digest each. A consumer trusts the digest and nothing else.

Never hand write a workflow. Declare it and apply. A repo must not track a file it also ignores. Repos the pipeline writes stay out of the watch list.

## Where to look

Source first. Docs are stale. Fetch and read at `origin/main`.

- forge and every builtin engine: `github.com/alexandremahdhaoui/forge`, `cmd/<engine>`. The engine contract is `pkg/engineframework` and `pkg/mcptypes`. URI resolution is `internal/engineresolver`.
- forge-dev and the generator model: `forge/cmd/forge-dev`. Non Go cells: `github.com/alexandremahdhaoui/forge-dev-codegen`.
- The pipeline: `github.com/alexandremahdhaoui/forge-ci`, `pkg/config` for the yaml types, `internal/controller/reconcilecontroller` for the loop.
- The factory: `github.com/alexandremahdhaoui/forge-factory`, `internal/controller/synccontroller` and `rendercontroller`.
- The register: `github.com/alexandremahdhaoui/forge-register`, `internal/types/regtypes`.

## Commits

One emoji first. ⚠ breaking. ✨ feature. 🐛 fix. 🌱 chore. 📖 docs. 🧹 tests and cosmetics. The pipeline reads it to bump the version. No assistant trailer. Ever.
