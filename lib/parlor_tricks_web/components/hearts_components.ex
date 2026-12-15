defmodule ParlorTricksWeb.HeartsComponents do
  @moduledoc """
  Hearts board. Renders a player's view from the engine (see `PlayerView` in
  the Rust engine); every move it offers comes from the view's `legalMoves`.
  """
  use ParlorTricksWeb, :html

  import ParlorTricksWeb.GameComponents

  # Special moves while passing (CONFIRM_PASS / UNDO_PASS in the engine)
  defp confirm_pass, do: -2
  defp undo_pass, do: -3

  @suits %{
    "clubs" => {"♣", "text-zinc-900"},
    "diamonds" => {"♦", "text-red-600"},
    "spades" => {"♠", "text-zinc-900"},
    "hearts" => {"♥", "text-red-600"}
  }

  @ranks %{11 => "J", 12 => "Q", 13 => "K", 14 => "A"}

  attr :snapshot, :map, required: true

  def board(assigns) do
    view = assigns.snapshot.view
    legal = MapSet.new(view["legalMoves"])

    assigns =
      assign(assigns,
        view: view,
        legal: legal,
        your_turn: view["legalMoves"] != [],
        seats: 0..(view["numPlayers"] - 1),
        passing: view["state"] == "pass" and view["legalMoves"] != [],
        received: MapSet.new(view["receivedCards"], & &1["id"]),
        show_received: view["tricksPlayed"] == 0 and view["receivedCards"] != []
      )

    ~H"""
    <div data-theme="hearts" class="-mx-4 space-y-6 p-4 sm:mx-0 sm:rounded-xl sm:p-6">
      <div class="flex flex-wrap items-baseline justify-between gap-2">
        <h1 class="text-xl font-semibold">Hearts</h1>
        <span class="text-sm text-theme-muted">
          Room {@snapshot.code} · Hand {@view["round"]} · Game ends at 100 {if @view["heartsBroken"],
            do: " · ♥ broken"}
        </span>
      </div>

      <.turn_banner
        your_turn={@your_turn}
        game_over={!!@view["winner"]}
        label={"Your turn in Hearts (room #{@snapshot.code})"}
      >
        {prompt(@snapshot)}
      </.turn_banner>

      <.game_over :if={@view["winner"]} snapshot={@snapshot} />

      <section class="overflow-hidden rounded-lg border border-theme-border">
        <table class="w-full text-sm">
          <thead class="bg-theme-panel text-left text-xs text-theme-muted">
            <tr>
              <th class="px-3 py-2 font-medium">Player</th>
              <th class="px-3 py-2 text-right font-medium">Score</th>
              <th class="px-3 py-2 text-right font-medium">This hand</th>
              <th class="hidden px-3 py-2 text-right font-medium sm:table-cell">Last hand</th>
              <th class="px-3 py-2 text-right font-medium">Cards</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-theme-border">
            <tr :for={seat <- @seats} class={active?(@view, seat) && "bg-theme-accent-soft/40"}>
              <td class={[
                "border-l-4 px-3 py-2",
                if(active?(@view, seat), do: "border-theme-accent", else: "border-transparent")
              ]}>
                <span class="font-medium">{seat_name(@snapshot, seat)}</span>
                <span
                  :if={Enum.at(@snapshot.seats, seat).type == :cpu}
                  class="ml-1 rounded bg-theme-border px-1 text-xs text-theme-muted"
                >
                  CPU
                </span>
                <span
                  :if={@view["state"] == "pass" and Enum.at(@view["passConfirmed"], seat)}
                  class="ml-1 text-xs text-emerald-300"
                >
                  passed ✓
                </span>
              </td>
              <td class="px-3 py-2 text-right font-semibold">
                {Enum.at(@view["scores"], seat)}
              </td>
              <td class="px-3 py-2 text-right">{Enum.at(@view["handPoints"], seat)}</td>
              <td class="hidden px-3 py-2 text-right text-theme-muted sm:table-cell">
                {last_hand(@view, seat)}
              </td>
              <td class="px-3 py-2 text-right text-theme-muted">
                {Enum.at(@view["handSizes"], seat)}
              </td>
            </tr>
          </tbody>
        </table>
      </section>

      <section class="grid gap-4 sm:grid-cols-3">
        <div class="sm:col-span-2">
          <h2 class="mb-2 text-sm font-semibold">Current trick</h2>
          <div class="flex flex-wrap gap-3">
            <div :for={seat <- @seats} class="flex w-16 flex-col items-center gap-1">
              <span class="max-w-full truncate text-xs text-theme-muted">
                {seat_name(@snapshot, seat)}
              </span>
              <%= if card = Enum.at(@view["currentTrick"], seat) do %>
                <.card card={card} winner={seat == @view["trickLeader"]} />
              <% else %>
                <div class={[
                  "h-20 w-14 rounded-md border border-dashed",
                  if(active?(@view, seat),
                    do: "animate-pulse border-theme-accent",
                    else: "border-theme-border"
                  )
                ]} />
              <% end %>
              <span class="min-h-4 text-[11px] font-semibold text-amber-300">
                {if seat == @view["trickLeader"], do: "👑 winning"}
              </span>
            </div>
          </div>
          <p :if={@view["trickLeader"]} class="mt-2 text-sm">
            {trick_summary(@snapshot)}
          </p>
        </div>
        <.last_trick :if={@view["lastTrickWinner"]} snapshot={@snapshot} />
      </section>

      <section :if={@passing} class="space-y-2 rounded-lg border border-theme-border p-3">
        <h2 class="text-sm font-semibold">
          Passing to {seat_name(@snapshot, @view["passTarget"])}
        </h2>
        <div class="flex flex-wrap items-center gap-2">
          <.card :for={card <- @view["passedCards"]} card={card} small />
          <span :if={@view["passedCards"] == []} class="text-xs italic text-theme-muted">
            Click cards in your hand to select them
          </span>
        </div>
        <div class="flex gap-2">
          <.button
            :if={MapSet.member?(@legal, confirm_pass())}
            phx-click="play"
            phx-value-move={confirm_pass()}
          >
            Confirm
          </.button>
          <.button
            :if={MapSet.member?(@legal, undo_pass())}
            phx-click="play"
            phx-value-move={undo_pass()}
            class="bg-theme-border hover:bg-theme-border/70"
          >
            Undo
          </.button>
        </div>
      </section>

      <section class={[
        "rounded-lg border p-3 transition",
        if(@your_turn and not @passing,
          do: "border-theme-accent bg-theme-accent-soft/40 ring-2 ring-theme-accent/60",
          else: "border-transparent"
        )
      ]}>
        <h2 class="mb-2 text-sm font-semibold">
          Your hand
          <span :if={@show_received} class="font-normal text-theme-muted">
            · cards you were passed are outlined
          </span>
        </h2>
        <div class="flex flex-wrap gap-2">
          <.card
            :for={card <- @view["hand"]}
            card={card}
            playable={MapSet.member?(@legal, card["id"])}
            dimmed={@view["legalMoves"] != [] and not MapSet.member?(@legal, card["id"])}
            highlight={@show_received and MapSet.member?(@received, card["id"])}
          />
        </div>
      </section>
    </div>
    """
  end

  attr :snapshot, :map, required: true

  # Keyed by the trick count so the "won" animation replays for every new trick
  defp last_trick(assigns) do
    view = assigns.snapshot.view
    winner = view["lastTrickWinner"]

    assigns =
      assign(assigns, view: view, winner: winner, you: winner == assigns.snapshot.your_seat)

    ~H"""
    <div
      id={"last-trick-#{@view["trickCount"]}"}
      class="animate-trick-won rounded-lg border border-theme-border p-3"
    >
      <h2 class="text-sm font-semibold">
        Last trick: 👑 {seat_name(@snapshot, @winner)} took it
      </h2>
      <p class="text-xs text-theme-muted">
        <%= case @view["lastTrickPoints"] do %>
          <% 0 -> %>
            No points.
          <% points -> %>
            <span class="font-semibold text-red-300">
              +{points} point{if points != 1, do: "s"}
            </span>
            {if @you, do: "for you", else: "for #{seat_name(@snapshot, @winner)}"}.
        <% end %>
      </p>
      <div class="mt-2 flex flex-wrap gap-2">
        <div
          :for={seat <- 0..(length(@view["lastTrick"]) - 1)}
          class="flex flex-col items-center gap-0.5"
        >
          <%= if card = Enum.at(@view["lastTrick"], seat) do %>
            <.card card={card} small winner={seat == @winner} />
          <% end %>
          <span class="max-w-12 truncate text-[10px] text-theme-muted">
            {seat_name(@snapshot, seat)}
          </span>
        </div>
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
          0..(view["numPlayers"] - 1)
          |> Enum.map(&{&1, Enum.at(view["scores"], &1)})
          |> Enum.sort_by(&elem(&1, 1))
      )

    ~H"""
    <div class="rounded-lg border border-emerald-400 bg-emerald-400/10 p-4">
      <h2 class="text-lg font-semibold">Game over</h2>
      <ol class="mt-2 space-y-1 text-sm">
        <li :for={{seat, score} <- @ranking}>{seat_name(@snapshot, seat)}: {score}</li>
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
  attr :highlight, :boolean, default: false
  attr :winner, :boolean, default: false

  defp card(assigns) do
    {symbol, color} = Map.fetch!(@suits, assigns.card["suit"])
    assigns = assign(assigns, symbol: symbol, color: color, rank: rank(assigns.card["value"]))

    ~H"""
    <button
      type="button"
      disabled={!@playable}
      phx-click={@playable && "play"}
      phx-value-move={@card["id"]}
      title={"#{@rank}#{@symbol}"}
      class={[
        "flex flex-col items-center justify-center rounded-md border bg-white font-semibold",
        @color,
        if(@small, do: "h-10 w-8 text-xs", else: "h-20 w-14 text-lg"),
        if(@highlight, do: "border-2 border-sky-500", else: "border-zinc-300"),
        @playable &&
          "cursor-pointer shadow-md ring-1 ring-theme-accent/60 hover:-translate-y-1 transition",
        !@playable && "cursor-default",
        @dimmed && "opacity-40",
        @winner && "ring-4 ring-amber-400"
      ]}
    >
      <span>{@rank}</span>
      <span class={if(@small, do: "text-sm", else: "text-2xl")}>{@symbol}</span>
    </button>
    """
  end

  defp rank(value), do: Map.get(@ranks, value, Integer.to_string(value))

  defp active?(view, seat) do
    cond do
      view["winner"] -> false
      view["state"] == "pass" -> not Enum.at(view["passConfirmed"], seat)
      true -> view["currentPlayer"] == seat
    end
  end

  defp last_hand(view, seat) do
    case view["lastHandPoints"] do
      nil -> "–"
      points -> "+#{Enum.at(points, seat)}"
    end
  end

  defp trick_summary(%{view: view} = snapshot) do
    leader = view["trickLeader"]

    {symbol, _color} =
      Map.fetch!(@suits, Enum.at(view["currentTrick"], view["leadPlayer"])["suit"])

    you = leader == snapshot.your_seat

    taking =
      case view["trickPoints"] do
        0 -> "no points so far"
        1 -> "1 point so far"
        points -> "#{points} points so far"
      end

    "#{seat_name(snapshot, leader)} #{if you, do: "are", else: "is"} winning with the highest #{symbol}: #{taking}."
  end

  defp seat_name(snapshot, seat) do
    if seat == snapshot.your_seat, do: "You", else: Enum.at(snapshot.seats, seat).name
  end

  defp prompt(%{view: %{"winner" => winner}} = snapshot) when not is_nil(winner) do
    case seat_name(snapshot, winner) do
      "You" -> "You win!"
      name -> "#{name} wins!"
    end
  end

  defp prompt(%{view: %{"state" => "pass"} = view} = snapshot) do
    target = seat_name(snapshot, view["passTarget"])

    cond do
      view["legalMoves"] == [] ->
        waiting =
          for seat <- 0..(view["numPlayers"] - 1),
              not Enum.at(view["passConfirmed"], seat),
              do: seat_name(snapshot, seat)

        "Waiting for #{Enum.join(waiting, ", ")} to pass…"

      length(view["passedCards"]) < 3 ->
        "Choose 3 cards to pass to #{target}."

      true ->
        "Confirm the cards you're passing to #{target}, or undo to choose again."
    end
  end

  defp prompt(%{view: view} = snapshot) do
    cond do
      view["legalMoves"] == [] ->
        "Waiting for #{seat_name(snapshot, view["currentPlayer"])}…"

      view["tricksPlayed"] == 0 and Enum.all?(view["currentTrick"], &is_nil/1) ->
        "Your turn: lead the 2♣."

      true ->
        "Your turn: play a card."
    end
  end
end
