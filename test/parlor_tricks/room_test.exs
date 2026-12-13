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
    Process.exit(alice, :kill)
    assert_receive {:room_updated, ^code}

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

  defp play_until_finished(code, players) do
    snapshots = Enum.map(players, &elem(Room.snapshot(code, &1), 1))

    cond do
      hd(snapshots).status == :finished ->
        hd(snapshots)

      snapshot = Enum.find(snapshots, &(&1.view["legalMoves"] != [])) ->
        player = Enum.at(players, Enum.find_index(snapshots, &(&1 == snapshot)))
        moves = snapshot.view["legalMoves"] -- [ParlorTricks.Games.Torchlit.undo_spawn()]
        assert :ok = Room.play(code, player, Enum.random(moves))
        play_until_finished(code, players)

      true ->
        # A CPU is thinking
        assert_receive {:room_updated, ^code}, 10_000
        play_until_finished(code, players)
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
