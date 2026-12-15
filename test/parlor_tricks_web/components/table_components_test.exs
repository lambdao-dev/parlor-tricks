defmodule ParlorTricksWeb.TableComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias ParlorTricks.Game
  alias ParlorTricksWeb.TableComponents

  # The plain board renders any game from the engine's table summary alone
  test "renders every game, with playable cards and other moves as buttons" do
    for game <- Game.all() do
      count = Enum.max(game.player_counts)
      {:ok, state} = Game.new(game, count, Enum.to_list(0..(count - 1)))
      {:ok, %{current_seat: seat}} = Game.status(game, state)
      {:ok, view} = Game.view(game, state, seat)

      seats =
        for i <- 0..(count - 1), do: %{type: :human, name: "P#{i + 1}", you: i == seat}

      snapshot = %{code: "ABCDE", game_name: game.name, seats: seats, view: view}
      html = render_component(&TableComponents.board/1, snapshot: snapshot)
      table = view["table"]

      assert html =~ escape(game.name)
      assert html =~ "P#{seat + 1} (you)"
      assert html =~ escape(table["prompt"])

      assert table["legalMoves"] != []

      for move <- table["legalMoves"] do
        assert html =~ ~s(phx-value-move="#{move["action"]}")
      end

      for card <- table["hand"], do: assert(html =~ escape(card["label"]))
    end
  end

  defp escape(text), do: text |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
end
