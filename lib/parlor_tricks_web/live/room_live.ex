defmodule ParlorTricksWeb.RoomLive do
  use ParlorTricksWeb, :live_view

  alias ParlorTricks.{Room, Rooms}
  alias ParlorTricksWeb.{HeartsComponents, TableComponents, TorchlitComponents}

  @max_name_length 20

  @impl true
  def mount(%{"code" => code}, session, socket) do
    code = Rooms.normalize_code(code)
    player_id = session["player_id"]

    if Rooms.exists?(code) do
      if connected?(socket) do
        Phoenix.PubSub.subscribe(ParlorTricks.PubSub, Room.topic(code))
        {:ok, _seat} = Room.join(code, player_id, initial_name(socket))
      end

      socket =
        socket
        |> assign(code: code, player_id: player_id)
        |> load_snapshot()

      {:ok, socket}
    else
      {:ok, socket |> put_flash(:error, "No room with code #{code}") |> redirect(to: ~p"/")}
    end
  end

  defp initial_name(socket) do
    case get_connect_params(socket) do
      %{"player_name" => name} -> clean_name(name)
      _ -> clean_name("")
    end
  end

  defp clean_name(name) do
    case name |> String.trim() |> String.slice(0, @max_name_length) do
      "" -> "Player"
      name -> name
    end
  end

  defp load_snapshot(socket) do
    case Room.snapshot(socket.assigns.code, socket.assigns.player_id) do
      {:ok, snapshot} ->
        your_name =
          case snapshot.your_seat do
            nil -> ""
            seat -> Enum.at(snapshot.seats, seat).name
          end

        assign(socket,
          snapshot: snapshot,
          page_title: page_title(snapshot),
          name_form: to_form(%{"name" => your_name})
        )

      {:error, :not_found} ->
        socket |> put_flash(:error, "This room has closed") |> push_navigate(to: ~p"/")
    end
  end

  # The tab title says when it's your turn, so you notice from another tab
  defp page_title(%{view: %{"table" => %{"legalMoves" => [_ | _]}}} = snapshot),
    do: "▶ Your turn · #{snapshot.game_name} · #{snapshot.code}"

  defp page_title(snapshot), do: "#{snapshot.game_name} · #{snapshot.code}"

  # Build the share link from the address the browser used, so it works behind
  # a tunnel or proxy (e.g. ngrok) rather than pointing at the server's own host
  @impl true
  def handle_params(_params, uri, socket), do: {:noreply, assign(socket, share_url: uri)}

  @impl true
  def handle_info({:room_updated, _code}, socket), do: {:noreply, load_snapshot(socket)}

  @impl true
  def handle_event("rename", %{"name" => name}, socket) do
    name = clean_name(name)
    Room.rename(socket.assigns.code, socket.assigns.player_id, name)
    {:noreply, push_event(socket, "store_name", %{name: name})}
  end

  def handle_event("start", _params, socket) do
    case Room.start_game(socket.assigns.code, socket.assigns.player_id) do
      :ok -> {:noreply, socket}
      {:error, reason} -> {:noreply, put_flash(socket, :error, reason)}
    end
  end

  def handle_event("player_count", %{"count" => count}, socket) do
    with {count, ""} <- Integer.parse(count),
         :ok <- Room.set_player_count(socket.assigns.code, socket.assigns.player_id, count) do
      {:noreply, socket}
    else
      {:error, reason} -> {:noreply, put_flash(socket, :error, reason)}
      _ -> {:noreply, socket}
    end
  end

  def handle_event("play", %{"move" => move}, socket) do
    with {move, ""} <- Integer.parse(move),
         :ok <- Room.play(socket.assigns.code, socket.assigns.player_id, move) do
      {:noreply, clear_flash(socket)}
    else
      {:error, reason} -> {:noreply, put_flash(socket, :error, to_string(reason))}
      _ -> {:noreply, socket}
    end
  end

  @impl true
  def render(%{snapshot: %{status: :lobby}} = assigns) do
    ~H"""
    <div class="mx-auto max-w-lg space-y-8">
      <div>
        <h1 class="text-2xl font-semibold text-theme-text">{@snapshot.game_name}</h1>
        <p class="text-sm text-theme-muted">Room {@snapshot.code}</p>
      </div>

      <section class="space-y-2">
        <label for="share-link" class="text-sm font-semibold text-theme-text">
          Invite players with this link
        </label>
        <div class="flex gap-2">
          <input
            id="share-link"
            readonly
            value={@share_url}
            class="flex-1 rounded-lg border-theme-border bg-theme-panel text-sm text-theme-text"
            onfocus="this.select()"
          />
          <.button
            type="button"
            phx-click={JS.dispatch("parlor_tricks:copy", to: "#share-link")}
            class="whitespace-nowrap"
          >
            Copy
          </.button>
        </div>
      </section>

      <section :if={length(@snapshot.player_counts) > 1} class="space-y-2">
        <h2 class="text-sm font-semibold text-theme-text">Players</h2>
        <div class="flex gap-2">
          <button
            :for={count <- @snapshot.player_counts}
            type="button"
            phx-click="player_count"
            phx-value-count={count}
            disabled={!@snapshot.host}
            class={[
              "rounded-lg border px-4 py-2 text-sm font-semibold",
              if(count == length(@snapshot.seats),
                do: "border-theme-text bg-theme-text text-theme-bg",
                else: "border-theme-border text-theme-text"
              ),
              @snapshot.host && count != length(@snapshot.seats) && "hover:bg-theme-panel"
            ]}
          >
            {count}
          </button>
        </div>
      </section>

      <section class="space-y-2">
        <h2 class="text-sm font-semibold text-theme-text">Seats</h2>
        <ul class="divide-y divide-theme-border rounded-lg border border-theme-border">
          <li
            :for={{seat, index} <- Enum.with_index(@snapshot.seats)}
            class="flex items-center gap-3 px-4 py-3"
          >
            <span class="w-6 text-sm text-theme-muted">{index + 1}</span>
            <%= if seat do %>
              <span class="font-medium text-theme-text">{seat.name}</span>
              <span :if={seat.you} class="text-xs text-theme-muted">(you)</span>
              <span
                :if={seat.host}
                class="rounded bg-theme-accent-soft px-1.5 text-xs text-theme-accent-text"
              >
                host
              </span>
            <% else %>
              <span class="text-sm italic text-theme-muted">Open (CPU plays if nobody joins)</span>
            <% end %>
          </li>
        </ul>
      </section>

      <.form
        :if={@snapshot.your_seat}
        for={@name_form}
        phx-submit="rename"
        class="flex items-end gap-3"
      >
        <div class="flex-1">
          <.input field={@name_form[:name]} label="Your name" maxlength="20" autocomplete="off" />
        </div>
        <.button>Save</.button>
      </.form>

      <p :if={is_nil(@snapshot.your_seat)} class="text-sm text-theme-muted">
        All seats are taken. You can watch the lobby.
      </p>

      <div>
        <.button :if={@snapshot.host} phx-click="start" class="w-full">
          Start game
        </.button>
        <p :if={!@snapshot.host} class="text-center text-sm text-theme-muted">
          Waiting for the host to start the game…
        </p>
      </div>
    </div>
    """
  end

  def render(%{snapshot: %{view: nil}} = assigns) do
    ~H"""
    <div class="mx-auto max-w-lg space-y-2 py-8 text-center">
      <h1 class="text-xl font-semibold text-theme-text">This game has already started</h1>
      <p class="text-sm text-theme-muted">
        You can't join a game in progress.
        <.link navigate={~p"/"} class="underline">Start a new one</.link>
      </p>
    </div>
    """
  end

  def render(%{snapshot: %{game_id: "hearts"}} = assigns) do
    ~H"""
    <HeartsComponents.board snapshot={@snapshot} />
    """
  end

  def render(%{snapshot: %{game_id: "torchlit"}} = assigns) do
    ~H"""
    <TorchlitComponents.board snapshot={@snapshot} />
    """
  end

  # Any other game the engine offers gets the plain board
  def render(assigns) do
    ~H"""
    <TableComponents.board snapshot={@snapshot} />
    """
  end
end
