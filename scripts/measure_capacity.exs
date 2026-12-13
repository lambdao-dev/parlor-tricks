# Measures CPU move time and room memory. Run with: mix run scripts/measure_capacity.exs
# See docs/capacity.md.
alias ParlorTricks.Games.{Hearts, Torchlit}
ai = Application.fetch_env!(:parlor_tricks, :ai)

IO.puts(
  "schedulers=#{System.schedulers_online()} dirty_cpu=#{:erlang.system_info(:dirty_cpu_schedulers_online)} ai=#{inspect(ai)}"
)

measure = fn name, game, state ->
  # Play a few CPU moves into the game, timing each search
  {times, state} =
    Enum.map_reduce(1..12, state, fn _, st ->
      {:ok, %{current_seat: seat}} = game.status(st)
      {us, {:ok, move}} = :timer.tc(fn -> game.ai_move(st, ai[:iterations], ai[:threads]) end)
      {:ok, st} = game.apply_move(st, seat, move)
      {us, st}
    end)

  ms = Enum.map(times, &div(&1, 1000))

  IO.puts(
    "#{name}: state #{byte_size(state)} B JSON; CPU move ms min/avg/max = #{Enum.min(ms)}/#{div(Enum.sum(ms), length(ms))}/#{Enum.max(ms)}"
  )
end

{:ok, s} = Torchlit.new(4, [])
measure.("torchlit", Torchlit, s)
{:ok, s} = Hearts.new(4, [])
measure.("hearts", Hearts, s)

# Memory of room processes: lobbies, then started CPU-only games
mem = fn -> :erlang.memory(:total) end
before = mem.()
codes = for _ <- 1..100, do: elem(ParlorTricks.Rooms.create("torchlit"), 1)
:erlang.garbage_collect()
IO.puts("100 empty rooms: +#{div(mem.() - before, 1024)} KiB total")
pids = for c <- codes, do: elem(hd(Registry.lookup(ParlorTricks.RoomRegistry, c)), 0)
procs = Enum.map(pids, &elem(Process.info(&1, :memory), 1))
IO.puts("lobby room process: ~#{div(Enum.sum(procs), 100)} B each")

# A started game: join a fake client, start
code = hd(codes)
ParlorTricks.Room.join(code, "p1", "P")
ParlorTricks.Room.start_game(code, "p1")
Process.sleep(500)
[{pid, _}] = Registry.lookup(ParlorTricks.RoomRegistry, code)
IO.puts("playing room process: #{elem(Process.info(pid, :memory), 1)} B")
