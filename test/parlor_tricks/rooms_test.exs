defmodule ParlorTricks.RoomsTest do
  use ExUnit.Case, async: true

  alias ParlorTricks.Rooms

  test "refuses new rooms once the limit is reached, and frees a slot when one closes" do
    supervisor =
      start_supervised!({DynamicSupervisor, strategy: :one_for_one, max_children: 1})

    assert {:ok, code} = Rooms.create("hearts", supervisor)
    assert {:error, :too_many_rooms} = Rooms.create("torchlit", supervisor)

    [{pid, _}] = Registry.lookup(ParlorTricks.RoomRegistry, code)
    :ok = DynamicSupervisor.terminate_child(supervisor, pid)

    assert {:ok, _code} = Rooms.create("torchlit", supervisor)
  end

  test "rejects unknown games" do
    assert {:error, :unknown_game} = Rooms.create("chess")
  end
end
