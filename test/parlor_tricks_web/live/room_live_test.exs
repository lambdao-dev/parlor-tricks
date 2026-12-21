defmodule ParlorTricksWeb.RoomLiveTest do
  use ParlorTricksWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "creating a room from the home page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    view |> form("#new-room", %{players: "4"}) |> render_change()

    view |> form("#new-room", %{game: "Torchlit"}) |> render_change()

    assert {:error, {:live_redirect, %{to: "/room/" <> code}}} =
             view |> form("#new-room", %{players: "4", game: "Torchlit"}) |> render_submit()

    assert ParlorTricks.Rooms.exists?(code)
  end

  test "the home page offers only the games for the chosen player count", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/")
    assert option_values(html) == Enum.map(ParlorTricks.Game.all(), & &1.id)
    assert has_element?(view, "input[name=players][value=''][checked]")
    assert has_element?(view, "#new-room button[disabled]")

    html = view |> form("#new-room", %{players: "4"}) |> render_change()

    assert option_values(html) ==
             ~w(threetrickypigs cat_in_the_box cincosverdes generals2 generals hearts kaibosh kansascity pala so8 stickem torchlit trickorbid)

    view |> form("#new-room", %{players: "4", game: "Hearts"}) |> render_change()
    html = view |> form("#new-room", %{players: "3", game: "Hearts"}) |> render_change()

    assert option_values(html) ==
             ~w(cat_in_the_box dealers_dilemma generals2 generals hearts szs smm)

    # Hearts is kept when it supports the new count
    assert has_element?(view, "input[role=combobox][value=Hearts]")

    view |> form("#new-room", %{game: ""}) |> render_change()
    html = view |> form("#new-room", %{players: "2"}) |> render_change()
    assert option_values(html) == ~w(cat_in_the_box hotdog yokai2p)

    html = view |> form("#new-room", %{players: "1"}) |> render_change()
    assert option_values(html) == ~w(northwood otter)
    # The room starts with the chosen number of seats
    view |> form("#new-room", %{players: "3"}) |> render_change()

    view |> form("#new-room", %{game: "Hearts"}) |> render_change()

    assert {:error, {:live_redirect, %{to: "/room/" <> code}}} =
             view |> form("#new-room", %{players: "3", game: "Hearts"}) |> render_submit()

    {:ok, snapshot} = ParlorTricks.Room.snapshot(code, "nobody")
    assert length(snapshot.seats) == 3
  end

  test "search matches substrings and defaults to the supported count closest to four", %{
    conn: conn
  } do
    {:ok, view, _} = live(conn, ~p"/")
    html = view |> form("#new-room", %{game: "EaR"}) |> render_change()
    assert option_values(html) == ["hearts"]
    assert has_element?(view, "#games [role=option]", "Hearts")
    assert has_element?(view, "#new-room button[disabled]")

    view |> form("#new-room", %{game: "Hearts"}) |> render_change()
    assert has_element?(view, "input[value='4'][checked]")
    assert has_element?(view, "input[value='2'][disabled]")
    assert has_element?(view, "input[value='3']:not([disabled])")

    html = view |> form("#new-room", %{game: "okai"}) |> render_change()
    assert option_values(html) == ["yokai2p"]
    view |> form("#new-room", %{game: "Yokai Septet (2 players)"}) |> render_change()
    assert has_element?(view, "input[value='2'][checked]")

    view |> form("#new-room", %{players: ""}) |> render_change()
    refute has_element?(view, "input[name=players][disabled]")
  end

  test "search respects an explicit count and selecting a game preserves it", %{conn: conn} do
    {:ok, view, _} = live(conn, ~p"/")
    view |> form("#new-room", %{players: "3"}) |> render_change()
    html = view |> form("#new-room", %{game: "okai"}) |> render_change()
    assert option_values(html) == []
    assert html =~ "No matching games"

    view |> form("#new-room", %{game: "ear"}) |> render_change()
    view |> form("#new-room", %{game: "Hearts"}) |> render_change()
    assert has_element?(view, "input[value='3'][checked]")
    refute has_element?(view, "#new-room button[disabled]")

    html = view |> form("#new-room", %{game: ""}) |> render_change()

    assert option_values(html) ==
             ~w(cat_in_the_box dealers_dilemma generals2 generals hearts szs smm)

    assert has_element?(view, "input[value='3'][checked]")
    assert has_element?(view, "#new-room button[disabled]")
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

  test "Generals shows your general, power-ups and the pass on the plain board", %{conn: conn} do
    {:ok, code} = ParlorTricks.Rooms.create("generals")
    {:ok, host, _html} = live(conn, ~p"/room/#{code}")
    host |> element("button", "Start game") |> render_click()
    html = render(host)
    assert html =~ "Your general"
    assert html =~ "Not chosen yet"
    assert html =~ "Families"
    assert html =~ "take at least 3 tricks"
    assert html =~ "passes 3 cards to the player on their left"
    assert html =~ "Choose a card to pass to the player on your left (1 of 3)"

    [card | _] = html |> Floki.parse_document!() |> Floki.find("button[phx-click=play]")
    [move] = Floki.attribute(card, "phx-value-move")

    render_click(host, "play", %{"move" => move})
    assert render(host) =~ "Choose a card to pass to the player on your left (2 of 3)"
  end

  test "General D drafts, then sets aside power-ups in any order on the plain board", %{
    conn: conn
  } do
    {:ok, code} = ParlorTricks.Rooms.create("generals2")
    {:ok, host, _html} = live(conn, ~p"/room/#{code}")
    host |> element("button", "Start game") |> render_click()
    html = render(host)
    assert html =~ "General D"
    assert html =~ "Not chosen yet"
    assert html =~ "allies Birch and Ember"
    assert html =~ "Draft pack"
    assert html =~ "Draft: keep one card from this pack"

    [card | _] = html |> Floki.parse_document!() |> Floki.find("button[phx-click=play]")
    [move] = Floki.attribute(card, "phx-value-move")

    label = card |> Floki.text() |> String.trim()

    render_click(host, "play", %{"move" => move})

    kept =
      render(host) |> Floki.parse_document!() |> Floki.find("#draft-hand") |> Floki.text()

    assert kept =~ label
  end

  defp option_values(html) do
    html
    |> Floki.parse_document!()
    |> Floki.find("#games [role=option]")
    |> Floki.attribute("data-id")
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
