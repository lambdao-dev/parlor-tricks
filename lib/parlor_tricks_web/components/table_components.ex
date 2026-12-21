defmodule ParlorTricksWeb.TableComponents do
  @moduledoc """
  Plain board for any game, used when a game has no board of its own.

  It renders only the game-independent `"table"` summary the engine adds to
  every view: the prompt, your hand, the trick, scores and the legal moves with
  their labels. Cards in your hand that you can play are buttons; every other
  legal move (confirm, undo, picking a card from the trick…) is a labelled
  button below the hand.
  """
  use ParlorTricksWeb, :html

  import ParlorTricksWeb.GameComponents

  attr :snapshot, :map, required: true

  def board(assigns) do
    table = assigns.snapshot.view["table"]
    moves = table["legalMoves"]
    hand_ids = MapSet.new(table["hand"], & &1["id"])

    assigns =
      assign(assigns,
        table: table,
        drafting:
          assigns.snapshot.game_name in ["Generals", "General D"] and
            assigns.snapshot.view["phase"] == "Draft",
        your_turn: moves != [],
        playable: MapSet.new(moves, & &1["action"]),
        other_moves: Enum.reject(moves, &MapSet.member?(hand_ids, &1["action"]))
      )

    ~H"""
    <div data-theme="parlor" class="-mx-4 space-y-6 p-4 sm:mx-0 sm:rounded-xl sm:p-6">
      <div class="flex flex-wrap items-baseline justify-between gap-2">
        <h1 class="text-xl font-semibold text-theme-text">{@snapshot.game_name}</h1>
        <span class="text-sm text-theme-muted">Room {@snapshot.code}</span>
      </div>

      <.turn_banner
        your_turn={@your_turn}
        game_over={@table["gameOver"]}
        label={"Your turn in #{@snapshot.game_name} (room #{@snapshot.code})"}
      >
        {banner_text(@snapshot, @table, @your_turn)}
      </.turn_banner>

      <section class="overflow-hidden rounded-lg border border-theme-border">
        <table class="w-full text-sm">
          <thead class="bg-theme-panel text-left text-xs text-theme-muted">
            <tr>
              <th class="px-3 py-2 font-medium">Player</th>
              <th class="px-3 py-2 font-medium">Trick</th>
              <th :if={@table["lastTrick"]} class="px-3 py-2 font-medium">Last trick</th>
              <th class="px-3 py-2 text-right font-medium">Score</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-theme-border text-theme-text">
            <tr
              :for={{score, seat} <- Enum.with_index(@table["scores"])}
              class={seat == @table["currentPlayer"] && "bg-theme-accent-soft/40"}
            >
              <td class="px-3 py-2 font-medium">{seat_name(@snapshot, seat)}</td>
              <td class="px-3 py-2">
                <.card :if={card = Enum.at(@table["trick"], seat)} label={card["label"]} />
              </td>
              <td :if={last = @table["lastTrick"]} class="px-3 py-2">
                <.card :if={card = Enum.at(last["cards"], seat)} label={card["label"]} />
                <span :if={last["winner"] == seat} class="ml-1 text-xs text-theme-muted">
                  took it
                </span>
              </td>
              <td class="px-3 py-2 text-right tabular-nums">{score}</td>
            </tr>
          </tbody>
        </table>
      </section>

      <section :if={rows = @snapshot.view["research"]} class="space-y-2 overflow-x-auto">
        <h2 class="text-sm font-semibold">Research board · Round {@snapshot.view["round"]}</h2>
        <p :if={@snapshot.view["message"] != ""}>{@snapshot.view["message"]}</p>
        <table class="border-collapse text-center text-sm">
          <tbody>
            <tr :for={row <- rows}>
              <th class="pr-2 text-left">{row["color"]}</th>
              <td :if={row["offset"] > 0} colspan={row["offset"]}></td>
              <td
                :for={{owner, rank} <- Enum.with_index(row["cells"], 1)}
                class="border border-theme-border p-1"
              >
                <strong>{rank}</strong>
                <div class="text-xs">
                  {cond do
                    is_nil(owner) -> "Open"
                    owner == length(@snapshot.seats) -> "Blocked"
                    true -> seat_name(@snapshot, owner)
                  end}
                </div>
              </td>
            </tr>
          </tbody>
        </table>
        <p :for={{player, seat} <- Enum.with_index(@snapshot.view["players"])} class="text-sm">
          <strong>{seat_name(@snapshot, seat)}</strong>
          · {player["won"]} won
          · {if length(@snapshot.seats) == 2,
            do: "Target ≤ 4",
            else: "Prediction #{player["prediction"] || "–"}"} · Available colors: {Enum.join(
            player["colors"],
            ", "
          )}
        </p>
      </section>

      <section
        :if={@snapshot.view["fiefs"] && @snapshot.game_name == "For Northwood!"}
        class="space-y-3"
      >
        <h2 class="text-sm font-semibold text-theme-text">Fiefs</h2>
        <ul class="grid gap-2 sm:grid-cols-2">
          <li
            :for={fief <- @snapshot.view["fiefs"]}
            class="rounded-md border border-theme-border p-2 text-sm"
          >
            <strong>Target {fief["target"]}</strong>
            · {fief["stars"]} ★ · {fief["status"]}
            <div>{fief["ruler"]}</div>
          </li>
        </ul>
        <h2 class="text-sm font-semibold text-theme-text">Allies</h2>
        <ul>
          <li :for={ally <- @snapshot.view["allies"]} class="text-sm">
            <strong>{ally["name"]}</strong> · {ally["ability"]}
            <span :if={ally["used"]}> · Exhausted</span>
          </li>
        </ul>
      </section>

      <section
        :if={@snapshot.view["families"] && @snapshot.game_name in ["Generals", "General D"]}
        class="space-y-3 text-sm text-theme-text"
      >
        <div class="grid gap-3 sm:grid-cols-2">
          <div class="rounded-md border border-theme-border p-2">
            <h2 class="font-semibold">Your general</h2>
            <p>{@snapshot.view["general"] || "Not chosen yet"}</p>
            <h2 :if={@snapshot.view["powerUps"] != []} class="mt-2 font-semibold">
              Your power-ups
            </h2>
            <p :for={slot <- @snapshot.view["powerUps"]}>
              <strong>{slot["card"]}</strong> · {slot["power"]} · {slot["status"]}
            </p>
          </div>
          <div class="rounded-md border border-theme-border p-2">
            <h2 class="font-semibold">Families</h2>
            <p :for={family <- @snapshot.view["families"]}>
              <strong>{family["name"]}</strong>
              <span :if={family["objective"]}>· objective: {family["objective"]}</span>
              <span :if={family["circle"]}>· {family["circle"]}</span> · power: {family["power"]}
            </p>
          </div>
        </div>
        <ul class="space-y-1">
          <li :for={{player, seat} <- Enum.with_index(@snapshot.view["players"])}>
            <strong>{seat_name(@snapshot, seat)}</strong>
            · {player["tricks"]} tricks <span :if={player["pile"] != ""}>({player["pile"]})</span>
            · power-ups: {Enum.join(player["slots"], ", ")}
            <span :if={player["swap"]}>· {player["swap"]}</span>
            <span :if={player["general"]}>· general {player["general"]}</span>
            <span :if={player["result"]}>· {player["result"]}</span>
          </li>
        </ul>
        <ul class="list-disc pl-5 text-theme-muted">
          <li :for={note <- @snapshot.view["notes"]}>{note}</li>
        </ul>
      </section>

      <section :if={@drafting} id="draft-hand" class="space-y-3">
        <h2 class="text-sm font-semibold text-theme-text">Your hand</h2>
        <div class="flex flex-wrap gap-2">
          <.card :for={label <- @snapshot.view["drafted"]} label={label} />
          <span :if={@snapshot.view["drafted"] == []} class="text-sm italic text-theme-muted">
            No cards kept yet
          </span>
        </div>
      </section>

      <section class="space-y-3">
        <h2 class="text-sm font-semibold text-theme-text">
          {if @drafting, do: "Draft pack", else: "Your hand"}
        </h2>
        <div class="flex flex-wrap gap-2">
          <%= for card <- @table["hand"] do %>
            <button
              :if={MapSet.member?(@playable, card["id"])}
              type="button"
              phx-click="play"
              phx-value-move={card["id"]}
              class="rounded-md ring-2 ring-theme-accent hover:-translate-y-0.5"
            >
              <.card label={card["label"]} />
            </button>
            <span :if={!MapSet.member?(@playable, card["id"])} class={@your_turn && "opacity-50"}>
              <.card label={card["label"]} />
            </span>
          <% end %>
          <span :if={@table["hand"] == []} class="text-sm italic text-theme-muted">
            No cards
          </span>
        </div>
        <div :if={@other_moves != []} class="flex flex-wrap gap-2">
          <.button
            :for={move <- @other_moves}
            type="button"
            phx-click="play"
            phx-value-move={move["action"]}
          >
            {move["label"]}
          </.button>
        </div>
      </section>
    </div>
    """
  end

  attr :label, :string, required: true

  defp card(assigns) do
    ~H"""
    <span
      title={@label}
      class="inline-block rounded-md border border-theme-border bg-theme-panel px-2 py-1 font-semibold text-theme-text"
    >
      {@label}
    </span>
    """
  end

  defp banner_text(_snapshot, %{"gameOver" => true, "winners" => []} = table, _your_turn),
    do: "Game over. #{table["prompt"]}"

  defp banner_text(snapshot, %{"gameOver" => true, "winners" => winners}, _your_turn),
    do: "Game over: #{Enum.map_join(winners, " and ", &seat_name(snapshot, &1))} won"

  defp banner_text(_snapshot, table, true), do: table["prompt"]

  defp banner_text(snapshot, table, false),
    do: "Waiting for #{seat_name(snapshot, table["currentPlayer"])}. #{table["prompt"]}"

  defp seat_name(snapshot, seat) do
    case Enum.at(snapshot.seats, seat) do
      %{you: true, name: name} -> "#{name} (you)"
      %{name: name} -> name
      _ -> "Seat #{seat + 1}"
    end
  end
end
