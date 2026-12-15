defmodule ParlorTricks.Room do
  @moduledoc """
  One game room: a lobby where players take seats, then a game where empty seats
  are played by the CPU.

  The room holds the engine state and is the only process that talks to the
  engine about it. Clients are told "something changed" over PubSub and then
  fetch their own snapshot, so hidden information never leaves the server.
  """
  use GenServer, restart: :temporary

  require Logger

  alias ParlorTricks.Game

  @registry ParlorTricks.RoomRegistry
  @max_ai_failures 3

  defstruct [
    :code,
    :game_id,
    :game,
    :host_id,
    :seats,
    status: :lobby,
    game_state: nil,
    # Bumped on every move so late AI results for an old state are ignored
    version: 0,
    trick_count: 0,
    ai_task: nil,
    ai_failures: 0,
    # monitor ref => player id, for every connected client
    clients: %{}
  ]

  ## Client API

  @doc "`num_players` must be one of the game's player counts; nil picks the largest."
  def start_link({code, game_id, num_players}) do
    GenServer.start_link(__MODULE__, {code, game_id, num_players}, name: via(code))
  end

  def via(code), do: {:via, Registry, {@registry, code}}

  def topic(code), do: "room:#{code}"

  @doc "Connect a client process. Takes a free seat while in the lobby, otherwise watches."
  def join(code, player_id, name), do: call(code, {:join, player_id, name, self()})

  def rename(code, player_id, name), do: call(code, {:rename, player_id, name})

  def start_game(code, player_id), do: call(code, {:start_game, player_id})

  @doc "Host only, in the lobby. Seated players move up if their seat is removed."
  def set_player_count(code, player_id, count),
    do: call(code, {:set_player_count, player_id, count})

  def play(code, player_id, move), do: call(code, {:play, player_id, move})

  @doc "Everything a given player is allowed to see."
  def snapshot(code, player_id), do: call(code, {:snapshot, player_id})

  defp call(code, msg) do
    GenServer.call(via(code), msg)
  catch
    :exit, {:noproc, _} -> {:error, :not_found}
  end

  ## Server

  @impl true
  def init({code, game_id, num_players}) do
    {:ok, game} = Game.fetch(game_id)
    seats = List.duplicate(nil, num_players || Enum.max(game.player_counts))
    schedule_idle_check()
    {:ok, %__MODULE__{code: code, game_id: game_id, game: game, seats: seats}}
  end

  @impl true
  def handle_call({:join, player_id, name, pid}, _from, room) do
    ref = Process.monitor(pid)
    room = %{room | clients: Map.put(room.clients, ref, player_id)}

    room =
      cond do
        seat_of(room, player_id) != nil -> set_name(room, player_id, name)
        room.status == :lobby -> take_seat(room, player_id, name)
        true -> room
      end

    broadcast(room)
    {:reply, {:ok, seat_of(room, player_id)}, room}
  end

  def handle_call({:rename, player_id, name}, _from, room) do
    room = set_name(room, player_id, name)
    broadcast(room)
    {:reply, :ok, room}
  end

  def handle_call({:set_player_count, player_id, count}, _from, room) do
    humans = Enum.reject(room.seats, &is_nil/1)

    cond do
      room.status != :lobby or player_id != room.host_id ->
        {:reply, {:error, "only the host can change the number of players"}, room}

      count not in room.game.player_counts ->
        {:reply, {:error, "#{room.game.name} can't be played with #{count} players"}, room}

      length(humans) > count ->
        {:reply, {:error, "there are already #{length(humans)} players seated"}, room}

      true ->
        {kept, removed} = Enum.split(room.seats, count)

        seats =
          if Enum.all?(removed, &is_nil/1) do
            # Keep everyone in their seat when only empty seats are removed
            kept ++ List.duplicate(nil, count - length(kept))
          else
            humans ++ List.duplicate(nil, count - length(humans))
          end

        room = %{room | seats: seats}
        broadcast(room)
        {:reply, :ok, room}
    end
  end

  def handle_call({:start_game, player_id}, _from, room) do
    cond do
      room.status != :lobby ->
        {:reply, {:error, "the game has already started"}, room}

      player_id != room.host_id ->
        {:reply, {:error, "only the host can start the game"}, room}

      true ->
        human_seats = for {%{type: :human}, seat} <- Enum.with_index(room.seats), do: seat
        seats = Enum.map(room.seats, &(&1 || %{type: :cpu, name: "CPU"}))

        case Game.new(room.game, length(room.seats), human_seats) do
          {:ok, game_state} ->
            room = %{room | seats: seats, game_state: game_state, status: :playing}
            {:reply, :ok, after_move(room)}

          {:error, reason} ->
            {:reply, {:error, reason}, room}
        end
    end
  end

  def handle_call({:play, player_id, move}, _from, room) do
    seat = seat_of(room, player_id)

    with :playing <- room.status,
         false <- is_nil(seat),
         {:ok, game_state} <- Game.apply_move(room.game, room.game_state, seat, move) do
      {:reply, :ok, after_move(%{room | game_state: game_state})}
    else
      {:error, reason} -> {:reply, {:error, reason}, room}
      _ -> {:reply, {:error, "you can't play right now"}, room}
    end
  end

  def handle_call({:snapshot, player_id}, _from, room) do
    {:reply, {:ok, build_snapshot(room, player_id)}, room}
  end

  @impl true
  def handle_info({:run_ai, version}, %{version: version, status: :playing} = room) do
    %{game: game, game_state: game_state} = room
    ai = Application.fetch_env!(:parlor_tricks, :ai)

    task =
      Task.Supervisor.async_nolink(ParlorTricks.TaskSupervisor, fn ->
        Game.ai_move(game, game_state, ai[:iterations], ai[:threads])
      end)

    {:noreply, %{room | ai_task: {task.ref, version}}}
  end

  def handle_info({:run_ai, _stale_version}, room), do: {:noreply, room}

  def handle_info({ref, result}, %{ai_task: {ref, version}} = room) do
    Process.demonitor(ref, [:flush])
    room = %{room | ai_task: nil}

    with ^version <- room.version,
         {:ok, move} <- result,
         {:ok, %{current_seat: seat}} <- Game.status(room.game, room.game_state),
         {:ok, game_state} <- Game.apply_move(room.game, room.game_state, seat, move) do
      {:noreply, after_move(%{room | game_state: game_state, ai_failures: 0})}
    else
      stale when is_integer(stale) -> {:noreply, room}
      error -> {:noreply, ai_failed(room, error)}
    end
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, %{ai_task: {ref, _}} = room) do
    {:noreply, ai_failed(%{room | ai_task: nil}, reason)}
  end

  # Result of a CPU search that was superseded (e.g. a human passed cards
  # while it ran); a newer search has already been scheduled if needed
  def handle_info({ref, _result}, room) when is_reference(ref) do
    Process.demonitor(ref, [:flush])
    {:noreply, room}
  end

  def handle_info({:DOWN, ref, :process, _pid, _reason}, room)
      when not is_map_key(room.clients, ref) do
    {:noreply, room}
  end

  def handle_info({:DOWN, ref, :process, _pid, _reason}, room) do
    {player_id, clients} = Map.pop(room.clients, ref)
    room = %{room | clients: clients}

    room =
      if room.status == :lobby and player_id not in Map.values(clients) do
        # Players who leave the lobby give up their seat. Once the game has
        # started the seat is kept so they can reconnect.
        free_seat(room, player_id)
      else
        room
      end

    if map_size(clients) == 0, do: schedule_idle_check()
    broadcast(room)
    {:noreply, room}
  end

  def handle_info(:idle_check, room) do
    if map_size(room.clients) == 0 do
      {:stop, :normal, room}
    else
      {:noreply, room}
    end
  end

  ## Helpers

  defp after_move(room) do
    room = %{room | version: room.version + 1}

    room =
      case Game.status(room.game, room.game_state) do
        {:ok, %{game_over: true}} ->
          %{room | status: :finished}

        {:ok, %{current_is_human: false, trick_count: trick_count}} ->
          ai = Application.fetch_env!(:parlor_tricks, :ai)
          # Leave the finished trick on the table for a moment before a CPU leads
          delay =
            if trick_count > room.trick_count,
              do: max(ai[:delay_ms], ai[:trick_pause_ms] || 0),
              else: ai[:delay_ms]

          Process.send_after(self(), {:run_ai, room.version}, delay)
          %{room | trick_count: trick_count}

        {:ok, %{trick_count: trick_count}} ->
          %{room | trick_count: trick_count}
      end

    broadcast(room)
    room
  end

  defp ai_failed(room, error) do
    Logger.error("Room #{room.code}: CPU move failed: #{inspect(error)}")
    failures = room.ai_failures + 1

    if failures <= @max_ai_failures do
      send(self(), {:run_ai, room.version})
    end

    %{room | ai_failures: failures}
  end

  defp seat_of(room, player_id) do
    Enum.find_index(room.seats, &match?(%{type: :human, id: ^player_id}, &1))
  end

  defp take_seat(room, player_id, name) do
    case Enum.find_index(room.seats, &is_nil/1) do
      nil ->
        room

      seat ->
        seats = List.replace_at(room.seats, seat, %{type: :human, id: player_id, name: name})
        %{room | seats: seats, host_id: room.host_id || player_id}
    end
  end

  defp free_seat(room, player_id) do
    case seat_of(room, player_id) do
      nil ->
        room

      seat ->
        room = %{room | seats: List.replace_at(room.seats, seat, nil)}
        if room.host_id == player_id, do: %{room | host_id: next_host(room)}, else: room
    end
  end

  defp next_host(room) do
    Enum.find_value(room.seats, fn
      %{type: :human, id: id} -> id
      _ -> nil
    end)
  end

  defp set_name(room, player_id, name) do
    case seat_of(room, player_id) do
      nil -> room
      seat -> %{room | seats: List.update_at(room.seats, seat, &%{&1 | name: name})}
    end
  end

  defp build_snapshot(room, player_id) do
    your_seat = seat_of(room, player_id)

    seats =
      for {seat, index} <- Enum.with_index(room.seats) do
        case seat do
          nil ->
            nil

          %{type: :cpu} ->
            %{type: :cpu, name: "CPU #{index + 1}", you: false, host: false}

          %{type: :human, id: id, name: name} ->
            %{type: :human, name: name, you: id == player_id, host: id == room.host_id}
        end
      end

    view =
      if room.game_state && your_seat do
        {:ok, view} = Game.view(room.game, room.game_state, your_seat)
        view
      end

    %{
      code: room.code,
      game_id: room.game_id,
      game_name: room.game.name,
      player_counts: room.game.player_counts,
      status: room.status,
      seats: seats,
      your_seat: your_seat,
      host: player_id == room.host_id,
      view: view
    }
  end

  defp broadcast(room) do
    Phoenix.PubSub.broadcast(ParlorTricks.PubSub, topic(room.code), {:room_updated, room.code})
  end

  defp schedule_idle_check do
    Process.send_after(self(), :idle_check, Application.fetch_env!(:parlor_tricks, :room_idle_ms))
  end
end
