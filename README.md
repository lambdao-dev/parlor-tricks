# Parlor Tricks

Play trick-taking card games online with friends, in the browser, with CPU
opponents filling any empty seats.

## Objective

- A small Phoenix LiveView app: create a room, share the link, pick seats,
  play. No accounts.
- All game rules and AI live in the Rust engines of
  [tricksterstable-rs](https://github.com/lambdao-dev/tricksterstable-rs) (our fork of dbravender/tricksterstable-rs)
  (ISMCTS opponents). This app only stores opaque game state, asks the
  engine for per-player views and legal moves, and applies moves.
- Games so far: Torchlit, Hearts. New games are added in the engine first,
  then exposed here through the NIF and a board component.

## Layout

- `vendor/tricksterstable-rs` – the engine, as a git submodule
- `native/tricksterstable_nif` – Rustler NIF wrapping the engine
- `lib/`, `assets/`, `test/` – the Phoenix app

## Getting started

```sh
git clone --recurse-submodules <this repo>
# or, in an existing clone:
git submodule update --init

mix setup
mix phx.server   # http://localhost:4000
mix test
```

Rust is pinned by `rust-toolchain.toml` to the engine's toolchain.
