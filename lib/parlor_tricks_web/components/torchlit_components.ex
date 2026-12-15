defmodule ParlorTricksWeb.TorchlitComponents do
  @moduledoc """
  Torchlit board. Renders a player's view from the engine (see `PlayerView` in
  the Rust engine); every move it offers comes from the view's `legalMoves`,
  and who is winning a trick, the warden and dungeon points come from the
  view too.
  """
  use ParlorTricksWeb, :html

  import ParlorTricksWeb.GameComponents

  # Special moves while spawning monsters (CONFIRM_SPAWN / UNDO_SPAWN in the engine)
  defp confirm_spawn, do: -2
  defp undo_spawn, do: -3

  @suits %{
    "goblin" => {"Goblin", "👺", "border-green-500 bg-green-50 text-green-900"},
    "ghost" => {"Ghost", "👻", "border-slate-400 bg-slate-50 text-slate-900"},
    "mimic" => {"Mimic", "📦", "border-amber-500 bg-amber-50 text-amber-900"},
    "beholder" => {"Beholder", "👁️", "border-purple-500 bg-purple-50 text-purple-900"},
    "skull" => {"Skull", "💀", "border-stone-500 bg-stone-100 text-stone-900"},
    "dragon" => {"Dragon", "🐉", "border-red-500 bg-red-50 text-red-900"},
    "ooze" => {"Ooze", "🫧", "border-cyan-500 bg-cyan-50 text-cyan-900"}
  }

  @suit_order ~w(goblin ghost mimic beholder skull ooze dragon)

  @seat_colors ["bg-sky-500", "bg-emerald-500", "bg-orange-500", "bg-fuchsia-500"]

  attr :snapshot, :map, required: true

  def board(assigns) do
    view = assigns.snapshot.view
    your_turn = view["legalMoves"] != []

    assigns =
      assign(assigns,
        view: view,
        legal: MapSet.new(view["legalMoves"]),
        your_turn: your_turn,
        spawning: view["state"] == "spawnMonsters",
        playing_hand: your_turn and view["state"] != "spawnMonsters"
      )

    ~H"""
    <div data-theme="torchlit" class="-mx-4 space-y-6 p-4 sm:mx-0 sm:rounded-xl sm:p-6">
      <div class="flex flex-wrap items-baseline justify-between gap-2">
        <h1 class="text-xl font-semibold">🔥 Torchlit</h1>
        <span class="text-sm text-theme-muted">
          Room {@snapshot.code} · Round {min(@view["round"], 3)} of 3
        </span>
      </div>

      <.turn_banner
        your_turn={@your_turn}
        game_over={!!@view["winner"]}
        label={"Your turn in Torchlit (room #{@snapshot.code})"}
      >
        {prompt(@snapshot)}
      </.turn_banner>

      <.game_over :if={@view["winner"]} snapshot={@snapshot} />

      <.last_hand
        :if={@view["lastHand"]}
        snapshot={@snapshot}
        open={@view["state"] == "lightTorch" or !!@view["winner"]}
      />

      <section class="grid grid-cols-2 gap-3 sm:grid-cols-4">
        <.seat_panel :for={seat <- 0..3} seat={seat} snapshot={@snapshot} />
      </section>

      <section>
        <div class="mb-2 flex flex-wrap items-baseline justify-between gap-2">
          <h2 class="text-sm font-semibold">Dungeons</h2>
          <span class="text-xs text-theme-muted">
            Win a trick to move one dungeon right · points are split by everyone who ends a hand there
          </span>
        </div>
        <div class="grid grid-cols-4 gap-2 sm:grid-cols-8">
          <.dungeon :for={dungeon <- 0..7} dungeon={dungeon} snapshot={@snapshot} />
        </div>
      </section>

      <section class="grid gap-4 lg:grid-cols-5">
        <div class="lg:col-span-3">
          <.current_trick snapshot={@snapshot} />
        </div>
        <div class="lg:col-span-2">
          <.spawn_panel :if={@spawning} snapshot={@snapshot} legal={@legal} your_turn={@your_turn} />
          <.last_trick :if={!@spawning and @view["lastTrick"]} snapshot={@snapshot} />
        </div>
      </section>

      <section class={[
        "flex flex-wrap items-end gap-6 rounded-lg border p-3 transition",
        if(@playing_hand,
          do: "border-theme-accent bg-theme-accent-soft/60 ring-2 ring-theme-accent/60",
          else: "border-theme-border"
        )
      ]}>
        <div :if={@view["torch"]}>
          <h2 class="mb-2 text-sm font-semibold">Your torch 🔥</h2>
          <.card card={@view["torch"]} />
        </div>
        <div class="flex-1">
          <h2 class="mb-2 text-sm font-semibold">
            Your hand
            <span :if={@playing_hand} class="font-normal text-theme-accent-text">
              · {hand_hint(@view)}
            </span>
          </h2>
          <div class="flex flex-wrap gap-2">
            <.card
              :for={card <- @view["hand"]}
              card={card}
              playable={!@spawning and MapSet.member?(@legal, card["id"])}
              dimmed={@playing_hand and not MapSet.member?(@legal, card["id"])}
            />
          </div>
        </div>
      </section>

      <.rules />
    </div>
    """
  end

  attr :seat, :integer, required: true
  attr :snapshot, :map, required: true

  defp seat_panel(assigns) do
    view = assigns.snapshot.view
    seat = assigns.seat
    trick = view["trickStatus"]

    assigns =
      assign(assigns,
        info: Enum.at(assigns.snapshot.seats, seat),
        active: is_nil(view["winner"]) and view["currentPlayer"] == seat,
        score: Enum.at(view["scores"], seat),
        hand_size: Enum.at(view["handSizes"], seat),
        has_torch: Enum.at(view["hasTorch"], seat),
        voids: Enum.at(view["voids"], seat),
        dungeon: Enum.at(view["playerDungeonOffset"], seat),
        leads: view["state"] == "play" and view["leadPlayer"] == seat,
        winning: trick && seat in trick["movers"],
        warden: trick && trick["dungeonWarden"] == seat
      )

    ~H"""
    <div class={[
      "rounded-lg border bg-theme-panel p-3",
      if(@active,
        do: "animate-turn-pulse border-theme-accent ring-2 ring-theme-accent",
        else: "border-theme-border"
      )
    ]}>
      <div class="flex items-center gap-2">
        <.pawn seat={@seat} snapshot={@snapshot} />
        <span class="truncate font-medium">{@info.name}</span>
        <span :if={@info.you} class="text-xs text-theme-muted">(you)</span>
        <span :if={@info.type == :cpu} class="rounded bg-theme-border px-1 text-xs text-theme-muted">
          CPU
        </span>
      </div>
      <div class="mt-1 flex items-baseline gap-2">
        <span class="text-2xl font-semibold">{@score}</span>
        <span class="text-xs text-theme-muted">pts</span>
      </div>
      <div class="text-xs text-theme-muted">
        In dungeon <span class="font-semibold text-theme-text">{@dungeon}</span>
        · {@hand_size} cards{if @has_torch, do: " · 🔥"}
      </div>
      <div :if={@voids != []} class="text-xs text-theme-muted" title="Known voids">
        Out of {Enum.map_join(@voids, " ", &suit_icon/1)}
      </div>
      <div class="mt-1 flex min-h-5 flex-wrap gap-1 text-[11px] font-semibold">
        <span :if={@active} class="rounded bg-theme-accent px-1.5 text-white">
          {if @info.you, do: "your move", else: "thinking…"}
        </span>
        <span :if={@leads} class="rounded bg-theme-border px-1.5">leads</span>
        <span :if={@winning} class="rounded bg-amber-400 px-1.5 text-amber-950">
          👑 {if @snapshot.view["state"] == "spawnMonsters", do: "won", else: "winning"}
        </span>
        <span :if={@warden} class="rounded bg-violet-400 px-1.5 text-violet-950">warden</span>
      </div>
    </div>
    """
  end

  attr :dungeon, :integer, required: true
  attr :snapshot, :map, required: true

  defp dungeon(assigns) do
    view = assigns.snapshot.view
    dungeon = assigns.dungeon
    torch = view["torch"]
    your_seat = assigns.snapshot.your_seat

    assigns =
      assign(assigns,
        pawns: for(seat <- 0..3, Enum.at(view["playerDungeonOffset"], seat) == dungeon, do: seat),
        cards: Enum.at(view["dungeonCards"], dungeon),
        points: Enum.at(view["dungeonPoints"], dungeon),
        yours: Enum.at(view["playerDungeonOffset"], your_seat) == dungeon,
        torch_here: torch && torch["value"] == dungeon
      )

    ~H"""
    <div class={[
      "flex min-h-32 flex-col rounded-lg border p-2",
      if(@yours, do: "border-sky-400 bg-sky-400/10", else: "border-theme-border bg-theme-panel"),
      @torch_here && "ring-2 ring-theme-accent/80"
    ]}>
      <div class="flex items-baseline justify-between">
        <span class="text-lg font-bold leading-none">{@dungeon}</span>
        <span
          class={[
            "text-xs",
            if(@points > 0, do: "font-semibold text-amber-300", else: "text-theme-muted")
          ]}
          title="Points this dungeon is worth now"
        >
          {@points} pt{if @points != 1, do: "s"}
        </span>
      </div>
      <div class="mt-1 flex min-h-6 flex-wrap gap-1">
        <.pawn :for={seat <- @pawns} seat={seat} snapshot={@snapshot} large />
      </div>
      <div class="mt-1 flex flex-wrap gap-1">
        <.card :for={card <- @cards} card={card} small />
      </div>
      <div
        :if={@torch_here}
        class="mt-auto pt-1 text-[11px] font-semibold text-theme-accent"
        title="End the hand here to keep your torch lit (+3)"
      >
        🔥 your torch
      </div>
    </div>
    """
  end

  attr :snapshot, :map, required: true

  defp current_trick(assigns) do
    view = assigns.snapshot.view
    trick = view["trickStatus"]

    assigns =
      assign(assigns,
        view: view,
        trick: trick,
        movers: (trick && trick["movers"]) || [],
        warden: trick && trick["dungeonWarden"],
        done: view["state"] == "spawnMonsters"
      )

    ~H"""
    <div class={[
      "rounded-lg border p-3",
      if(@done, do: "border-amber-400 bg-amber-400/10", else: "border-theme-border bg-theme-panel")
    ]}>
      <div class="mb-2 flex flex-wrap items-center justify-between gap-2">
        <h2 class="text-sm font-semibold">Current trick</h2>
        <span
          :if={@view["leadSuit"]}
          class="rounded-full bg-theme-border px-2 py-0.5 text-xs"
          title="Follow this suit if you can"
        >
          Led: {suit_icon(@view["leadSuit"])} {suit_name(@view["leadSuit"])}
        </span>
      </div>
      <div class="grid grid-cols-4 gap-2">
        <div :for={seat <- 0..3} class="flex flex-col items-center gap-1">
          <span class="max-w-full truncate text-xs text-theme-muted">
            {seat_name(@snapshot, seat)}
          </span>
          <%= if card = Enum.at(@view["currentTrick"], seat) do %>
            <.card card={card} highlight={seat in @movers} />
          <% else %>
            <div class={[
              "h-20 w-14 rounded-md border border-dashed",
              if(@view["state"] == "play" and @view["currentPlayer"] == seat,
                do: "animate-pulse border-theme-accent",
                else: "border-theme-border"
              )
            ]} />
          <% end %>
          <span class="min-h-4 text-[11px] font-semibold">
            <span :if={seat in @movers} class="text-amber-300">
              👑 {if @done, do: "won", else: "winning"}
            </span>
            <span :if={@warden == seat and seat not in @movers} class="text-violet-300">lowest</span>
          </span>
        </div>
      </div>
      <p :if={@trick} class="mt-2 text-sm">
        {trick_summary(@snapshot, @trick, @done)}
      </p>
    </div>
    """
  end

  attr :snapshot, :map, required: true
  attr :legal, :any, required: true
  attr :your_turn, :boolean, required: true

  defp spawn_panel(assigns) do
    ~H"""
    <div class="space-y-2 rounded-lg border border-violet-400/60 bg-violet-400/10 p-3">
      <h2 class="text-sm font-semibold">
        {seat_name(@snapshot, @snapshot.view["currentPlayer"])} {if @your_turn,
          do: "are",
          else: "is"} the warden: spawning monsters
      </h2>
      <p class="text-xs text-theme-muted">
        The lowest card's player puts monsters from the trick into the dungeon of the same
        number, at most one of each suit.
      </p>
      <div class="flex flex-wrap items-center gap-2">
        <span class="text-xs text-theme-muted">Spawning:</span>
        <.card :for={card <- @snapshot.view["spawnableStaged"]} card={card} small />
        <span :if={@snapshot.view["spawnableStaged"] == []} class="text-xs italic text-theme-muted">
          none yet
        </span>
      </div>
      <div class="flex flex-wrap items-center gap-2">
        <span class="text-xs text-theme-muted">Available:</span>
        <.card
          :for={card <- @snapshot.view["spawnableCards"]}
          card={card}
          small
          playable={MapSet.member?(@legal, card["id"])}
        />
      </div>
      <div :if={@your_turn} class="flex gap-2">
        <.button
          :if={MapSet.member?(@legal, confirm_spawn())}
          phx-click="play"
          phx-value-move={confirm_spawn()}
        >
          Confirm
        </.button>
        <.button
          :if={MapSet.member?(@legal, undo_spawn())}
          phx-click="play"
          phx-value-move={undo_spawn()}
          class="bg-zinc-500 hover:bg-zinc-400"
        >
          Undo
        </.button>
      </div>
    </div>
    """
  end

  attr :snapshot, :map, required: true

  # Keyed by the trick count so the "won" animation replays for every new trick
  defp last_trick(assigns) do
    trick = assigns.snapshot.view["lastTrick"]
    assigns = assign(assigns, trick: trick, movers: trick["movers"])

    ~H"""
    <div
      id={"last-trick-#{@snapshot.view["trickCount"]}"}
      class="animate-trick-won rounded-lg border border-theme-border bg-theme-panel p-3"
    >
      <h2 class="text-sm font-semibold">
        Last trick: 👑 {Enum.map_join(@movers, " & ", &seat_name(@snapshot, &1))}
        {verb(@snapshot, @movers, "won", "won")}
      </h2>
      <div class="mt-2 flex flex-wrap gap-2">
        <div :for={seat <- 0..3} class="flex flex-col items-center gap-0.5">
          <%= if card = Enum.at(@trick["cards"], seat) do %>
            <.card card={card} small highlight={seat in @movers} />
          <% end %>
          <span class="max-w-12 truncate text-[10px] text-theme-muted">
            {seat_name(@snapshot, seat)}
          </span>
        </div>
      </div>
      <p class="mt-2 text-xs text-theme-muted">
        {pluralize_move(@snapshot, @movers)} one dungeon.
        Warden {seat_name(@snapshot, @trick["dungeonWarden"])}
        <%= if @trick["spawned"] == [] do %>
          spawned no monsters.
        <% else %>
          spawned:
        <% end %>
      </p>
      <div :if={@trick["spawned"] != []} class="mt-1 flex flex-wrap gap-1">
        <.card :for={card <- @trick["spawned"]} card={card} small />
      </div>
    </div>
    """
  end

  attr :snapshot, :map, required: true
  attr :open, :boolean, default: false

  defp last_hand(assigns) do
    assigns = assign(assigns, hand: assigns.snapshot.view["lastHand"])

    ~H"""
    <details open={@open} class="rounded-lg border border-theme-border bg-theme-panel p-3">
      <summary class="cursor-pointer text-sm font-semibold">
        Round {@hand["round"]} results
      </summary>
      <table class="mt-2 w-full text-sm">
        <thead class="text-left text-xs text-theme-muted">
          <tr>
            <th class="py-1 font-medium">Player</th>
            <th class="py-1 font-medium">Ended in</th>
            <th class="py-1 font-medium">Torch</th>
            <th class="py-1 text-right font-medium">Points</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={seat <- 0..3} class="border-t border-theme-border">
            <td class="py-1">{seat_name(@snapshot, seat)}</td>
            <td class="py-1">dungeon {Enum.at(@hand["dungeons"], seat)}</td>
            <td class="flex items-center gap-2 py-1">
              <.card card={Enum.at(@hand["torches"], seat)} small />
              <span :if={Enum.at(@hand["torchLit"], seat)} class="text-xs text-amber-300">
                lit (+3)
              </span>
              <span :if={!Enum.at(@hand["torchLit"], seat)} class="text-xs text-theme-muted">
                dropped in dungeon {Enum.at(@hand["torches"], seat)["value"]}
              </span>
            </td>
            <td class="py-1 text-right font-semibold">+{Enum.at(@hand["points"], seat)}</td>
          </tr>
        </tbody>
      </table>
    </details>
    """
  end

  defp rules(assigns) do
    assigns = assign(assigns, suits: @suit_order)

    ~H"""
    <details class="rounded-lg border border-theme-border bg-theme-panel p-3 text-sm">
      <summary class="cursor-pointer font-semibold">How Torchlit works</summary>
      <div class="mt-2 flex flex-wrap gap-2">
        <span :for={suit <- @suits} class="rounded-full bg-theme-border px-2 py-0.5 text-xs">
          {suit_icon(suit)} {suit_name(suit)}
        </span>
      </div>
      <ul class="mt-3 list-disc space-y-1 pl-5 text-theme-muted">
        <li>
          <strong class="text-theme-text">Torch.</strong>
          Each round starts with everyone hiding one card as their torch. It goes back in your
          hand for the last trick.
        </li>
        <li>
          <strong class="text-theme-text">Tricks.</strong>
          Follow the led suit if you can. The highest card of the led suit wins, but 🐉 dragons
          beat every suit and never have to be followed.
        </li>
        <li>
          <strong class="text-theme-text">Moving.</strong>
          Everyone who played the winning number moves one dungeon to the right (after 7 comes 0).
        </li>
        <li>
          <strong class="text-theme-text">Warden.</strong>
          The player with the lowest card is the warden and puts monsters from the trick into the
          dungeon with the same number, at most one per suit.
        </li>
        <li>
          <strong class="text-theme-text">Scoring.</strong>
          A monster is worth 1 point, a dragon or dropped torch 2. At the end of a round, a torch
          whose number matches your dungeon stays lit (+3); otherwise it drops into the dungeon of
          its number. Then everyone splits the points of the dungeon they ended in.
        </li>
        <li>
          <strong class="text-theme-text">Winning.</strong> Most points after 3 rounds.
        </li>
      </ul>
    </details>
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
    <div class="rounded-lg border border-emerald-400 bg-emerald-400/10 p-4">
      <h2 class="text-lg font-semibold">Game over</h2>
      <ol class="mt-2 space-y-1 text-sm">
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

  attr :seat, :integer, required: true
  attr :snapshot, :map, required: true
  attr :large, :boolean, default: false

  defp pawn(assigns) do
    info = Enum.at(assigns.snapshot.seats, assigns.seat)
    # CPUs are all called "CPU n", so they get their seat number instead of an initial
    label =
      if info.type == :cpu,
        do: Integer.to_string(assigns.seat + 1),
        else: info.name |> String.first() |> String.upcase()

    assigns = assign(assigns, label: label)

    ~H"""
    <span
      title={seat_name(@snapshot, @seat)}
      class={[
        "inline-flex shrink-0 items-center justify-center rounded-full font-bold text-white",
        Enum.at(seat_colors(), @seat),
        if(@large, do: "h-6 w-6 text-[11px] ring-2 ring-black/40", else: "h-4 w-4 text-[9px]"),
        @seat == @snapshot.your_seat && "ring-2 ring-white"
      ]}
    >
      {@label}
    </span>
    """
  end

  attr :card, :map, required: true
  attr :small, :boolean, default: false
  attr :playable, :boolean, default: false
  attr :dimmed, :boolean, default: false
  attr :highlight, :boolean, default: false

  defp card(assigns) do
    {name, icon, colors} = Map.fetch!(@suits, assigns.card["suit"])
    assigns = assign(assigns, name: name, icon: icon, colors: colors)

    ~H"""
    <button
      type="button"
      disabled={!@playable}
      phx-click={@playable && "play"}
      phx-value-move={@card["id"]}
      title={"#{@name} #{@card["value"]}#{if @card["droppedTorch"], do: " (dropped torch)"}"}
      class={[
        "relative flex flex-col items-center justify-center rounded-md border-2 font-semibold",
        @colors,
        if(@small, do: "h-10 w-8 text-xs", else: "h-20 w-14 text-xl"),
        @playable && "cursor-pointer shadow-lg hover:-translate-y-1 transition",
        @playable && !@small && "ring-2 ring-theme-accent/70",
        !@playable && "cursor-default",
        @dimmed && "opacity-40",
        @highlight && "ring-4 ring-amber-400 shadow-[0_0_16px_rgb(251_191_36/0.7)]"
      ]}
    >
      <span class="leading-none">{@card["value"]}</span>
      <span class={if(@small, do: "text-[10px]", else: "text-xl")}>{@icon}</span>
      <span :if={!@small} class="text-[9px] font-medium uppercase tracking-wide opacity-70">
        {@name}
      </span>
      <span :if={@card["droppedTorch"]} class="absolute -right-1 -top-1 text-[10px]">🔥</span>
    </button>
    """
  end

  defp seat_colors, do: @seat_colors

  defp suit_icon(suit), do: @suits |> Map.fetch!(suit) |> elem(1)
  defp suit_name(suit), do: @suits |> Map.fetch!(suit) |> elem(0)

  defp seat_name(snapshot, seat) do
    if seat == snapshot.your_seat, do: "You", else: Enum.at(snapshot.seats, seat).name
  end

  defp trick_summary(snapshot, trick, done) do
    winners = Enum.map_join(trick["movers"], " & ", &seat_name(snapshot, &1))
    value = trick["winningValue"]
    warden = seat_name(snapshot, trick["dungeonWarden"])
    movers = trick["movers"]

    if done do
      "#{winners} won with #{value} and #{verb(snapshot, movers, "moves", "move")} " <>
        "one dungeon. #{warden} played lowest and #{if warden == "You", do: "are", else: "is"} the warden."
    else
      "#{winners} #{verb(snapshot, movers, "is", "are")} winning with #{value}. " <>
        "#{warden} #{if warden == "You", do: "have", else: "has"} the lowest card so far."
    end
  end

  # "You" and several players take the plural form of a verb
  defp verb(snapshot, [seat], singular, plural),
    do: if(seat == snapshot.your_seat, do: plural, else: singular)

  defp verb(_snapshot, _seats, _singular, plural), do: plural

  defp pluralize_move(snapshot, [_] = movers),
    do: "#{seat_name(snapshot, hd(movers))} moved"

  defp pluralize_move(snapshot, movers),
    do: "#{Enum.map_join(movers, " & ", &seat_name(snapshot, &1))} each moved"

  defp hand_hint(%{"state" => "lightTorch"}), do: "pick one to hide as your torch"

  defp hand_hint(%{"leadSuit" => suit}) when is_binary(suit),
    do: "follow #{suit_icon(suit)} #{suit_name(suit)} if you can"

  defp hand_hint(_view), do: "click a card to play it"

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
          "spawnMonsters" -> "#{seat_name(snapshot, current)} is the warden, spawning monsters…"
          _ -> "Waiting for #{seat_name(snapshot, current)}…"
        end

      view["state"] == "lightTorch" ->
        "Choose a card from your hand to be your torch. Keep it lit by ending the round in the dungeon with its number."

      view["state"] == "spawnMonsters" ->
        "You played the lowest card, so you're the warden: pick monsters to spawn (at most one per suit), then confirm."

      view["leadSuit"] == nil and Enum.all?(view["currentTrick"], &is_nil/1) ->
        "Your lead: play any card."

      true ->
        "Your turn: play a card."
    end
  end
end
