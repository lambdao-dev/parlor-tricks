defmodule ParlorTricks.Games.Hearts do
  @moduledoc "Hearts (3 or 4 players) via the Rust engine."
  @behaviour ParlorTricks.Game

  alias ParlorTricks.Native

  # Special moves while passing (see CONFIRM_PASS / UNDO_PASS in the engine)
  def confirm_pass, do: -2
  def undo_pass, do: -3

  @impl true
  def name, do: "Hearts"

  @impl true
  def player_counts, do: [3, 4]

  @impl true
  def new(num_players, human_seats), do: Native.hearts_new(num_players, human_seats)

  @impl true
  def status(state) do
    with {:ok, {current_seat, winner, current_is_human, trick_count}} <-
           Native.hearts_status(state) do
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
    with {:ok, json} <- Native.hearts_view(state, seat) do
      {:ok, Jason.decode!(json)}
    end
  end

  @impl true
  def apply_move(state, seat, move), do: Native.hearts_apply_move(state, seat, move)

  @impl true
  def ai_move(state, iterations, threads), do: Native.hearts_ai_move(state, iterations, threads)
end
