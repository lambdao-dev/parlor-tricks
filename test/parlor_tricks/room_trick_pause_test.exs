defmodule ParlorTricks.RoomTrickPauseTest do
  # Not async: changes the global AI settings
  use ExUnit.Case, async: false

  alias ParlorTricks.{Room, Rooms}

  @humans ["alice", "bob"]
  @cpu 2

  setup do
    previous = Application.fetch_env!(:parlor_tricks, :ai)
    # CPUs move at once, except right after a trick, when they wait a long time
    Application.put_env(:parlor_tricks, :ai,
      iterations: 10,
      threads: 1,
      delay_ms: 0,
      trick_pause_ms: 60_000
    )

    on_exit(fn -> Application.put_env(:parlor_tricks, :ai, previous) end)

    {:ok, code} = Rooms.create("hearts")
    Room.join(code, "alice", "alice")
    :ok = Room.set_player_count(code, "alice", 3)
    Room.join(code, "bob", "bob")
    :ok = Room.start_game(code, "alice")
    %{code: code}
  end

  @tag timeout: 60_000
  test "a CPU waits before leading after it takes a trick", %{code: code} do
    {:ok, view} = play_until_cpu_takes_a_trick(code)
    Process.sleep(300)
    {:ok, %{view: later}} = Room.snapshot(code, "alice")

    assert later["trickCount"] == view["trickCount"]
    assert later["currentPlayer"] == @cpu
    assert Enum.all?(later["currentTrick"], &is_nil/1)
  end

  # Humans play random moves until the CPU wins a trick
  defp play_until_cpu_takes_a_trick(code) do
    views = Enum.map(@humans, &elem(Room.snapshot(code, &1), 1).view)
    %{"trickCount" => tricks} = view = hd(views)

    case Enum.find_index(views, &(&1["legalMoves"] != [])) do
      nil when is_map_key(view, "winner") and :erlang.map_get("winner", view) != nil ->
        flunk("the CPU never took a trick")

      nil ->
        if cpu_to_lead_after_its_trick?(view) do
          # The CPU completed and won the trick itself
          {:ok, view}
        else
          # The CPU is moving
          Process.sleep(10)
          play_until_cpu_takes_a_trick(code)
        end

      seat ->
        view = Enum.at(views, seat)
        :ok = Room.play(code, Enum.at(@humans, seat), Enum.random(view["legalMoves"] -- [-3]))
        {:ok, %{view: after_move}} = Room.snapshot(code, "alice")

        if after_move["trickCount"] > tricks and cpu_to_lead_after_its_trick?(after_move) do
          {:ok, after_move}
        else
          play_until_cpu_takes_a_trick(code)
        end
    end
  end

  defp cpu_to_lead_after_its_trick?(view) do
    view["state"] == "play" and view["lastTrickWinner"] == @cpu and
      view["currentPlayer"] == @cpu and Enum.all?(view["currentTrick"], &is_nil/1)
  end
end
