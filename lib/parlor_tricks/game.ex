defmodule ParlorTricks.Game do
  @moduledoc """
  Behaviour for a game backed by one of the Rust engines.

  All rules live in the engine. A room only needs to know how many seats a game
  has, whose turn it is, and how to get views and apply moves.
  """

  @type state :: String.t()
  @type seat :: non_neg_integer()

  @callback name() :: String.t()
  @doc "Supported player counts; the largest is the default."
  @callback player_counts() :: [pos_integer()]
  @callback new(num_players :: pos_integer(), human_seats :: [seat]) ::
              {:ok, state} | {:error, String.t()}
  @callback status(state) ::
              {:ok,
               %{
                 current_seat: seat,
                 winner: seat | nil,
                 current_is_human: boolean,
                 # Tricks completed so far, so the room can pause after each one
                 trick_count: non_neg_integer
               }}
              | {:error, String.t()}
  @callback view(state, seat) :: {:ok, map} | {:error, String.t()}
  @callback apply_move(state, seat, move :: integer) :: {:ok, state} | {:error, String.t()}
  @callback ai_move(state, iterations :: pos_integer, threads :: pos_integer) ::
              {:ok, integer} | {:error, String.t()}

  @games %{"hearts" => ParlorTricks.Games.Hearts, "torchlit" => ParlorTricks.Games.Torchlit}

  def all, do: @games

  def fetch(game_id), do: Map.fetch(@games, game_id)
end
