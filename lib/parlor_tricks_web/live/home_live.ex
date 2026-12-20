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
      |> select(nil, "")

    {:ok, socket}
  end

  defp select(socket, filter, search) do
    query = search |> String.trim() |> String.downcase()

    games = Enum.filter(socket.assigns.games, &(is_nil(filter) or filter in &1.player_counts))
    game = Enum.find(games, &(String.downcase(&1.name) == query))

    choices =
      if game,
        do: games,
        else: Enum.filter(games, &String.contains?(String.downcase(&1.name), query))

    available = if game, do: game.player_counts, else: socket.assigns.counts
    players = filter || if(game, do: Enum.min_by(available, &abs(&1 - 4)))
    fields = %{"players" => to_string(players), "game" => search}

    assign(socket,
      filter: filter,
      players: players,
      available: available,
      choices: choices,
      game: game,
      new_form: to_form(fields)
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
                :for={count <- [nil | @counts]}
                class={[
                  "rounded-lg border px-4 py-2 text-sm font-semibold",
                  if(count && count not in @available,
                    do: "cursor-not-allowed opacity-40",
                    else: "cursor-pointer"
                  ),
                  if(count == @players,
                    do: "border-theme-text bg-theme-text text-theme-bg",
                    else: "border-theme-border text-theme-text has-[:enabled]:hover:bg-theme-panel"
                  )
                ]}
              >
                <input
                  type="radio"
                  name="players"
                  value={to_string(count)}
                  disabled={count && count not in @available}
                  checked={count == @players}
                  class="sr-only"
                />
                {count || "Any"}
              </label>
            </div>
          </fieldset>
          <div id="game-picker" phx-hook="GamePicker" class="relative">
            <.input
              field={@new_form[:game]}
              type="search"
              label="Game"
              placeholder="Search or choose a game"
              role="combobox"
              aria-controls="games"
              aria-expanded="false"
              aria-autocomplete="list"
              autocomplete="off"
              required
            />
            <ul
              id="games"
              role="listbox"
              aria-label="Games"
              hidden
              class="absolute z-10 mt-1 max-h-60 w-full overflow-auto rounded-lg border border-theme-border bg-theme-bg text-sm text-theme-text shadow-lg empty:hidden"
            >
              <li
                :for={game <- @choices}
                id={"game-#{game.id}"}
                role="option"
                data-id={game.id}
                class="cursor-pointer px-3 py-2 hover:bg-theme-panel aria-selected:bg-theme-panel"
              >
                {game.name}
              </li>
            </ul>
            <p :if={@choices == []} class="mt-1 text-sm text-theme-muted" role="status">
              No matching games
            </p>
          </div>
          <.button class="w-full" disabled={is_nil(@game)}>Create room</.button>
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
  def handle_event("choose", %{"players" => players, "game" => search} = params, socket) do
    count = Enum.find(socket.assigns.counts, &(to_string(&1) == players))

    cond do
      params["_target"] == ["game"] or count == socket.assigns.players ->
        {:noreply, select(socket, socket.assigns.filter, search)}

      is_nil(count) ->
        {:noreply, select(socket, nil, "")}

      true ->
        {:noreply, select(socket, count, search)}
    end
  end

  def handle_event("create", %{"players" => players, "game" => name}, socket) do
    with %Game{id: game_id, name: selected} <- socket.assigns.game,
         true <- String.downcase(String.trim(name)) == String.downcase(selected),
         {players, ""} <- Integer.parse(players),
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
