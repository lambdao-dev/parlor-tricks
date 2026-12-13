defmodule ParlorTricks.Rooms do
  @moduledoc "Creating and finding rooms by their share code."

  alias ParlorTricks.{Game, Room}

  # No 0/O or 1/I so codes are easy to read out loud
  @alphabet ~c"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  @code_length 5

  @doc """
  Starts a room and returns its code. Fails with `:too_many_rooms` when the
  room supervisor is at its `max_children` limit (see `:max_rooms` config).
  """
  def create(game_id, supervisor \\ ParlorTricks.RoomSupervisor) do
    with {:ok, _game} <- Game.fetch(game_id) do
      code = generate_code()

      case DynamicSupervisor.start_child(supervisor, {Room, {code, game_id}}) do
        {:ok, _pid} -> {:ok, code}
        {:error, {:already_started, _pid}} -> create(game_id, supervisor)
        {:error, :max_children} -> {:error, :too_many_rooms}
        error -> error
      end
    else
      :error -> {:error, :unknown_game}
    end
  end

  def exists?(code), do: Registry.lookup(ParlorTricks.RoomRegistry, code) != []

  def normalize_code(code), do: code |> String.trim() |> String.upcase()

  defp generate_code do
    for _ <- 1..@code_length, into: "", do: <<Enum.random(@alphabet)>>
  end
end
