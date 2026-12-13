defmodule ParlorTricks.Native do
  @moduledoc """
  NIF bindings to the Rust game engines in `native/tricksterstable_nif`.

  Game state is an opaque JSON string owned by the engine. Use the game modules
  (e.g. `ParlorTricks.Games.Torchlit`) rather than calling these directly.
  """
  use Rustler, otp_app: :parlor_tricks, crate: "tricksterstable_nif"

  def torchlit_new(_human_seats), do: :erlang.nif_error(:nif_not_loaded)
  def torchlit_status(_state), do: :erlang.nif_error(:nif_not_loaded)
  def torchlit_view(_state, _seat), do: :erlang.nif_error(:nif_not_loaded)
  def torchlit_apply_move(_state, _seat, _move), do: :erlang.nif_error(:nif_not_loaded)
  def torchlit_ai_move(_state, _iterations, _threads), do: :erlang.nif_error(:nif_not_loaded)

  def hearts_new(_num_players, _human_seats), do: :erlang.nif_error(:nif_not_loaded)
  def hearts_status(_state), do: :erlang.nif_error(:nif_not_loaded)
  def hearts_view(_state, _seat), do: :erlang.nif_error(:nif_not_loaded)
  def hearts_apply_move(_state, _seat, _move), do: :erlang.nif_error(:nif_not_loaded)
  def hearts_ai_move(_state, _iterations, _threads), do: :erlang.nif_error(:nif_not_loaded)
end
