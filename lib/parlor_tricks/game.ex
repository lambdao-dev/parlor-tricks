defmodule ParlorTricks.Game do
  @moduledoc """
  A game backed by the Rust engine.

  Every game the engine lists in its room registry (`ROOM_GAMES` in
  `vendor/tricksterstable-rs/src/room.rs`) is available here, with no code per
  game. All rules live in the engine: a room only needs to know how many seats
  a game has, whose turn it is, and how to get views and apply moves.

  Views are the engine's per-player JSON for the game, plus a game-independent
  summary under `"table"` (hand, trick, scores, labelled legal moves) that the
  fallback board renders for games without a board of their own.
  """

  alias ParlorTricks.Native

  @enforce_keys [:id, :name, :player_counts]
  defstruct [:id, :name, :player_counts]

  @type t :: %__MODULE__{id: String.t(), name: String.t(), player_counts: [pos_integer()]}
  @type state :: String.t()
  @type seat :: non_neg_integer()
  @type status :: %{
          current_seat: seat,
          # The game has ended (a solo game can end with no winner)
          game_over: boolean,
          current_is_human: boolean,
          # Tricks completed so far, so the room can pause after each one
          trick_count: non_neg_integer
        }

  @doc "Every playable game, in the engine's order. Player counts are ascending."
  @spec all() :: [t]
  def all do
    for {id, name, player_counts} <- Native.games() do
      %__MODULE__{id: id, name: name, player_counts: player_counts}
    end
  end

  @spec fetch(String.t()) :: {:ok, t} | :error
  def fetch(game_id) do
    case Enum.find(all(), &(&1.id == game_id)) do
      nil -> :error
      game -> {:ok, game}
    end
  end

  @spec new(t, pos_integer, [seat]) :: {:ok, state} | {:error, String.t()}
  def new(%__MODULE__{id: id}, num_players, human_seats),
    do: Native.new_game(id, num_players, human_seats)

  @spec status(t, state) :: {:ok, status} | {:error, String.t()}
  def status(%__MODULE__{id: id}, state) do
    with {:ok, {current_seat, game_over, current_is_human, trick_count}} <-
           Native.status(id, state) do
      {:ok,
       %{
         current_seat: current_seat,
         game_over: game_over,
         current_is_human: current_is_human,
         trick_count: trick_count
       }}
    end
  end

  @spec view(t, state, seat) :: {:ok, map} | {:error, String.t()}
  def view(%__MODULE__{id: id}, state, seat) do
    with {:ok, json} <- Native.view(id, state, seat) do
      {:ok, Jason.decode!(json)}
    end
  end

  @spec apply_move(t, state, seat, integer) :: {:ok, state} | {:error, String.t()}
  def apply_move(%__MODULE__{id: id}, state, seat, move),
    do: Native.apply_move(id, state, seat, move)

  @spec ai_move(t, state, pos_integer, pos_integer) :: {:ok, integer} | {:error, String.t()}
  def ai_move(%__MODULE__{id: id}, state, iterations, threads),
    do: Native.ai_move(id, state, iterations, threads)
end
