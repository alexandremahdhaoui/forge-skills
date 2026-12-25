---
name: code
description: This skill should be used for any change inside a repo. A spec change, a new endpoint, a proto, a layer, an adapter, a controller, a driver, a type, a test, a bug fix, a gate failure. Use it whenever code or a spec is about to be written or edited, even a one line fix, even when the user gives exact instructions.
version: 0.3.0
---

# Code

Change the spec first. Generate. Write only a decision. Test the decision. Run the gates.

## Shape

A service or a tool is one Rust crate. Each layer is one directory under `src`. Each file has one right place, and the engine `goldenpath-lint` refuses every other place.

```
controllers.yaml              controllers, methods, types, ports, stores, settings, errors
wiring.yaml                   name of the program, default adapters, enabled drivers
e2e/cases.yaml                end to end cases of the program
src/adapter                   one generated file for each adapter of a port kind
src/adapter/NAME              a generated client, or the concrete functions of one adapter
src/bin                       the generated main
src/config                    the generated config loader
src/controller                the controllers of controllers.yaml
src/driver                    one directory for each driver
src/driver/cli                the commands of a program
src/driver/cli/cli.yaml       names, flags and texts of the commands
src/driver/grpc               a gRPC server
src/driver/lsp                a language server
src/driver/lsp/lsp.yaml       files, events and actions of the language server
src/driver/rest               a REST server
src/driver/timer              the calls that a clock starts
src/driver/timer/timers.yaml  timers and the methods they call
src/driver/tui                a terminal interface
src/driver/tui/tui.yaml       screens and keys of the terminal interface
src/driver/udp                a UDP server
src/driver/NAME               a driver written by a person, for an input that no generator covers
src/port                      the traits that adapters implement
src/types                     plain data
src/util                      pure functions for several places
```

A crate has only the drivers and the spec files that it needs. A directory with one `forge-dev.yaml` is a cell, and one generator fills it. The platform skill explains a cell.

| Layer | Does |
|---|---|
| driver | owns its input and output, such as a socket or a terminal. checks the form of the input. calls a controller |
| controller | holds the business logic. does no I O of its own. reading the time is I O too |
| port | a trait. an adapter implements an adapter port. a controller implements a controller port |
| adapter | talks to one system outside. holds no business logic |
| types | holds data and small conversions. holds no trait and no business logic |
| util | holds pure functions that several places use. a pure function depends only on its input |

Store every port as `Arc<dyn Port + Send + Sync>`.

A person writes these files only.

- The body of a controller in `src/controller/<name>.rs`.
- A pure function or a shared constant in `src/util`.
- The concrete functions of one adapter in `src/adapter/<name>/`.
- A driver in `src/driver/<name>/` for an input that no generator covers.

Every other Rust file is generated and its name starts with `zz_generated`. The files `lib.rs` and `mod.rs` keep their names and carry the header of the generator. Never edit a generated file.

## Direction of the layers

Main builds every struct and passes it to the constructor that asks for its port.

```
adapter port     AccountStore       is passed to a controller
controller port  AccountController  is passed to a driver
types            Account            every layer except util can use them
util             trim_line_ends     every layer can use it
```

| Layer | May use | Must not use |
|---|---|---|
| util | other functions in util | every other layer, every function that reads or changes something outside |
| types | other types, util | every other layer |
| port | types, util | controller struct, adapter, driver |
| adapter | types, util, adapter ports | another adapter, controller, driver |
| controller | types, util, adapter ports | adapter, driver |
| driver | types, util, controller ports | another driver, adapter, adapter port, controller struct |
| main | every layer | main holds no business logic |

The rule for a driver has no exception. Test code follows the same table as the layer it tests.

- A controller names the port `AccountStore` and never the adapter `AccountSqliteStore`. A test can then pass a mock of the port, and main can choose another adapter.
- A controller reads the time through a clock port.
- A controller names no protocol. The driver turns HTTP, gRPC or a command line into types, and the driver turns the answer back.
- Two drivers can call the same controller method. Logic that two drivers need belongs in a controller.
- A driver reaches everything outside its own input and output through a controller. For example, a timer driver calls a controller to clean up old accounts. The controller decides which accounts are old and calls the adapter port `AccountStore`. The adapter behind the port deletes the rows in the database.

A login check shows the split.

| Layer | Work |
|---|---|
| driver | reads the ticket from the HTTP header, as a middleware does. answers 401 when the controller refuses |
| controller | `AuthenticationController` answers which account the ticket belongs to |
| adapter | implements the port `TicketVerifier` and asks the service that stores the tickets |

A UDP datagram carries no ticket. The first datagram of a session carries a secret, and the port kind `verifyToken` compares the secret in constant time inside its adapter. A controller never compares a secret itself.

```yaml
# controllers.yaml
types:
  Entry:
    sessionId: bytes
    secret: string
  Guest:
    greeting: string
  Welcome:
    greeting: string
controllers:
  Session:
    ports:
      - kind: verifyToken
        name: EntryVerifier
        adapters:
          - secret
        spec:
          subject: Guest
    methods:
      open:
        input: Entry
        answer: Welcome
errors:
  secretIsWrong:
    kind: authentication
    message: the secret is wrong
```

The type under `subject` holds what the program knows about the owner of the secret. The secret and each field of this type are required keys of the configuration.

## Start a crate

The program [`demo/memo`](https://github.com/alexandremahdhaoui/forge-dev-codegen/tree/main/demo/memo) is a complete crate with commands, a REST server, a database and end to end cases. Copy the form of each file from there. Every path of the table starts at the root of the crate.

| File | A person writes |
|---|---|
| `Cargo.toml` | the features of the layers, the `[[bin]]` of the generated main, the `[[example]]` of the cases and each crate. a generator refuses a missing crate by name |
| `clippy.toml` | a symbolic link, made with `ln -s zz_generated_clippy.toml clippy.toml` |
| `controllers.yaml` | types, settings, controllers and errors |
| `wiring.yaml` | the name of the program under `binary`. a tool without a server and without a store needs no other key |
| `forge-dev.yaml` | the generator `hexagonal-rust`, the key `configGenerator`, the list `layout.cells` and the key `wiring.specPath` |
| `src/driver/cli/forge-dev.yaml` | the generator `cli-rust-clap`. the value of `name` equals `binary` |
| `src/driver/cli/cli.yaml` | the commands and their parameters |
| `e2e/forge-dev.yaml` | the generator `vectors-rust` |
| `e2e/cases.yaml` | one case for each command, parameter, error and kind of change |
| `forge.yaml` | one build entry for each `forge-dev.yaml` and the stages of the next table |
| `docs/usage.md` in each directory with a `forge-dev.yaml` | one short page. forge-dev refuses a cell without its page |
| `.gitignore` | the lines `/.envrc`, `/.forge/`, `/build/`, `/target/` and `/tmp/`. `generated-drift` fails when git sees `.forge` |
| `.envrc` | nothing by hand in a workspace with a factory. an empty file outside of a factory |

Write the build entries in this order: every driver and every client first, then the root of the crate, then `e2e`. `hexagonal-rust` reads the manifest that each cell writes. No build entry for the program is needed, because the stage `e2e` builds the program.

Every tool needs the crates anyhow, clap, serde, serde-saphyr, thiserror and mockall. A tool that reads or changes files also needs rustix. A tool that changes files also needs sha2 and serde_json. A tool with concrete functions, a store, a client or a server also needs tokio. Copy the lines and the features from `demo/memo/Cargo.toml`, because the generator names only one missing crate for each build.

| Stage | Runner |
|---|---|
| `lint` | `forge://generic-test-runner` with `cargo clippy --all-targets -- -D warnings` |
| `layers` | `forge://github.com/alexandremahdhaoui/forge-dev-codegen/cmd/layer-check` |
| `goldenpath` | `forge://github.com/alexandremahdhaoui/forge-dev-codegen/cmd/goldenpath-lint` with `layout: rust` under `spec` |
| `forge-lint` | `forge://github.com/alexandremahdhaoui/forge-dev-codegen/cmd/forge-lint` |
| `comments` | `forge://github.com/alexandremahdhaoui/forge-dev-codegen/cmd/no-comment-lint` |
| `unit` | `forge://generic-test-runner` with `cargo test` |
| `e2e` | `forge://generic-test-runner` with the exact text of the stage `e2e` in `demo/memo/forge.yaml`. `forge-lint` accepts no other text |
| `generated` | `forge://github.com/alexandremahdhaoui/forge-dev-codegen/cmd/generated-drift` |

Every crate has all eight stages. Copy the form of a stage from `demo/memo/forge.yaml`. The stage `generated` refuses a forge with another version than the line `github.com/alexandremahdhaoui/forge` in the `go.mod` of forge-dev-codegen.

Forge refuses a new repository without a remote `origin`. The platform skill explains this under "New repository". Clear this with the user before the first `forge build`.

These programs in forge-dev-codegen show the patterns that `demo/memo` does not have.

| Pattern | Program |
|---|---|
| a language server | `demo/lsp-rust` |
| a terminal interface | `demo/tui-rust` |
| concrete functions and `src/util` | `internal/hexrust/testdata/paste` |
| a client of another service, the clock and a driver written by a person | `internal/hexrust/testdata/social` |
| a gRPC server | `internal/grpcrust/testdata/ledger` |
| a UDP server and its client | `internal/udprust/testdata/arena` |

## Add a controller

The file `controllers.yaml` beside `Cargo.toml` declares every controller. The file names no protocol.

```yaml
# controllers.yaml
types:
  OpenChat:
    reference: string
    memberAccountIds:
      list: string
  Chat:
    id: string
    reference: string
stores:
  ChatStore:
    row: Chat
    key: id
    lookups:
      - by:
          - reference
        answers: one
    adapters:
      - sqlite
      - memory
controllers:
  Friend:
    ports:
      - ChatStore
    methods:
      openChat:
        input: OpenChat
        answer: Chat
```

1. Declare the types, the controller, its ports and its methods.
2. Run `forge build`. The generator writes the trait `FriendController`, the struct with its ports and the error type.
3. Write `impl FriendController for FriendControllerImpl` in `src/controller/friend_controller.rs`.
4. Write the test of the method with a mock of each port.

A controller reaches each port through a field of its struct. The names follow from `controllers.yaml`.

| Declared | Name in the code |
|---|---|
| the store `MemoStore` | the field `self.memo_store` and the mock `MockMemoStore` |
| the kind `readFile` with the setting memoDir in the controller `Show` | the function `self.reads.read_file_in_memo_dir` and the mock `MockShowReads` |
| the kind `writeFile` with the setting memoDir in the controller `Write` | the function `changes.write_file_in_memo_dir` of the type `WriteChanges` |
| the error memoIsUnknown | the function `ControllerError::memo_is_unknown` |

This controller of `demo/memo` reads a file first and a store second.

```rust
impl ShowController for ShowControllerImpl {
    fn find(&self, input: Title) -> Result<Memo, ControllerError> {
        let path = format!("{}.txt", input.title);

        if let Some(file) = self.reads.read_file_in_memo_dir(ReadFile { path })? {
            return Ok(Memo {
                id: input.title,
                text: String::from_utf8_lossy(&file.content).into_owned(),
            });
        }

        self.memo_store
            .get(&input.title)?
            .ok_or_else(|| ControllerError::memo_is_unknown(&input.title))
    }
}
```

The files [`show_controller.rs` and `write_controller.rs`](https://github.com/alexandremahdhaoui/forge-dev-codegen/tree/main/demo/memo/src/controller) hold the `use` lines and the tests with mocks. `write_controller.rs` shows a method that changes files.

## Add a setting

A setting is a value that the whole program shares. The generator gives each setting a flag, an environment variable and a key in the config file.

```yaml
# controllers.yaml
settings:
  configFile:
    default: "{homeDir}/.notes.yaml"
  noteDir:
    type: string
    format: directory
    default: "{homeDir}/notes"
    description: Directory of the notes
types:
  Note:
    text: string
controllers:
  Note:
    methods:
      show:
        answer: Note
```

- `format: directory` marks the path of a directory, and `format: program` marks a program to start. The program refuses an empty value for both.
- A default can name another setting, such as `{homeDir}`. The generator adds `homeDir` when a default names it.
- Every program reads a config file without any line in a spec. The default path is `{homeDir}/.config/NAME/config.yaml`.
- The entry `configFile` below `settings` changes the default path of the config file. The entry accepts only the key `default`.
- A parameter of one command belongs in `cli.yaml` and not in `settings`.
- A directory or a program that a port uses is always a setting, even when only one command needs the value. The user then writes `notes show --note-dir DIRECTORY` and not `notes show DIRECTORY`.

## Add a driver

1. Create the directory of the driver, for example `src/driver/rest`. The tree above lists the directory for each protocol.
2. Write `src/driver/rest/forge-dev.yaml` with the generator of the protocol.
3. List the driver under `layout.cells` in the `forge-dev.yaml` beside `Cargo.toml`, and enable the driver in `wiring.yaml`.
4. Name the controller method for each operation of the driver.
5. Run `forge build`.

| Driver | Generator |
|---|---|
| `src/driver/cli` | `cli-rust-clap` |
| `src/driver/grpc` | `grpc-rust-tonic` |
| `src/driver/lsp` | `lsp-rust` |
| `src/driver/rest` | `rest-rust` |
| `src/driver/tui` | `tui-rust` |
| `src/driver/udp` | `udp-rust` |

A session of a UDP server ends after an idle time without a valid datagram, and the default of `max_idle_ms` is 60 seconds. The key `goodbye` under `layout` names the rpc that ends a session at once. A generated client with the key `hello` sends a heartbeat when the client sent nothing for a third of the idle time. The [usage page of `udp-rust`](https://github.com/alexandremahdhaoui/forge-dev-codegen/blob/main/cmd/udp-rust/docs/usage.md) explains all three.

Ask the user before you write a driver by hand. A driver must not read a file, start a program or read the clock, and `layer-check` refuses these calls in every driver.

## Add a language server

A language server shows mistakes and suggestions in an editor. The keys of the files stand in an OpenAPI document, and `lsp.yaml` names the files and the controller method behind each event.

```yaml
# lsp.yaml
documents:
  menu:
    files:
      - menu.yaml
    schema: Menu
    calls:
      check: Menu.checkDocument
```

1. Describe the keys of the files in an OpenAPI document in `api`. The server marks a wrong key, offers the allowed keys and jumps to a definition without any code of the program.
2. Name a method below `calls` only for a rule that no schema can describe.
3. List the driver under `layout.cells`. The driver gets no entry in `wiring.yaml`, because the command `lsp` of the program starts the server. The program needs the driver `src/driver/cli`.
4. Write one case with the key `editor` in `e2e/cases.yaml` for each event and each action.

The program also gets the command `check DIRECTORY`. The command prints the same findings as the server for one project and ends with exit code 1 when a finding exists. Never write a command `check` in `cli.yaml` beside a language server.

A plugin for Neovim is a second cell of `lsp-rust` with `language: lua` in the repository of the plugin. The cell reads the same `lsp.yaml`.

## Add a port and an adapter

Choose the first row that fits.

| Need | Do |
|---|---|
| rows in a database | declare a store under `stores` in `controllers.yaml` |
| a file, a program, the clock, git or a cron table | name the port kind under `ports` of the controller, for example `readFile` or `readClock` |
| a check of a secret or of a signed token | name the port kind `verifyToken` under `ports` of the controller |
| another service | create a client cell such as `src/adapter/identity_client`. the generator of the protocol writes a client there, because the directory of a cell decides what the generator writes |
| another system outside | ask the user. a new port kind in forge-dev-codegen or concrete functions can fit |

A port kind is a ready definition of a port. The generator writes the trait and the adapter of a port kind.

| Port kind | Does |
|---|---|
| `readFile` | reads one file below the directory of a setting. a missing file is an empty answer |
| `readCronTable` | reads the cron table |
| `readClock` | gives the current time and the time since an instant |
| `readConfig` | gives the value of one setting |
| `verifyToken` | checks a secret or a signed token |
| `createUuid`, `countUp` | gives a new id, gives the next number |
| `gitFetch`, `gitBuildCommit`, `gitBuildMerge` | fetches a branch, builds a commit, builds a merge |
| `writeFile` | creates or changes one file below the directory of a setting |
| `writeManagedFile`, `removeManagedFile` | changes or removes a file, and refuses a file that the program did not write |
| `writeCronTable` | changes the cron table |
| `gitClone`, `gitMoveBranch`, `gitPush` | clones a repository, moves a branch, pushes a commit |
| `runProgram` | starts a program |

The kinds from `writeFile` to `runProgram` change something outside. A method that uses one of them carries `changes: true` and has no `answer`, and only a command can call such a method. The controller fills a list of changes and performs nothing. The command prints the list, asks `Perform this change? [y/N]` and performs the list after a yes. The flag `--force` skips the question. A command with the key `preview` prints the list of another command and changes nothing. The case in `e2e/cases.yaml` answers the question with `stdin: "y\n"`.

No port kind lists the files of a directory. A concrete function may call `std::fs::read_dir`, and the controller then reads each file through `readFile`. Both need the same directory. Declare the directory as a setting such as sourceDir, name the setting in `readFile`, and give the directory in the `config` of the adapter the default `"{sourceDir}"`.

The port kind `runConcreteFunctions` generates an adapter around functions that a person writes. A concrete function is the Rust code of one declared method.

```yaml
# controllers.yaml
types:
  Typed:
    text: string
controllers:
  Paste:
    ports:
      - kind: runConcreteFunctions
        name: Clipboard
        adapters:
          - system
        spec:
          methods:
            - name: read
              answers:
                optional: string
            - name: write
              takes:
                - name: text
                  type: string
          system:
            config:
              waitMs:
                type: integer
                default: 100
                description: How long the adapter waits for the clipboard
    methods:
      paste:
        answer: Typed
```

- `takes` and `answers` use the same words as the block `types`, such as `string`, `integer`, the name of a type, and the keys `list`, `map` and `optional`.
- `config` holds the values that `open` receives. A value uses the same words as the block `settings`, with `format: directory` and `format: program` too.
- The key `target` beside `config` limits an adapter to `linux`, `macos` or `windows`.

The adapter of this example stands in `src/adapter/clipboard_system/`.

| File | Holds |
|---|---|
| `mod.rs` | generated code. other layers reach the adapter only through its port |
| `adapter.rs` | the struct with everything the adapter keeps between two calls. each field starts with `pub(super)` |
| `open.rs` | the function `open`, which takes the config and builds the struct once at the start |
| `read.rs` | one declared function. each declared function has its own file |

The file `write.rs` of this example shows the `use` lines. `locked` is a helper function in `locked.rs`.

```rust
use super::locked::locked;
use super::ClipboardSystem;
use crate::port::failure::Cause;

pub fn write(adapter: &ClipboardSystem, text: &str) -> Result<(), Cause> {
    locked(adapter)?
        .set_text(text)
        .map_err(|error| Cause::of("writing the clipboard", error))
}
```

A missing file or a wrong signature stops the build. The message prints the path and the expected code. The [usage page of `hexagonal-rust`](https://github.com/alexandremahdhaoui/forge-dev-codegen/blob/main/cmd/hexagonal-rust/docs/usage.md) lists the Rust type for each word of `takes` and `answers`.

A helper function on the struct starts with `pub(super) fn`. A concrete function must not read a file, change a file or start a program. A controller does this work through a port kind. `layer-check` finds the functions of the standard library, and nobody but a reviewer finds a file that a library changes.

Name an adapter after the system it talks to, such as `sqlite`, `memory` or `ses`. An adapter that needs business logic must become its own service with its own spec and repo, even with one consumer.

## What belongs in types and util

A type holds data. A controller decides what happens with the data. The left column of the table holds no business logic, so a generator can write it into `types`.

| No business logic | Business logic, belongs in a controller |
|---|---|
| a struct, an enum, a constant | a rule of the product, such as `may_join` |
| a constructor, a getter, a setter | a decision that follows a product rule, such as `can_trade`, even when every fact is a field of one struct |
| a conversion of the same data, such as `parse`, `as_str`, `encode`, `decode`. `parse` may refuse a malformed value | a calculation that follows a product rule, such as `discounted_price` |
| a simple fact about its own fields, such as `is_empty`, `width`, a plain sum, or `is_expired` with a time from the caller | the choice of the next step, such as `next_state` |

A function that several places need and that knows no type of the program belongs in `util`. A constant that two controllers need belongs in `util` too.

`hexagonal-rust` writes every file in `src/types` and mounts no file of a person there, so a file that you add never compiles. Declare a type in `controllers.yaml`. Write a function about one type in the controller that uses the type.

Ask this question before you write a function in `util`: would a new product rule change the code of this function? Write the function in a controller when the answer is yes.

No gate finds business logic in `util`. The builder and the reviewer read every function there.

## Steps

1. Change the spec. A path, a schema, a proto file or a vector changes in the spec repo. A method or a type of a controller changes in `controllers.yaml`.
2. Regenerate every consumer. `forge build`. Never edit a generated file.
3. Write the body the compiler demands. Nothing else.
4. Write the test for that body. Mock each port with `mockall::automock`. Name the test as a sentence. `an_expired_ticket_never_reaches_the_account_store`.
5. Errors nest with `#[source]`. Wrap with the action in present participle and the identifier. `main` walks the chain.
6. `forge test-all` in every touched repo. Then `forge test run e2e` in the e2e repo.

## Gates

| Gate | Refuses |
|---|---|
| `goldenpath-lint` | a file in the wrong place, a driver that uses another driver, an adapter that uses another adapter, a function in `util` that is not pure, an adapter that no generator wrote, and the known ways around `layer-check` |
| `layer-check` | a layer that uses a layer it must not know, and a driver or a concrete function that does the work of a port kind |
| clippy | a function of input or output in a controller, a port, a type or `util`. The list stands in `zz_generated_clippy.toml` |
| `forge-lint` | a crate without a stage for `layer-check` or `goldenpath-lint`, and a command, an event of the editor or an action without an end to end case |
| `no-comment-lint` | a comment |
| `generated-drift` | a generated file that differs from the output of its generator |

The lint stage only reports. Formatting belongs to `forge build`. Never run `cargo fmt` in a crate with generated files, because `cargo fmt` rewrites the generated files too. Format each file that a person wrote with `rustfmt --edition 2021 src/controller/show_controller.rs`.

The program `rust-check` shows the findings of `goldenpath-lint`, `layer-check` and clippy in the editor after each save.

A message of `goldenpath-lint` names the right place and the repair. If a gate fails, fix the shape, never the gate.

## Where to look

Source first. Docs are stale. Fetch and read at `origin/main`.

- The generators and the linters: `github.com/alexandremahdhaoui/forge-dev-codegen`. Each engine has a directory in `cmd` with a usage page. Read the usage page of a generator before you write its spec file.
- The list of directories: `internal/goldenpath/layout.go` in the same repo.
- The port kinds: `internal/portkinds` in the same repo.

## Never

- A comment. Rename or extract instead.
- A hand written test at a boundary. Add a vector.
- A second declaration file. The spec is the only source.
- Relaxing an assertion to go green. Fix the spec or the mapping.
