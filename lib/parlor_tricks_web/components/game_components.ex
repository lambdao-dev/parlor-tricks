defmodule ParlorTricksWeb.GameComponents do
  @moduledoc """
  Pieces shared by every game board: the turn banner (which also drives the
  turn bell in app.js) and the bell toggle.

  Boards set `data-theme` on their root and style themselves with the
  `theme-*` colors, so these components follow the game's theme.
  """
  use ParlorTricksWeb, :html

  @doc """
  The prompt at the top of a board. When it is your turn it is highlighted and
  pulses. Its `data-your-turn` attribute is watched by the `TurnSignal` hook,
  which rings the bell when your turn starts.
  """
  attr :your_turn, :boolean, required: true
  attr :game_over, :boolean, default: false
  attr :label, :string, required: true, doc: "used for the browser notification"
  slot :inner_block, required: true

  def turn_banner(assigns) do
    ~H"""
    <div
      id="turn-banner"
      phx-hook="TurnSignal"
      data-your-turn={to_string(@your_turn)}
      data-label={@label}
      role="status"
      aria-live="polite"
      class={[
        "flex items-center gap-3 rounded-lg border px-4 py-3 text-sm font-medium",
        cond do
          @your_turn ->
            "animate-turn-pulse border-theme-accent bg-theme-accent-soft text-theme-accent-text text-base font-semibold"

          @game_over ->
            "border-emerald-400 bg-emerald-50 text-emerald-900"

          true ->
            "border-theme-border bg-theme-panel text-theme-muted"
        end
      ]}
    >
      <span
        :if={@your_turn}
        class="shrink-0 rounded bg-theme-accent px-2 py-0.5 text-xs font-bold uppercase tracking-wide text-white"
      >
        Your turn
      </span>
      <.icon :if={!@your_turn and !@game_over} name="hero-clock" class="h-4 w-4 shrink-0" />
      <span class="flex-1">{render_slot(@inner_block)}</span>
      <.bell />
    </div>
    """
  end

  @doc """
  Toggles a chime (and a browser notification when the tab is in the
  background) each time your turn starts. The setting lives in the browser, so
  the button is left to the `TurnBell` hook.
  """
  def bell(assigns) do
    ~H"""
    <button
      id="turn-bell"
      type="button"
      phx-hook="TurnBell"
      phx-update="ignore"
      aria-pressed="false"
      title="Ring a bell when it's your turn"
      class="group shrink-0 rounded-md p-1 text-theme-muted hover:bg-theme-border/50 aria-pressed:text-theme-accent"
    >
      <span class="hero-bell-slash h-5 w-5 group-aria-pressed:hidden" />
      <span class="hero-bell-alert-solid hidden h-5 w-5 group-aria-pressed:inline-block" />
      <span class="sr-only">Turn bell</span>
    </button>
    """
  end
end
