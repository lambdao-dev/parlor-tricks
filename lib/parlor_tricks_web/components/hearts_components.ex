defmodule ParlorTricksWeb.HeartsComponents do
  @moduledoc """
  Hearts board. Renders a player's view from the engine (see `PlayerView` in
  the Rust engine); every move it offers comes from the view's `legalMoves`.
  """
  use ParlorTricksWeb, :html

  alias ParlorTricks.Games.Hearts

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
        seats: 0..(view["numPlayers"] - 1),
        passing: view["state"] == "pass" and view["legalMoves"] != [],
        received: MapSet.new(view["receivedCards"], & &1["id"]),
        show_received: view["tricksPlayed"] == 0 and view["receivedCards"] != []
      )

    ~H"""
    <div class="space-y-6">
      <div class="flex flex-wrap items-baseline justify-between gap-2">
        <h1 class="text-xl font-semibold text-zinc-900">Hearts</h1>
        <span class="text-sm text-zinc-500">
          Room {@snapshot.code} · Hand {@view["round"]} · Game ends at 100 {if @view["heartsBroken"],
            do: " · ♥ broken"}
        </span>
      </div>

      <div class={[
        "rounded-lg px-4 py-3 text-sm font-medium",
        if(@view["legalMoves"] != [],
          do: "bg-amber-100 text-amber-900",
          else: "bg-zinc-100 text-zinc-700"
        )
      ]}>
        {prompt(@snapshot)}
      </div>

      <.game_over :if={@view["winner"]} snapshot={@snapshot} />

      <section class="overflow-hidden rounded-lg border border-zinc-200">
        <table class="w-full text-sm">
          <thead class="bg-zinc-50 text-left text-xs text-zinc-500">
            <tr>
              <th class="px-3 py-2 font-medium">Player</th>
              <th class="px-3 py-2 text-right font-medium">Score</th>
              <th class="px-3 py-2 text-right font-medium">This hand</th>
              <th class="hidden px-3 py-2 text-right font-medium sm:table-cell">Last hand</th>
              <th class="px-3 py-2 text-right font-medium">Cards</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-zinc-100">
            <tr :for={seat <- @seats} class={active?(@view, seat) && "bg-amber-50"}>
              <td class="px-3 py-2">
                <span class="font-medium text-zinc-900">{seat_name(@snapshot, seat)}</span>
                <span
                  :if={Enum.at(@snapshot.seats, seat).type == :cpu}
                  class="ml-1 rounded bg-zinc-100 px-1 text-xs text-zinc-600"
                >
                  CPU
                </span>
                <span
                  :if={@view["state"] == "pass" and Enum.at(@view["passConfirmed"], seat)}
                  class="ml-1 text-xs text-emerald-700"
                >
                  passed ✓
                </span>
              </td>
              <td class="px-3 py-2 text-right font-semibold text-zinc-900">
                {Enum.at(@view["scores"], seat)}
              </td>
              <td class="px-3 py-2 text-right text-zinc-700">{Enum.at(@view["handPoints"], seat)}</td>
              <td class="hidden px-3 py-2 text-right text-zinc-500 sm:table-cell">
                {last_hand(@view, seat)}
              </td>
              <td class="px-3 py-2 text-right text-zinc-500">{Enum.at(@view["handSizes"], seat)}</td>
            </tr>
          </tbody>
        </table>
      </section>

      <section class="grid gap-4 sm:grid-cols-3">
        <div class="sm:col-span-2">
          <h2 class="mb-2 text-sm font-semibold text-zinc-800">Current trick</h2>
          <div class="flex flex-wrap gap-3">
            <div :for={seat <- @seats} class="flex w-16 flex-col items-center gap-1">
              <span class="max-w-full truncate text-xs text-zinc-500">
                {seat_name(@snapshot, seat)}
              </span>
              <%= if card = Enum.at(@view["currentTrick"], seat) do %>
                <.card card={card} />
              <% else %>
                <div class={[
                  "h-20 w-14 rounded-md border border-dashed",
                  if(active?(@view, seat), do: "border-amber-400", else: "border-zinc-300")
                ]} />
              <% end %>
            </div>
          </div>
        </div>
        <div :if={@view["lastTrickWinner"]}>
          <h2 class="mb-2 text-sm font-semibold text-zinc-800">
            Last trick: {seat_name(@snapshot, @view["lastTrickWinner"])}
          </h2>
          <div class="flex flex-wrap gap-1">
            <.card :for={card <- Enum.reject(@view["lastTrick"], &is_nil/1)} card={card} small />
          </div>
        </div>
      </section>

      <section :if={@passing} class="space-y-2 rounded-lg border border-zinc-200 p-3">
        <h2 class="text-sm font-semibold text-zinc-800">
          Passing to {seat_name(@snapshot, @view["passTarget"])}
        </h2>
        <div class="flex flex-wrap items-center gap-2">
          <.card :for={card <- @view["passedCards"]} card={card} small />
          <span :if={@view["passedCards"] == []} class="text-xs italic text-zinc-400">
            Click cards in your hand to select them
          </span>
        </div>
        <div class="flex gap-2">
          <.button
            :if={MapSet.member?(@legal, Hearts.confirm_pass())}
            phx-click="play"
            phx-value-move={Hearts.confirm_pass()}
          >
            Confirm
          </.button>
          <.button
            :if={MapSet.member?(@legal, Hearts.undo_pass())}
            phx-click="play"
            phx-value-move={Hearts.undo_pass()}
            class="bg-zinc-500 hover:bg-zinc-400"
          >
            Undo
          </.button>
        </div>
      </section>

      <section>
        <h2 class="mb-2 text-sm font-semibold text-zinc-800">
          Your hand
          <span :if={@show_received} class="font-normal text-zinc-500">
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
    <div class="rounded-lg border border-emerald-300 bg-emerald-50 p-4">
      <h2 class="text-lg font-semibold text-emerald-900">Game over</h2>
      <ol class="mt-2 space-y-1 text-sm text-emerald-900">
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
        @playable && "cursor-pointer shadow hover:-translate-y-1 transition",
        !@playable && "cursor-default",
        @dimmed && "opacity-40"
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
