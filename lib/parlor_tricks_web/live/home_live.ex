defmodule ParlorTricksWeb.HomeLive do
  use ParlorTricksWeb, :live_view

  alias ParlorTricks.{Game, Rooms}

  @impl true
  def mount(_params, _session, socket) do
    games = Enum.map(Game.all(), fn {id, game} -> %{id: id, name: game.name()} end)
    {:ok, assign(socket, games: games, join_form: to_form(%{"code" => ""}))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-md space-y-10 py-8">
      <section class="space-y-4">
        <h1 class="text-2xl font-semibold text-theme-text">Start a game</h1>
        <p class="text-sm text-theme-muted">
          Create a room, share the link with your friends, and start when you're ready.
          Empty seats are played by the computer.
        </p>
        <div class="flex flex-wrap gap-3">
          <.button :for={game <- @games} phx-click="create" phx-value-game={game.id}>
            New {game.name} room
          </.button>
        </div>
      </section>

      <section class="space-y-4">
        <h2 class="text-lg font-semibold text-theme-text">Join a room</h2>
        <.form for={@join_form} phx-submit="join" class="flex items-end gap-3">
          <div class="flex-1">
            <.input field={@join_form[:code]} placeholder="Room code" autocomplete="off" />
          </div>
          <.button>Join</.button>
        </.form>
      </section>
    </div>
    """
  end

  @impl true
  def handle_event("create", %{"game" => game_id}, socket) do
    case Rooms.create(game_id) do
      {:ok, code} ->
        {:noreply, push_navigate(socket, to: ~p"/room/#{code}")}

      {:error, :too_many_rooms} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "All tables are taken right now. Please try again in a few minutes."
         )}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Couldn't create a room")}
    end
  end

  def handle_event("join", %{"code" => code}, socket) do
    code = Rooms.normalize_code(code)

    if Rooms.exists?(code) do
      {:noreply, push_navigate(socket, to: ~p"/room/#{code}")}
    else
      {:noreply, put_flash(socket, :error, "No room with code #{code}")}
    end
  end
end
