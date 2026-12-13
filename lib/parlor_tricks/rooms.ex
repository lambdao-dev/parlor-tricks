defmodule ParlorTricks.Rooms do
  @moduledoc "Creating and finding rooms by their share code."

  alias ParlorTricks.{Game, Room}

  # No 0/O or 1/I so codes are easy to read out loud
  @alphabet ~c"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  @code_length 5

  def create(game_id) do
    with {:ok, _game} <- Game.fetch(game_id) do
      code = generate_code()

      case DynamicSupervisor.start_child(ParlorTricks.RoomSupervisor, {Room, {code, game_id}}) do
        {:ok, _pid} -> {:ok, code}
        {:error, {:already_started, _pid}} -> create(game_id)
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
