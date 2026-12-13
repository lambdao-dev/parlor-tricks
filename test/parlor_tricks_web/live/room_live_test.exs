defmodule ParlorTricksWeb.RoomLiveTest do
  use ParlorTricksWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "creating a room from the home page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert {:error, {:live_redirect, %{to: "/room/" <> code}}} =
             view |> element("button", "New Torchlit room") |> render_click()

    assert ParlorTricks.Rooms.exists?(code)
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
