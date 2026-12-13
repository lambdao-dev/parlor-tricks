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
end
