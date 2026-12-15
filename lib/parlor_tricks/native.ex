defmodule ParlorTricks.Native do
  @moduledoc """
  NIF bindings to the Rust game engines in `native/tricksterstable_nif`.

  Every game in the engine's room registry is reached by its id. Game state is
  an opaque JSON string owned by the engine. Use `ParlorTricks.Game` rather
  than calling these directly.
  """
  use Rustler, otp_app: :parlor_tricks, crate: "tricksterstable_nif"

  def games, do: :erlang.nif_error(:nif_not_loaded)
  def new_game(_game_id, _num_players, _human_seats), do: :erlang.nif_error(:nif_not_loaded)
  def status(_game_id, _state), do: :erlang.nif_error(:nif_not_loaded)
  def view(_game_id, _state, _seat), do: :erlang.nif_error(:nif_not_loaded)
  def apply_move(_game_id, _state, _seat, _move), do: :erlang.nif_error(:nif_not_loaded)
  def ai_move(_game_id, _state, _iterations, _threads), do: :erlang.nif_error(:nif_not_loaded)
end
