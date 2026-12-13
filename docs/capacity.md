# Capacity: what one room costs

Rough numbers to size a server and pick `MAX_ROOMS`. Measured on 2026-12-13
with `mix run scripts/measure_capacity.exs`, on a 32-core development machine,
with the production CPU settings from `config/config.exs`:
1000 search iterations on 2 threads per CPU move, 700 ms delay before each
CPU move. Rerun the script on your own hardware to check.

## Where state lives

- Each room is a `GenServer` (`lib/parlor_tricks/room.ex`) holding the
  engine's game as a JSON string, in memory only. Restarting or redeploying
  ends every game.
- The Rust engine (NIF) is stateless: every call takes the JSON, rebuilds the
  game, and returns JSON.
- CPU moves run in a background task on a copy of the state, on the VM's
  dirty CPU schedulers (one per core). Extra searches queue rather than block
  the VM.
- A room closes once nobody has been connected for `room_idle_ms` (30
  minutes). One player dropping doesn't end a game: their seat is kept and
  they can rejoin from the same browser, but the game waits on their turn
  until they do.

## Measurements

| | Torchlit | Hearts |
|---|---|---|
| Time for one CPU move | ~18 ms (16–24) | ~4 ms |
| Core time for one CPU move (2 threads) | ~36 ms | ~8 ms |
| Room process memory, in the lobby | ~3 KB | ~3 KB |
| Room process memory, during a game | ~11 KB | ~11 KB |
| Saved game state (JSON) | ~4 KB | ~3 KB |

Only the first 12 CPU moves from the deal were timed, so treat these as rough.

## CPU

- CPUs wait at least 0.7 s before each move, so a room makes at most about
  1.4 CPU moves per second, when only CPUs are playing.
- Worst case per room: about 5% of one core for Torchlit, about 1% for
  Hearts. Games with humans spend most of their time waiting for people, so
  the real average is well below that.
- These cores are fast; a typical cloud vCPU may be 2–3× slower. Rough
  budget: 1 vCPU for about 10 Torchlit rooms going flat out, or about 50
  Hearts rooms. With human players, several times more.
- Search cost scales with `iterations` in the `:ai` config. Fewer iterations
  make CPUs cheaper and weaker.

## Memory

- Rooms are tiny: 200 rooms take under 3 MB.
- What actually uses memory is the server's baseline (roughly 100–150 MB) and
  one LiveView process per connected browser tab (estimated 50–200 KB each,
  not measured).
- Example: 200 full rooms with 4 tabs each is around 100–150 MB on top of
  the baseline.

## Sizing `MAX_ROOMS`

- 1–2 vCPUs with 512 MB–1 GB RAM is plenty. With `MAX_ROOMS=200`, memory is
  never the limit.
- CPU is the only real limit: about 20–40 rooms per vCPU stays safe even if a
  large share of rooms are CPU-only games running flat out.
- The cap is per node. A cluster gets one cap per node.

## Known risks without login

- Bots can fill every room slot. The server stays up, but real players are
  turned away until rooms close (up to 30 minutes).
- A bot can start a game alone and leave: the CPUs keep playing with nobody
  watching, and the room counts against the cap.

Fixes that would help, roughly in order of value for effort:

1. Pause CPUs when no human is connected (abandoned games cost nothing).
2. Close lobbies that never start after about 5 minutes.
3. Cap concurrent CPU searches globally, e.g. at the number of cores.
4. Limit rooms per IP address, and rate-limit room creation (in the app or at
   the proxy).
