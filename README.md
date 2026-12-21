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
- Games so far: Torchlit, Hearts (own boards), and on the plain board:
  Otter (solo); Hotdog and Yokai Septet (2 players); Dealer's Dilemma, Short
  Zoot Suit and Slot Machine Millionaire (3); 3 Tricky Pigs, Cincos Verdes,
  Kaibosh, Kansas City, Pala, Six of VIII, Stick 'Em and Trick or Bid (4).
  Generals and General D support 3–4 players, Cat in the Box 2–5.
  Every game the engine lists in its room registry is playable here
  automatically (see "Adding a game" below). The home page asks for a player
  count first and offers the games that support it.

## Roadmap

Done:

- Turn feedback in every game: highlighted banner and hand when it's your
  turn, "▶ Your turn" in the tab title, and an optional bell (a chime, plus a
  browser notification when the tab is in the background).
- Trick feedback: the winning card is highlighted while a trick is played, and
  a "Last trick" panel flashes up with who took it (Torchlit: who moved, the
  warden and the monsters spawned; Hearts: the points taken).
- Theming: a board sets `data-theme` and uses the `theme-*` colours; themes are
  CSS variable blocks in `assets/css/app.css` (`parlor`, `torchlit`, `hearts`).
- Torchlit visual cues: dungeon points, pawns, your torch's target dungeon,
  seat tags (leads / winning / warden), round results and a rules summary.

Next:

- Check the new feedback in real games and tune it (sizes, colours, timing).
- Animate cards moving (to the trick, to the winner, into dungeons).
- Let players pick a theme, or a light/dark variant per game.

## Adding a game

All of it happens in the engine (`vendor/tricksterstable-rs/src/room.rs`):

1. Implement `RoomGame` for the game: seats and human players, a per-player
   view that hides other players' cards, a `Table` summary (hand, trick,
   scores, labelled legal moves), validated moves and an ISMCTS move.
2. Add it to `ROOM_GAMES`.

Bump the submodule and the game shows up on the home page, played on the
plain board (`ParlorTricksWeb.TableComponents`). A board of its own is
optional: add a component and a `render/1` clause in `RoomLive` for its id.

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

## Deploying

- `MAX_ROOMS` caps how many rooms can exist at once on a node (default 200).
  When it's reached, "New room" shows a "try again later" message. The cap
  counts every room until it closes, i.e. until nobody has been connected for
  `room_idle_ms` (30 minutes).
- Game state lives only in memory: restarting or redeploying ends every game.
- See [docs/capacity.md](docs/capacity.md) for what a room costs in CPU and
  memory, and how to pick `MAX_ROOMS`.
