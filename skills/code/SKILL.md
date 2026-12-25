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
- A small helper in `src/types` and a pure function in `src/util`.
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

A missing file or a wrong signature stops the build. The message prints the path and the expected code.

A helper function on the struct starts with `pub(super) fn`. A concrete function must not read a file, change a file or start a program. A controller does this work through a port kind. `layer-check` finds the functions of the standard library, and nobody but a reviewer finds a file that a library changes.

Name an adapter after the system it talks to, such as `sqlite`, `memory` or `ses`. An adapter that needs business logic must become its own service with its own spec and repo, even with one consumer.

## What belongs in types and util

A type holds data. A controller decides what happens with the data.

| Belongs in types | Belongs in a controller |
|---|---|
| a struct, an enum, a constant | a rule of the product, such as `may_join` |
| a constructor, a getter, a setter | a decision that follows a product rule, such as `can_trade`, even when every fact is a field of one struct |
| a conversion of the same data, such as `parse`, `as_str`, `encode`, `decode`. `parse` may refuse a malformed value | a calculation that follows a product rule, such as `discounted_price` |
| a simple fact about its own fields, such as `is_empty`, `width`, a plain sum, or `is_expired` with a time from the caller | the choice of the next step, such as `next_state` |

A function about one type belongs in `types`. A function that several places need and that knows no type of the program belongs in `util`.

Ask this question before you write a function in `types` or in `util`: would a new product rule change the code of this function? Write the function in a controller when the answer is yes.

No gate finds business logic in `types` or in `util`. The builder and the reviewer read every function there.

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

The lint stage only reports. Formatting belongs to `forge build`.

The program `rust-check` shows the findings of `goldenpath-lint`, `layer-check` and clippy in the editor after each save.

A message of `goldenpath-lint` names the right place and the repair. If a gate fails, fix the shape, never the gate.

## Where to look

Source first. Docs are stale. Fetch and read at `origin/main`.

- The generators and the linters: `github.com/alexandremahdhaoui/forge-dev-codegen`. Each engine has a directory in `cmd` with a usage page.
- The list of directories: `internal/goldenpath/layout.go` in the same repo.
- The port kinds: `internal/portkinds` in the same repo.

## Never

- A comment. Rename or extract instead.
- A hand written test at a boundary. Add a vector.
- A second declaration file. The spec is the only source.
- Relaxing an assertion to go green. Fix the spec or the mapping.
