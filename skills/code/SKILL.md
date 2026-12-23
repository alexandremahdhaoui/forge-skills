---
name: code
description: This skill should be used for any change inside a repo. A spec change, a new endpoint, a proto, a layer, an adapter, a controller, a driver, a type, a test, a bug fix, a gate failure. Use it whenever code or a spec is about to be written or edited, even a one line fix, even when the user gives exact instructions.
version: 0.2.0
---

# Code

Change the spec first. Generate. Write only a decision. Test the decision. Run the gates.

## Shape

One crate per service. Five layers under `src`. A transport is a cell under `src` with the same five layers one level down. The platform skill says the layout of a cell.

```
main -> driver -> controller port <- controller -> adapter port <- adapter
types: every layer can use them
```

| Layer | Does |
|---|---|
| driver | owns its input and output, such as a socket or a terminal. checks the form of the input. calls a controller |
| controller | holds the business logic. does no I O of its own. reading the time is I O too |
| port | a trait. an adapter implements an adapter port. a controller implements a controller port |
| adapter | talks to one system outside. holds no business logic |
| types | holds data and small conversions. holds no trait and no business logic |

Store every port as `Arc<dyn Port + Send + Sync>`.

The generator writes the trait, the struct with its ports and `new`, and a `mod <name>;` line in the layer `mod.rs`. A person writes `impl Trait for Struct` in `src/<cell>/controller/<name>.rs`. A missing file, method or impl is a compile error with a name.

A person writes two things only: the body of a controller and a small helper in `types`. The generator writes every adapter. An adapter that a person makes completely by hand is refused. Every other path is `zz_generated`. A module root is the one exception. `lib.rs` and every `mod.rs` carry the generated header instead.

Name an adapter after the system it talks to, such as `sqlite`, `memory` or `ses`. An adapter that needs business logic must become its own service with its own spec and repo, even with one consumer.

## Direction of ports

Main builds every struct and passes it to the constructor that asks for its port.

```
adapter port     AccountStore       is passed to a controller
controller port  AccountController  is passed to a driver
types            Account            every layer can use them
```

| Layer | May use | Must not use |
|---|---|---|
| types | other types | every other layer |
| port | types | controller struct, adapter, driver |
| adapter | types, adapter ports | another adapter, controller, driver |
| controller | types, adapter ports | adapter, driver |
| driver | types, controller ports | adapter, adapter port, controller struct |
| main | every layer | main holds no business logic |

The rule for a driver has no exception. Test code follows the same table as the layer it tests.

- A controller names the port `AccountStore` and never the adapter `AccountSqliteStore`. A test can then pass a mock of the port, and main can choose another adapter.
- A controller reads the time through a clock port.
- A controller names no protocol. The driver turns HTTP, gRPC or a command line into types, and it turns the answer back.
- A driver reaches everything outside its own input and output through a controller. For example, a timer driver calls a controller to clean up old accounts. The controller decides which accounts are old and calls the adapter port `AccountStore`. The adapter behind the port deletes the rows in the database.

A login check shows the split.

| Layer | Work |
|---|---|
| driver | reads the ticket from the HTTP header, as a middleware does. answers 401 when the controller refuses |
| controller | `AuthenticationController` answers which account the ticket belongs to |
| adapter | implements the port `TicketVerifier` and asks the service that stores the tickets |

## What belongs in types

A type holds data. A controller decides what happens with the data.

| Belongs in types | Belongs in a controller |
|---|---|
| a struct, an enum, a constant | a rule of the product, such as `may_join` |
| a constructor, a getter, a setter | a decision that follows a product rule, such as `can_trade`, even when every fact is a field of one struct |
| a conversion of the same data, such as `parse`, `as_str`, `encode`, `decode`. `parse` may refuse a malformed value | a calculation that follows a product rule, such as `discounted_price` |
| a simple fact about its own fields, such as `is_empty`, `width`, a plain sum, or `is_expired` with a time from the caller | the choice of the next step, such as `next_state` |

Ask this question before you write a function in `types`: would a new product rule change the code of this function? Write the function in a controller when the answer is yes.

No gate finds business logic in `types`. The builder and the reviewer read every function there.

## Steps

1. Change the spec in the spec repo. Schemas. Paths. Proto. Vectors.
2. Regenerate every consumer. `forge build`. Never edit a generated file.
3. Write the body the compiler demands. Nothing else.
4. Write the test for that body. Mock each port with `mockall::automock`. Name the test as a sentence. `an_expired_ticket_never_reaches_the_account_store`.
5. Errors nest with `#[source]`. Wrap with the action in present participle and the identifier. `main` walks the chain.
6. `forge test-all` in every touched repo. Then `forge test run e2e` in the e2e repo.

## Gates

`Cargo.toml` denies clippy `disallowed_methods` and `disallowed_types` crate wide. The generated adapter and driver `mod.rs` allow them. goldenpath-lint stops an I O crate in controller, port and types and a file no generated `mod.rs` reaches. forge-lint stops `use crate::adapter` in controller and driver. no-comment-lint stops a comment. forge-dev refuses a generated path not named `zz_generated` and sweeps stale files. The `generated` stage regenerates and fails on a file that drifted. If a gate fails, fix the shape, never the gate.

## Where to look

Source first. Docs are stale. Fetch and read at `origin/main`.

- The built shape with three transports: `~/workspaces/songe/songe-hello`. `error_chain`: `~/workspaces/golden/golden-rust`.
- Spec, vectors and the int64 divergence: `~/workspaces/golden/golden-spec`.
- The generators: `github.com/alexandremahdhaoui/forge-dev-codegen`, one `cmd/<kind>-<language>-<library>` per cell.

## Never

- A comment. Rename or extract instead.
- A hand written test at a boundary. Add a vector.
- A second declaration file. The spec is the only source.
- Relaxing an assertion to go green. Fix the spec or the mapping.
