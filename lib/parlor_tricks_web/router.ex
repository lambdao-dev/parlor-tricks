defmodule ParlorTricksWeb.Router do
  use ParlorTricksWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ParlorTricksWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug ParlorTricksWeb.Plugs.PlayerId
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", ParlorTricksWeb do
    pipe_through :browser

    live "/", HomeLive
    live "/room/:code", RoomLive
  end

  # Other scopes may use custom stacks.
  # scope "/api", ParlorTricksWeb do
  #   pipe_through :api
  # end
end
