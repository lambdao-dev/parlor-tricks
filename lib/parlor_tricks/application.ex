defmodule ParlorTricks.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      ParlorTricksWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:parlor_tricks, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: ParlorTricks.PubSub},
      {Registry, keys: :unique, name: ParlorTricks.RoomRegistry},
      {Task.Supervisor, name: ParlorTricks.TaskSupervisor},
      # Caps how many rooms can exist at once, so room spam can't exhaust the node
      {DynamicSupervisor,
       name: ParlorTricks.RoomSupervisor,
       strategy: :one_for_one,
       max_children: Application.fetch_env!(:parlor_tricks, :max_rooms)},
      # Start to serve requests, typically the last entry
      ParlorTricksWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: ParlorTricks.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    ParlorTricksWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
