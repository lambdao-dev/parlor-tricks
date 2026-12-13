defmodule ParlorTricks.RoomTest do
  use ExUnit.Case, async: true

  alias ParlorTricks.{Room, Rooms}

  setup do
    {:ok, code} = Rooms.create("torchlit")
    Phoenix.PubSub.subscribe(ParlorTricks.PubSub, Room.topic(code))
    %{code: code}
  end

  test "players take seats in order and the first is host", %{code: code} do
    assert {:ok, 0} = Room.join(code, "alice", "Alice")
    assert {:ok, 1} = Room.join(code, "bob", "Bob")
    # Rejoining keeps the same seat
    assert {:ok, 0} = Room.join(code, "alice", "Alice")

    {:ok, snapshot} = Room.snapshot(code, "bob")
    assert snapshot.status == :lobby
    assert snapshot.your_seat == 1
    refute snapshot.host
    assert [%{name: "Alice", host: true}, %{name: "Bob", you: true}, nil, nil] = snapshot.seats
  end

  test "only the host can start", %{code: code} do
    Room.join(code, "alice", "Alice")
    Room.join(code, "bob", "Bob")
    assert {:error, _} = Room.start_game(code, "bob")
    assert :ok = Room.start_game(code, "alice")
    assert {:error, _} = Room.start_game(code, "alice")

    {:ok, snapshot} = Room.snapshot(code, "bob")
    assert snapshot.status in [:playing, :finished]
    assert [%{type: :human}, %{type: :human}, %{type: :cpu}, %{type: :cpu}] = snapshot.seats
    assert length(snapshot.view["hand"]) == 14
  end

  test "players who leave the lobby free their seat and pass on host", %{code: code} do
    alice = spawn_client(code, "alice", "Alice")
    Room.join(code, "bob", "Bob")
    disconnect(alice, code)

    {:ok, snapshot} = Room.snapshot(code, "bob")
    assert [nil, %{name: "Bob", host: true}, nil, nil] = snapshot.seats
    assert snapshot.host
  end

  test "late joiners can't take a seat once the game started", %{code: code} do
    Room.join(code, "alice", "Alice")
    :ok = Room.start_game(code, "alice")
    assert {:ok, nil} = Room.join(code, "carol", "Carol")
    assert {:ok, %{view: nil}} = Room.snapshot(code, "carol")
    assert {:error, _} = Room.play(code, "carol", 0)
  end

  @tag timeout: 120_000
  test "two humans and two CPUs play a full game", %{code: code} do
    Room.join(code, "alice", "Alice")
    Room.join(code, "bob", "Bob")
    :ok = Room.start_game(code, "alice")

    snapshot = play_until_finished(code, ["alice", "bob"])
    assert snapshot.status == :finished
    assert snapshot.view["winner"] in 0..3
  end

  describe "hearts" do
    setup do
      {:ok, code} = Rooms.create("hearts")
      Phoenix.PubSub.subscribe(ParlorTricks.PubSub, Room.topic(code))
      %{code: code}
    end

    test "the host can switch between 3 and 4 players", %{code: code} do
      Room.join(code, "alice", "Alice")

      assert {:ok, %{seats: [_, nil, nil, nil], player_counts: [3, 4]}} =
               Room.snapshot(code, "alice")

      assert {:error, _} = Room.set_player_count(code, "alice", 5)
      assert :ok = Room.set_player_count(code, "alice", 3)
      assert {:ok, %{seats: [%{name: "Alice"}, nil, nil]}} = Room.snapshot(code, "alice")

      Room.join(code, "bob", "Bob")
      Room.join(code, "carol", "Carol")
      assert {:ok, nil} = Room.join(code, "dave", "Dave")
      assert {:error, _} = Room.set_player_count(code, "bob", 4)
      assert :ok = Room.set_player_count(code, "alice", 4)
      assert {:ok, 3} = Room.join(code, "dave", "Dave")
      # Can't drop to 3 with 4 people seated
      assert {:error, _} = Room.set_player_count(code, "alice", 3)
    end

    test "players move up when a seat they're in is removed", %{code: code} do
      Room.join(code, "alice", "Alice")
      bob = spawn_client(code, "bob", "Bob")
      Room.join(code, "carol", "Carol")
      Room.join(code, "dave", "Dave")
      disconnect(bob, code)

      assert :ok = Room.set_player_count(code, "alice", 3)

      assert {:ok, %{seats: [%{name: "Alice"}, %{name: "Carol"}, %{name: "Dave"}]}} =
               Room.snapshot(code, "dave")
    end

    @tag timeout: 120_000
    test "three humans play a full game", %{code: code} do
      players = ["alice", "bob", "carol"]
      Room.join(code, "alice", "alice")
      :ok = Room.set_player_count(code, "alice", 3)
      for p <- players, do: Room.join(code, p, p)
      :ok = Room.start_game(code, "alice")

      {:ok, snapshot} = Room.snapshot(code, "bob")
      assert length(snapshot.view["hand"]) == 17
      assert Enum.all?(snapshot.seats, &(&1.type == :human))

      snapshot = play_until_finished(code, players)
      assert snapshot.status == :finished
      assert Enum.any?(snapshot.view["scores"], &(&1 >= 100))
    end
  end

  defp play_until_finished(code, players) do
    snapshots = Enum.map(players, &elem(Room.snapshot(code, &1), 1))

    cond do
      hd(snapshots).status == :finished ->
        hd(snapshots)

      snapshot = Enum.find(snapshots, &(&1.view["legalMoves"] != [])) ->
        player = Enum.at(players, Enum.find_index(snapshots, &(&1 == snapshot)))
        # Both games use -3 for undo
        moves = snapshot.view["legalMoves"] -- [-3]
        assert :ok = Room.play(code, player, Enum.random(moves))
        play_until_finished(code, players)

      true ->
        # A CPU is thinking
        assert_receive {:room_updated, ^code}, 10_000
        play_until_finished(code, players)
    end
  end

  # Kill a client and wait until the room has handled it. Earlier broadcasts are
  # flushed first so the one we wait for comes from the disconnect.
  defp disconnect(pid, code) do
    flush_updates(code)
    Process.exit(pid, :kill)
    assert_receive {:room_updated, ^code}
  end

  defp flush_updates(code) do
    receive do
      {:room_updated, ^code} -> flush_updates(code)
    after
      0 -> :ok
    end
  end

  defp spawn_client(code, player_id, name) do
    test = self()

    pid =
      spawn(fn ->
        send(test, {:joined, Room.join(code, player_id, name)})
        Process.sleep(:infinity)
      end)

    assert_receive {:joined, {:ok, _}}
    pid
  end
end
