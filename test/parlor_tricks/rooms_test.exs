defmodule ParlorTricks.RoomsTest do
  use ExUnit.Case, async: true

  alias ParlorTricks.Rooms

  test "refuses new rooms once the limit is reached, and frees a slot when one closes" do
    supervisor =
      start_supervised!({DynamicSupervisor, strategy: :one_for_one, max_children: 1})

    assert {:ok, code} = Rooms.create("hearts", supervisor: supervisor)
    assert {:error, :too_many_rooms} = Rooms.create("torchlit", supervisor: supervisor)

    [{pid, _}] = Registry.lookup(ParlorTricks.RoomRegistry, code)
    :ok = DynamicSupervisor.terminate_child(supervisor, pid)

    assert {:ok, _code} = Rooms.create("torchlit", supervisor: supervisor)
  end

  test "rejects unknown games" do
    assert {:error, :unknown_game} = Rooms.create("chess")
  end

  test "starts with the requested number of seats" do
    {:ok, code} = Rooms.create("hearts", players: 3)
    {:ok, snapshot} = ParlorTricks.Room.snapshot(code, "nobody")
    assert length(snapshot.seats) == 3

    assert {:error, :unsupported_player_count} = Rooms.create("torchlit", players: 2)
  end
end
