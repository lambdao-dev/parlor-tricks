# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :parlor_tricks,
  generators: [timestamp_type: :utc_datetime]

# CPU players. Each search runs on a dirty CPU scheduler with `threads` threads,
# so keep threads low when many rooms run at once. `delay_ms` is a pause before
# each CPU move so humans can follow along.
config :parlor_tricks, :ai, iterations: 1000, threads: 2, delay_ms: 700, trick_pause_ms: 2000

# Rooms shut down after this long with nobody connected
config :parlor_tricks, :room_idle_ms, :timer.minutes(30)

# Most rooms that can exist at once on a node (lobbies, games and finished
# games until they close). Override in production with MAX_ROOMS.
config :parlor_tricks, :max_rooms, 200

# Configures the endpoint
config :parlor_tricks, ParlorTricksWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: ParlorTricksWeb.ErrorHTML, json: ParlorTricksWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: ParlorTricks.PubSub,
  live_view: [signing_salt: "67uqp2VH"]

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.17.11",
  parlor_tricks: [
    args:
      ~w(js/app.js --bundle --target=es2017 --outdir=../priv/static/assets --external:/fonts/* --external:/images/*),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => Path.expand("../deps", __DIR__)}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "3.4.3",
  parlor_tricks: [
    args: ~w(
      --config=tailwind.config.js
      --input=css/app.css
      --output=../priv/static/assets/app.css
    ),
    cd: Path.expand("../assets", __DIR__)
  ]

# Configures Elixir's Logger
config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
