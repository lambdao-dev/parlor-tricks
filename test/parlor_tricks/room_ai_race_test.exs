defmodule ParlorTricks.RoomAiRaceTest do
  # Not async: changes the global AI settings
  use ExUnit.Case, async: false

  alias ParlorTricks.{Room, Rooms}

  # CONFIRM_PASS in the Hearts engine
  @confirm_pass -2

  setup do
    previous = Application.fetch_env!(:parlor_tricks, :ai)
    # A CPU search slow enough that humans pass in the middle of it
    Application.put_env(:parlor_tricks, :ai, iterations: 2000, threads: 1, delay_ms: 0)
    on_exit(fn -> Application.put_env(:parlor_tricks, :ai, previous) end)

    {:ok, code} = Rooms.create("hearts")
    Phoenix.PubSub.subscribe(ParlorTricks.PubSub, Room.topic(code))
    %{code: code}
  end

  @tag timeout: 120_000
  test "humans can pass while CPUs are thinking", %{code: code} do
    Room.join(code, "alice", "Alice")
    Room.join(code, "bob", "Bob")
    :ok = Room.start_game(code, "alice")

    for player <- ["alice", "bob"] do
      {:ok, %{view: view}} = Room.snapshot(code, player)

      for move <- Enum.take(view["legalMoves"], 3),
          do: assert(:ok = Room.play(code, player, move))

      assert :ok = Room.play(code, player, @confirm_pass)
    end

    room = GenServer.whereis(Room.via(code))
    assert_play_starts(code)
    # The room survived superseded CPU results
    assert Process.alive?(room)
  end

  defp assert_play_starts(code) do
    case Room.snapshot(code, "alice") do
      {:ok, %{view: %{"state" => "play"}}} ->
        :ok

      _ ->
        assert_receive {:room_updated, ^code}, 30_000
        assert_play_starts(code)
    end
  end
end
