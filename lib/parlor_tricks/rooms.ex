defmodule ParlorTricks.Rooms do
  @moduledoc "Creating and finding rooms by their share code."

  alias ParlorTricks.{Game, Room}

  # No 0/O or 1/I so codes are easy to read out loud
  @alphabet ~c"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  @code_length 5

  @doc """
  Starts a room and returns its code. Fails with `:too_many_rooms` when the
  room supervisor is at its `max_children` limit (see `:max_rooms` config).

  Options:

    * `:players` - how many seats the room starts with (one of the game's
      player counts; defaults to the largest). The host can still change it
      in the lobby.
    * `:supervisor` - the room supervisor (for tests)
  """
  def create(game_id, opts \\ []) do
    supervisor = Keyword.get(opts, :supervisor, ParlorTricks.RoomSupervisor)
    players = Keyword.get(opts, :players)

    with {:ok, game} <- fetch_game(game_id),
         :ok <- check_players(game, players) do
      start(supervisor, game_id, players)
    end
  end

  defp fetch_game(game_id) do
    with :error <- Game.fetch(game_id), do: {:error, :unknown_game}
  end

  defp check_players(_game, nil), do: :ok

  defp check_players(game, players) do
    if players in game.player_counts, do: :ok, else: {:error, :unsupported_player_count}
  end

  defp start(supervisor, game_id, players) do
    code = generate_code()

    case DynamicSupervisor.start_child(supervisor, {Room, {code, game_id, players}}) do
      {:ok, _pid} -> {:ok, code}
      {:error, {:already_started, _pid}} -> start(supervisor, game_id, players)
      {:error, :max_children} -> {:error, :too_many_rooms}
      error -> error
    end
  end

  def exists?(code), do: Registry.lookup(ParlorTricks.RoomRegistry, code) != []

  def normalize_code(code), do: code |> String.trim() |> String.upcase()

  defp generate_code do
    for _ <- 1..@code_length, into: "", do: <<Enum.random(@alphabet)>>
  end
end
