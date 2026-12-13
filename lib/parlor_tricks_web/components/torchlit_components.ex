defmodule ParlorTricksWeb.TorchlitComponents do
  @moduledoc """
  Torchlit board. Renders a player's view from the engine (see `PlayerView` in
  the Rust engine); every move it offers comes from the view's `legalMoves`.
  """
  use ParlorTricksWeb, :html

  alias ParlorTricks.Games.Torchlit

  @suits %{
    "goblin" => {"Goblin", "👺", "border-green-500 bg-green-50 text-green-900"},
    "ghost" => {"Ghost", "👻", "border-slate-400 bg-slate-50 text-slate-900"},
    "mimic" => {"Mimic", "📦", "border-amber-500 bg-amber-50 text-amber-900"},
    "beholder" => {"Beholder", "👁️", "border-purple-500 bg-purple-50 text-purple-900"},
    "skull" => {"Skull", "💀", "border-stone-500 bg-stone-100 text-stone-900"},
    "dragon" => {"Dragon", "🐉", "border-red-500 bg-red-50 text-red-900"},
    "ooze" => {"Ooze", "🫧", "border-cyan-500 bg-cyan-50 text-cyan-900"}
  }

  @seat_colors ["bg-sky-500", "bg-emerald-500", "bg-orange-500", "bg-fuchsia-500"]

  attr :snapshot, :map, required: true

  def board(assigns) do
    view = assigns.snapshot.view

    assigns =
      assign(assigns,
        view: view,
        legal: MapSet.new(view["legalMoves"]),
        your_turn: view["legalMoves"] != []
      )

    ~H"""
    <div class="space-y-6">
      <div class="flex flex-wrap items-baseline justify-between gap-2">
        <h1 class="text-xl font-semibold text-zinc-900">Torchlit</h1>
        <span class="text-sm text-zinc-500">
          Room {@snapshot.code} · Round {min(@view["round"], 3)} of 3
        </span>
      </div>

      <div class={[
        "rounded-lg px-4 py-3 text-sm font-medium",
        if(@your_turn, do: "bg-amber-100 text-amber-900", else: "bg-zinc-100 text-zinc-700")
      ]}>
        {prompt(@snapshot)}
      </div>

      <.game_over :if={@view["winner"]} snapshot={@snapshot} />

      <section class="grid grid-cols-2 gap-3 sm:grid-cols-4">
        <.seat_panel :for={seat <- 0..3} seat={seat} snapshot={@snapshot} />
      </section>

      <section>
        <h2 class="mb-2 text-sm font-semibold text-zinc-800">Dungeons</h2>
        <div class="grid grid-cols-4 gap-2 sm:grid-cols-8">
          <div
            :for={dungeon <- 0..7}
            class="min-h-28 rounded-lg border border-zinc-200 bg-zinc-50 p-2"
          >
            <div class="flex items-center justify-between">
              <span class="text-sm font-semibold text-zinc-700">{dungeon}</span>
              <div class="flex gap-0.5">
                <span
                  :for={seat <- 0..3}
                  :if={Enum.at(@view["playerDungeonOffset"], seat) == dungeon}
                  class={["h-3 w-3 rounded-full", Enum.at(seat_colors(), seat)]}
                  title={seat_name(@snapshot, seat)}
                />
              </div>
            </div>
            <div class="mt-1 flex flex-wrap gap-1">
              <.card :for={card <- Enum.at(@view["dungeonCards"], dungeon)} card={card} small />
            </div>
          </div>
        </div>
      </section>

      <section class="grid gap-4 sm:grid-cols-2">
        <div>
          <h2 class="mb-2 text-sm font-semibold text-zinc-800">Current trick</h2>
          <div class="grid grid-cols-4 gap-2">
            <div :for={seat <- 0..3} class="flex flex-col items-center gap-1">
              <span class="max-w-full truncate text-xs text-zinc-500">
                {seat_name(@snapshot, seat)}
              </span>
              <%= if card = Enum.at(@view["currentTrick"], seat) do %>
                <.card card={card} />
              <% else %>
                <div class="h-20 w-14 rounded-md border border-dashed border-zinc-300" />
              <% end %>
            </div>
          </div>
        </div>

        <div :if={@view["state"] == "spawnMonsters"}>
          <h2 class="mb-2 text-sm font-semibold text-zinc-800">
            Spawning monsters ({seat_name(@snapshot, @view["currentPlayer"])})
          </h2>
          <div class="space-y-2 rounded-lg border border-zinc-200 p-3">
            <div class="flex flex-wrap items-center gap-2">
              <span class="text-xs text-zinc-500">Spawning:</span>
              <.card :for={card <- @view["spawnableStaged"]} card={card} small />
              <span :if={@view["spawnableStaged"] == []} class="text-xs italic text-zinc-400">
                none yet
              </span>
            </div>
            <div class="flex flex-wrap items-center gap-2">
              <span class="text-xs text-zinc-500">Available:</span>
              <.card
                :for={card <- @view["spawnableCards"]}
                card={card}
                small
                playable={MapSet.member?(@legal, card["id"])}
              />
            </div>
            <div :if={@your_turn} class="flex gap-2">
              <.button
                :if={MapSet.member?(@legal, Torchlit.confirm_spawn())}
                phx-click="play"
                phx-value-move={Torchlit.confirm_spawn()}
              >
                Confirm
              </.button>
              <.button
                :if={MapSet.member?(@legal, Torchlit.undo_spawn())}
                phx-click="play"
                phx-value-move={Torchlit.undo_spawn()}
                class="bg-zinc-500 hover:bg-zinc-400"
              >
                Undo
              </.button>
            </div>
          </div>
        </div>
      </section>

      <section class="flex flex-wrap items-end gap-6">
        <div :if={@view["torch"]}>
          <h2 class="mb-2 text-sm font-semibold text-zinc-800">Your torch 🔥</h2>
          <.card card={@view["torch"]} />
        </div>
        <div class="flex-1">
          <h2 class="mb-2 text-sm font-semibold text-zinc-800">Your hand</h2>
          <div class="flex flex-wrap gap-2">
            <.card
              :for={card <- @view["hand"]}
              card={card}
              playable={@view["state"] != "spawnMonsters" and MapSet.member?(@legal, card["id"])}
              dimmed={
                @your_turn and @view["state"] != "spawnMonsters" and
                  not MapSet.member?(@legal, card["id"])
              }
            />
          </div>
        </div>
      </section>
    </div>
    """
  end

  attr :seat, :integer, required: true
  attr :snapshot, :map, required: true

  defp seat_panel(assigns) do
    view = assigns.snapshot.view
    seat = assigns.seat

    assigns =
      assign(assigns,
        info: Enum.at(assigns.snapshot.seats, seat),
        active: is_nil(view["winner"]) and view["currentPlayer"] == seat,
        score: Enum.at(view["scores"], seat),
        hand_size: Enum.at(view["handSizes"], seat),
        has_torch: Enum.at(view["hasTorch"], seat),
        voids: Enum.at(view["voids"], seat)
      )

    ~H"""
    <div class={[
      "rounded-lg border p-3",
      if(@active, do: "border-amber-400 ring-2 ring-amber-300", else: "border-zinc-200")
    ]}>
      <div class="flex items-center gap-2">
        <span class={["h-3 w-3 shrink-0 rounded-full", Enum.at(seat_colors(), @seat)]} />
        <span class="truncate font-medium text-zinc-900">{@info.name}</span>
        <span :if={@info.you} class="text-xs text-zinc-500">(you)</span>
        <span :if={@info.type == :cpu} class="rounded bg-zinc-100 px-1 text-xs text-zinc-600">
          CPU
        </span>
      </div>
      <div class="mt-1 text-2xl font-semibold text-zinc-900">{@score}</div>
      <div class="text-xs text-zinc-500">
        {@hand_size} cards{if @has_torch, do: " · 🔥 torch"}
      </div>
      <div :if={@voids != []} class="text-xs text-zinc-500" title="Known voids">
        Out of {Enum.map_join(@voids, " ", &suit_icon/1)}
      </div>
    </div>
    """
  end

  attr :snapshot, :map, required: true

  defp game_over(assigns) do
    view = assigns.snapshot.view

    assigns =
      assign(assigns,
        ranking:
          0..3
          |> Enum.map(&{&1, Enum.at(view["scores"], &1)})
          |> Enum.sort_by(&elem(&1, 1), :desc)
      )

    ~H"""
    <div class="rounded-lg border border-emerald-300 bg-emerald-50 p-4">
      <h2 class="text-lg font-semibold text-emerald-900">Game over</h2>
      <ol class="mt-2 space-y-1 text-sm text-emerald-900">
        <li :for={{seat, score} <- @ranking}>
          {seat_name(@snapshot, seat)}: {score}
        </li>
      </ol>
      <.link navigate={~p"/"} class="mt-3 inline-block text-sm font-semibold underline">
        Start a new game
      </.link>
    </div>
    """
  end

  attr :card, :map, required: true
  attr :small, :boolean, default: false
  attr :playable, :boolean, default: false
  attr :dimmed, :boolean, default: false

  defp card(assigns) do
    {name, icon, colors} = Map.fetch!(@suits, assigns.card["suit"])
    assigns = assign(assigns, name: name, icon: icon, colors: colors)

    ~H"""
    <button
      type="button"
      disabled={!@playable}
      phx-click={@playable && "play"}
      phx-value-move={@card["id"]}
      title={"#{@name} #{@card["value"]}"}
      class={[
        "flex flex-col items-center justify-center rounded-md border-2 font-semibold",
        @colors,
        if(@small, do: "h-10 w-8 text-xs", else: "h-20 w-14 text-lg"),
        @playable && "cursor-pointer shadow hover:-translate-y-1 transition",
        !@playable && "cursor-default",
        @dimmed && "opacity-40"
      ]}
    >
      <span>{@card["value"]}</span>
      <span class={if(@small, do: "text-[10px]", else: "text-base")}>{@icon}</span>
      <span :if={@card["droppedTorch"]} class="text-[10px]">🔥</span>
    </button>
    """
  end

  defp seat_colors, do: @seat_colors

  defp suit_icon(suit), do: @suits |> Map.fetch!(suit) |> elem(1)

  defp seat_name(snapshot, seat) do
    if seat == snapshot.your_seat, do: "You", else: Enum.at(snapshot.seats, seat).name
  end

  defp prompt(%{view: %{"winner" => winner}} = snapshot) when not is_nil(winner) do
    case seat_name(snapshot, winner) do
      "You" -> "You win!"
      name -> "#{name} wins!"
    end
  end

  defp prompt(%{view: view} = snapshot) do
    current = view["currentPlayer"]

    cond do
      view["legalMoves"] == [] ->
        case view["state"] do
          "lightTorch" -> "#{seat_name(snapshot, current)} is choosing a torch…"
          "spawnMonsters" -> "#{seat_name(snapshot, current)} is spawning monsters…"
          _ -> "Waiting for #{seat_name(snapshot, current)}…"
        end

      view["state"] == "lightTorch" ->
        "Choose a card from your hand to be your torch."

      view["state"] == "spawnMonsters" ->
        "You're the dungeon warden: pick monsters to spawn (at most one per suit), then confirm."

      true ->
        "Your turn: play a card."
    end
  end
end
