defmodule ParlorTricksWeb.HomeLive do
  use ParlorTricksWeb, :live_view

  alias ParlorTricks.{Game, Rooms}

  @impl true
  def mount(_params, _session, socket) do
    games = Game.all()
    counts = games |> Enum.flat_map(& &1.player_counts) |> Enum.uniq() |> Enum.sort()

    socket =
      socket
      |> assign(games: games, counts: counts, join_form: to_form(%{"code" => ""}))
      |> select(Enum.max(counts), nil)

    {:ok, socket}
  end

  # Picks a player count, and keeps the chosen game if it supports that count
  defp select(socket, players, game_id) do
    choices = Enum.filter(socket.assigns.games, &(players in &1.player_counts))

    game_id =
      if Enum.any?(choices, &(&1.id == game_id)), do: game_id, else: hd(choices).id

    assign(socket,
      players: players,
      choices: choices,
      new_form: to_form(%{"players" => to_string(players), "game" => game_id})
    )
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
        <.form for={@new_form} id="new-room" phx-change="choose" phx-submit="create" class="space-y-4">
          <fieldset class="space-y-2">
            <legend class="text-sm font-semibold text-theme-text">Players</legend>
            <div class="flex flex-wrap gap-2">
              <label
                :for={count <- @counts}
                class={[
                  "cursor-pointer rounded-lg border px-4 py-2 text-sm font-semibold",
                  if(count == @players,
                    do: "border-theme-text bg-theme-text text-theme-bg",
                    else: "border-theme-border text-theme-text hover:bg-theme-panel"
                  )
                ]}
              >
                <input
                  type="radio"
                  name="players"
                  value={count}
                  checked={count == @players}
                  class="sr-only"
                />
                {count}
              </label>
            </div>
          </fieldset>
          <.input
            field={@new_form[:game]}
            type="select"
            label="Game"
            options={Enum.map(@choices, &{&1.name, &1.id})}
          />
          <.button class="w-full">Create room</.button>
        </.form>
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
  def handle_event("choose", %{"players" => players, "game" => game_id}, socket) do
    case Integer.parse(players) do
      {players, ""} ->
        if players in socket.assigns.counts,
          do: {:noreply, select(socket, players, game_id)},
          else: {:noreply, socket}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("create", %{"players" => players, "game" => game_id}, socket) do
    with {players, ""} <- Integer.parse(players),
         {:ok, code} <- Rooms.create(game_id, players: players) do
      {:noreply, push_navigate(socket, to: ~p"/room/#{code}")}
    else
      {:error, :too_many_rooms} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "All tables are taken right now. Please try again in a few minutes."
         )}

      _ ->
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
