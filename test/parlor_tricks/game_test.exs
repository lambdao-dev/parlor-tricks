defmodule ParlorTricks.GameTest do
  use ExUnit.Case, async: true

  alias ParlorTricks.Game

  test "lists every game in the engine's room registry" do
    assert [
             %Game{id: "threetrickypigs", name: "3 Tricky Pigs", player_counts: [4]},
             %Game{id: "cat_in_the_box", name: "Cat in the Box", player_counts: [2, 3, 4, 5]},
             %Game{id: "cincosverdes", name: "Cincos Verdes", player_counts: [4]},
             %Game{id: "dealers_dilemma", name: "Dealer's Dilemma", player_counts: [3]},
             %Game{id: "northwood", name: "For Northwood!", player_counts: [1]},
             %Game{id: "generals2", name: "General D", player_counts: [3, 4]},
             %Game{id: "generals", name: "Generals", player_counts: [3, 4]},
             %Game{id: "hearts", name: "Hearts", player_counts: [3, 4]},
             %Game{id: "hotdog", name: "Hotdog", player_counts: [2]},
             %Game{id: "kaibosh", name: "Kaibosh", player_counts: [4]},
             %Game{id: "kansascity", name: "Kansas City", player_counts: [4]},
             %Game{id: "otter", name: "Otter", player_counts: [1]},
             %Game{id: "pala", name: "Pala", player_counts: [4]},
             %Game{id: "szs", name: "Short Zoot Suit", player_counts: [3]},
             %Game{id: "so8", name: "Six of VIII", player_counts: [4]},
             %Game{id: "smm", name: "Slot Machine Millionaire", player_counts: [3]},
             %Game{id: "stickem", name: "Stick 'Em", player_counts: [4]},
             %Game{id: "torchlit", name: "Torchlit", player_counts: [4]},
             %Game{id: "trickorbid", name: "Trick or Bid", player_counts: [4]},
             %Game{id: "yokai2p", name: "Yokai Septet (2 players)", player_counts: [2]}
           ] = Game.all()

    assert {:ok, %Game{id: "hearts"}} = Game.fetch("hearts")
    assert :error = Game.fetch("chess")
  end

  test "every game can be started and viewed, with a table summary" do
    for game <- Game.all(), count <- game.player_counts do
      {:ok, state} = Game.new(game, count, [0])
      {:ok, %{current_seat: seat}} = Game.status(game, state)
      assert seat in 0..(count - 1)

      state =
        if game.id == "northwood" do
          {:ok, dealt} = Game.apply_move(game, state, 0, 100)
          dealt
        else
          state
        end

      {:ok, view} = Game.view(game, state, 0)
      assert %{"hand" => [_ | _], "scores" => scores, "trick" => trick} = view["table"]
      assert length(scores) == count
      assert length(trick) == count
    end
  end

  test "rejects bad player counts and seats" do
    {:ok, hearts} = Game.fetch("hearts")
    assert {:error, _} = Game.new(hearts, 5, [0])
    assert {:error, _} = Game.new(hearts, 3, [3])
    {:ok, state} = Game.new(hearts, 3, [0])
    assert {:error, _} = Game.view(hearts, state, 3)
  end
end
