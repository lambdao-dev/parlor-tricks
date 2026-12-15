defmodule ParlorTricksWeb.RoomLiveTest do
  use ParlorTricksWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "creating a room from the home page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#new-room", %{players: "4"}) |> render_change()

    assert {:error, {:live_redirect, %{to: "/room/" <> code}}} =
             view |> form("#new-room", %{players: "4", game: "torchlit"}) |> render_submit()

    assert ParlorTricks.Rooms.exists?(code)
  end

  test "the home page offers only the games for the chosen player count", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/")
    # Every player count any game supports, starting at the largest
    for count <- 1..5, do: assert(html =~ ~s(name="players" value="#{count}"))

    assert option_values(html) == ["cat_in_the_box"]
    html = view |> form("#new-room", %{players: "4"}) |> render_change()

    assert option_values(html) ==
             ~w(threetrickypigs cat_in_the_box cincosverdes hearts kaibosh kansascity pala so8 stickem torchlit trickorbid)

    # The selected game supports four players too
    assert selected_game(html) == ["cat_in_the_box"]

    view |> form("#new-room", %{players: "4", game: "hearts"}) |> render_change()
    html = view |> form("#new-room", %{players: "3", game: "hearts"}) |> render_change()
    assert option_values(html) == ~w(cat_in_the_box dealers_dilemma hearts szs smm)
    # Hearts is kept when it supports the new count
    assert selected_game(html) == ["hearts"]

    html = view |> form("#new-room", %{players: "2"}) |> render_change()
    assert option_values(html) == ~w(cat_in_the_box hotdog yokai2p)

    html = view |> form("#new-room", %{players: "1"}) |> render_change()
    assert option_values(html) == ~w(northwood otter)
    # Hearts isn't for 1 player, so the first game that is gets picked
    assert selected_game(html) == ["northwood"]

    # The room starts with the chosen number of seats
    view |> form("#new-room", %{players: "3"}) |> render_change()

    assert {:error, {:live_redirect, %{to: "/room/" <> code}}} =
             view |> form("#new-room", %{players: "3", game: "hearts"}) |> render_submit()

    {:ok, snapshot} = ParlorTricks.Room.snapshot(code, "nobody")
    assert length(snapshot.seats) == 3
  end

  test "a game without its own board is played on the plain board", %{conn: conn} do
    {:ok, code} = ParlorTricks.Rooms.create("yokai2p")
    {:ok, host, _html} = live(conn, ~p"/room/#{code}")
    host |> element("button", "Start game") |> render_click()
    html = render(host)
    assert html =~ "Yokai Septet"
    assert html =~ "Your hand"
    assert html =~ "Trump:"
  end

  defp selected_game(html) do
    html
    |> Floki.parse_document!()
    |> Floki.find("#new-room select option[selected]")
    |> Floki.attribute("value")
  end

  defp option_values(html) do
    html
    |> Floki.parse_document!()
    |> Floki.find("#new-room select option")
    |> Floki.attribute("value")
  end

  test "joining an unknown room redirects home", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/"}}} = live(conn, ~p"/room/NOPE1")
  end

  test "lobby shows seats and lets the host start", %{conn: conn} do
    {:ok, code} = ParlorTricks.Rooms.create("torchlit")
    {:ok, host, html} = live(conn, ~p"/room/#{code}")
    assert html =~ "Start game"

    {:ok, guest, html} = live(Phoenix.ConnTest.build_conn(), ~p"/room/#{code}")
    assert html =~ "Waiting for the host"

    host |> form("form", %{name: "Alice"}) |> render_submit()
    assert render(guest) =~ "Alice"

    host |> element("button", "Start game") |> render_click()
    html = render(guest)
    assert html =~ "Your hand"
    assert html =~ "CPU"
  end

  test "hearts lobby picks a player count and the board starts with passing", %{conn: conn} do
    {:ok, code} = ParlorTricks.Rooms.create("hearts")
    {:ok, host, _html} = live(conn, ~p"/room/#{code}")

    host |> element("button[phx-value-count=3]") |> render_click()
    host |> element("button", "Start game") |> render_click()
    # The board updates when the room broadcasts the new state
    html = render(host)

    assert html =~ "Choose 3 cards to pass to"
    assert html =~ "Hand 1"
    # 17 cards in hand for 3 players
    assert length(Regex.scan(~r/phx-value-move="\d+"/, html)) == 17
  end

  test "the tab title and banner say when it's your turn", %{conn: conn} do
    {:ok, code} = ParlorTricks.Rooms.create("hearts")
    {:ok, host, _html} = live(conn, ~p"/room/#{code}")
    host |> element("button", "Start game") |> render_click()
    html = render(host)

    # Everyone passes at once, so it's the host's turn straight away
    assert page_title(host) =~ "Your turn"
    assert html =~ ~s(data-your-turn="true")
    assert html =~ ~s(id="turn-bell")
    assert html =~ ~s(data-theme="hearts")
  end

  test "the torchlit board uses its theme and explains the rules", %{conn: conn} do
    {:ok, code} = ParlorTricks.Rooms.create("torchlit")
    {:ok, host, _html} = live(conn, ~p"/room/#{code}")
    host |> element("button", "Start game") |> render_click()
    html = render(host)

    assert html =~ ~s(data-theme="torchlit")
    assert html =~ "How Torchlit works"
    assert html =~ "In dungeon"
  end
end
