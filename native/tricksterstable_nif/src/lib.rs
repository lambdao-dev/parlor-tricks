/*
Erlang NIF bindings for the game engines.

Every game in the engine's room registry (tricksterstable_rs::room::ROOM_GAMES)
is available here by its id, with no per-game code. Game state is passed back
and forth as an opaque JSON string so the Elixir side never needs to know game
rules: it stores the state, asks for per-player views and legal moves, and
applies moves.
*/

use tricksterstable_rs::room::{room_game, RoomEngine, ROOM_GAMES};

fn engine(game_id: &str) -> Result<&'static dyn RoomEngine, String> {
    room_game(game_id).ok_or_else(|| format!("unknown game: {}", game_id))
}

// [{id, name, player_counts}] for every game that can be played in a room
#[rustler::nif]
fn games() -> Vec<(&'static str, &'static str, Vec<usize>)> {
    ROOM_GAMES
        .iter()
        .map(|g| (g.id(), g.name(), g.player_counts().to_vec()))
        .collect()
}

// New game where the given seats are human and the others are CPU players
#[rustler::nif]
fn new_game(game_id: &str, num_players: usize, human_seats: Vec<usize>) -> Result<String, String> {
    engine(game_id)?.new_game(num_players, human_seats)
}

// {current_player, winner, current_player_is_human, trick_count}
#[rustler::nif]
fn status(game_id: &str, state: &str) -> Result<(usize, Option<usize>, bool, usize), String> {
    let s = engine(game_id)?.status(state)?;
    Ok((
        s.current_player,
        s.winner,
        s.current_is_human,
        s.trick_count,
    ))
}

// JSON view of the game for one player, with hidden information removed
#[rustler::nif]
fn view(game_id: &str, state: &str, seat: usize) -> Result<String, String> {
    engine(game_id)?.view(state, seat)
}

#[rustler::nif]
fn apply_move(game_id: &str, state: &str, seat: usize, action: i32) -> Result<String, String> {
    engine(game_id)?.apply_move(state, seat, action)
}

// Runs an ISMCTS search for the current player. This can take a while so it runs
// on a dirty scheduler; call it from a Task rather than inline in a GenServer.
#[rustler::nif(schedule = "DirtyCpu")]
fn ai_move(game_id: &str, state: &str, iterations: usize, threads: usize) -> Result<i32, String> {
    engine(game_id)?.ai_move(state, iterations, threads)
}

rustler::init!("Elixir.ParlorTricks.Native");
