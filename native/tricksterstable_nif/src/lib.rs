/*
Erlang NIF bindings for the game engines.

Game state is passed back and forth as an opaque JSON string so the Elixir side
never needs to know game rules: it stores the state, asks for per-player views
and legal moves, and applies moves.
*/

use serde::{de::DeserializeOwned, Serialize};
use tricksterstable_rs::games::hearts::{self, HeartsGame};
use tricksterstable_rs::games::torchlit::{get_mcts_move_with_threads, TorchlitGame};

fn load<T: DeserializeOwned>(state: &str) -> Result<T, String> {
    serde_json::from_str(state).map_err(|e| format!("invalid state: {}", e))
}

fn dump<T: Serialize>(value: &T) -> Result<String, String> {
    serde_json::to_string(value).map_err(|e| e.to_string())
}

// New game where the given seats (0-3) are human and the others are CPU players
#[rustler::nif]
fn torchlit_new(human_players: Vec<usize>) -> Result<String, String> {
    if let Some(p) = human_players.iter().find(|p| **p > 3) {
        return Err(format!("invalid seat: {}", p));
    }
    let mut game = TorchlitGame::new_with_human_players(human_players);
    // Animations are built for the mobile app; clients render from views instead
    game.no_changes = true;
    dump(&game)
}

// {current_player, winner, current_player_is_human, trick_count}
#[rustler::nif]
fn torchlit_status(state: String) -> Result<(usize, Option<usize>, bool, usize), String> {
    let game = load::<TorchlitGame>(&state)?;
    Ok((
        game.current_player,
        game.winner,
        game.is_human(game.current_player),
        game.trick_count,
    ))
}

// JSON view of the game for one player, with hidden information removed
#[rustler::nif]
fn torchlit_view(state: String, player: usize) -> Result<String, String> {
    if player > 3 {
        return Err(format!("invalid seat: {}", player));
    }
    let game = load::<TorchlitGame>(&state)?;
    dump(&game.view_for(player))
}

#[rustler::nif]
fn torchlit_apply_move(state: String, player: usize, action: i32) -> Result<String, String> {
    let mut game = load::<TorchlitGame>(&state)?;
    game.try_apply_move(player, action)?;
    dump(&game)
}

// Runs an ISMCTS search for the current player. This can take a while so it runs
// on a dirty scheduler; call it from a Task rather than inline in a GenServer.
#[rustler::nif(schedule = "DirtyCpu")]
fn torchlit_ai_move(state: String, iterations: usize, threads: usize) -> Result<i32, String> {
    let game = load::<TorchlitGame>(&state)?;
    if game.winner.is_some() {
        return Err("game is over".to_string());
    }
    let threads = threads.clamp(1, iterations.max(1));
    Ok(get_mcts_move_with_threads(
        &game,
        iterations.max(threads) as i32,
        threads,
    ))
}

// New game for 3 or 4 players where the given seats are human and the others are CPU players
#[rustler::nif]
fn hearts_new(num_players: usize, human_players: Vec<usize>) -> Result<String, String> {
    if !(3..=4).contains(&num_players) {
        return Err("Hearts is for 3 or 4 players".to_string());
    }
    if let Some(p) = human_players.iter().find(|p| **p >= num_players) {
        return Err(format!("invalid seat: {}", p));
    }
    dump(&HeartsGame::new_with_human_players(
        num_players,
        human_players,
    ))
}

// {current_player, winner, current_player_is_human, trick_count}
#[rustler::nif]
fn hearts_status(state: String) -> Result<(usize, Option<usize>, bool, usize), String> {
    let game = load::<HeartsGame>(&state)?;
    Ok((
        game.current_player,
        game.winner,
        game.is_human(game.current_player),
        game.trick_count,
    ))
}

// JSON view of the game for one player, with hidden information removed
#[rustler::nif]
fn hearts_view(state: String, player: usize) -> Result<String, String> {
    let game = load::<HeartsGame>(&state)?;
    if player >= game.num_players {
        return Err(format!("invalid seat: {}", player));
    }
    dump(&game.view_for(player))
}

#[rustler::nif]
fn hearts_apply_move(state: String, player: usize, action: i32) -> Result<String, String> {
    let mut game = load::<HeartsGame>(&state)?;
    if player >= game.num_players {
        return Err(format!("invalid seat: {}", player));
    }
    game.try_apply_move(player, action)?;
    dump(&game)
}

#[rustler::nif(schedule = "DirtyCpu")]
fn hearts_ai_move(state: String, iterations: usize, threads: usize) -> Result<i32, String> {
    let game = load::<HeartsGame>(&state)?;
    if game.winner.is_some() {
        return Err("game is over".to_string());
    }
    let threads = threads.clamp(1, iterations.max(1));
    Ok(hearts::get_mcts_move(
        &game,
        iterations.max(threads) as i32,
        threads,
    ))
}

rustler::init!("Elixir.ParlorTricks.Native");
