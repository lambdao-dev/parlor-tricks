defmodule ParlorTricks.Games.Torchlit do
  @moduledoc "Torchlit (4 players) via the Rust engine."
  @behaviour ParlorTricks.Game

  alias ParlorTricks.Native

  # Special moves during the spawn monsters step (see CONFIRM_SPAWN / UNDO_SPAWN in the engine)
  def confirm_spawn, do: -2
  def undo_spawn, do: -3

  @impl true
  def name, do: "Torchlit"

  @impl true
  def player_counts, do: [4]

  @impl true
  def new(4, human_seats), do: Native.torchlit_new(human_seats)

  @impl true
  def status(state) do
    with {:ok, {current_seat, winner, current_is_human, trick_count}} <-
           Native.torchlit_status(state) do
      {:ok,
       %{
         current_seat: current_seat,
         winner: winner,
         current_is_human: current_is_human,
         trick_count: trick_count
       }}
    end
  end

  @impl true
  def view(state, seat) do
    with {:ok, json} <- Native.torchlit_view(state, seat) do
      {:ok, Jason.decode!(json)}
    end
  end

  @impl true
  def apply_move(state, seat, move), do: Native.torchlit_apply_move(state, seat, move)

  @impl true
  def ai_move(state, iterations, threads), do: Native.torchlit_ai_move(state, iterations, threads)
end
