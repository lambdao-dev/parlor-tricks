defmodule ParlorTricksWeb.Plugs.PlayerId do
  @moduledoc """
  Gives every browser a stable anonymous player id, kept in the signed session
  cookie, so players keep their seat when they reload or reconnect.
  """
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    if get_session(conn, "player_id") do
      conn
    else
      put_session(conn, "player_id", Base.url_encode64(:crypto.strong_rand_bytes(16)))
    end
  end
end
