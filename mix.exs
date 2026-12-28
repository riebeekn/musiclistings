defmodule MusicListings.MixProject do
  use Mix.Project

  def project do
    [
      app: :music_listings,
      version: "0.1.0",
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      # Don't resolve to releases less than a week old, so a compromised or broken version has
      # time to be caught.  Matches the Dependabot cooldown.  Hex lifts it for a package whose
      # locked version has a security advisory.
      hex: [cooldown: "7d"],
      test_coverage: [tool: ExCoveralls],
      # Docs
      name: "Music Listings",
      docs: [
        main: "MusicListings",
        source_url: "https://github.com/riebeekn/musiclistings",
        formatters: ["html"]
      ],
      dialyzer: [
        plt_local_path: "_dialyzer",
        plt_core_path: "_dialyzer",
        plt_add_apps: [:mix],
        ignore_warnings: ".dialyzer_ignore.exs"
      ],
      listeners: [Phoenix.CodeReloader]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {MusicListings.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:bcrypt_elixir, "~> 4.0"},
      {:phoenix, "~> 1.8.0"},
      {:phoenix_ecto, "~> 4.6"},
      {:ecto_sql, "~> 3.12"},
      {:postgrex, ">= 0.0.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_view, "~> 1.1"},
      {:phoenix_live_dashboard, "~> 0.9.0"},
      {:lazy_html, ">= 0.0.0", only: :test},
      {:swoosh, "~> 1.5"},
      {:finch, "~> 0.13"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, "~> 1.0"},
      {:jason, "~> 1.2"},
      {:dns_cluster, "~> 0.3.0"},
      {:bandit, "~> 1.5"},
      {:req, "~> 0.7.5"},
      {:brotli, "~> 0.3.0"},
      {:meeseeks, "~> 0.19.0"},
      {:oban, "~> 2.17"},
      {:premailex, "~> 1.0"},
      {:mjml, "~> 6.0"},
      # mjml 6.0 pins rustler_precompiled ~> 0.9.0 and meeseeks_html5ever 0.15 pins ~> 0.8.2,
      # so no version satisfies both.  Override to 0.10, which both load their NIFs with fine.
      # Remove once meeseeks_html5ever allows 0.9+ (and mjml allows 0.10, or drop back to 0.9).
      {:rustler_precompiled, "~> 0.10.0", override: true},
      {:tz, "~> 0.28"},
      {:scrivener_ecto, "~> 3.0"},
      {:redirect, "~> 0.4.0"},
      {:goal, "~> 1.0"},
      {:phoenix_turnstile, "~> 1.0"},
      {:nimble_csv, "~> 1.2"},
      {:fun_with_flags, "~> 1.13"},
      {:honeybadger, "~> 0.23"},
      # build / dev / test related deps
      {:swoosh_gallery, "~> 0.2.0"},
      {:esbuild, "~> 0.8", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.2", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.1.1",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.3", only: [:dev], runtime: false},
      {:ex_doc, "~> 0.27", only: :dev, runtime: false},
      {:excoveralls, "~> 0.10", only: :test},
      {:mix_audit, "~> 2.0", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.13", only: [:dev, :test], runtime: false},
      {:soundcheck, "~> 0.4", only: [:dev, :test], runtime: false},
      {:eunomo, "~> 3.0.0", only: [:dev, :test], runtime: false},
      {:ex_machina, "~> 2.8.0", only: :test}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup", "assets.setup", "assets.build"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["tailwind music_listings", "esbuild music_listings"],
      "assets.deploy": [
        "tailwind music_listings --minify",
        "esbuild music_listings --minify",
        "phx.digest"
      ],
      check: [
        "format",
        "cmd mix hex.audit",
        "deps.audit --ignore-file .mix_audit_ignore",
        "otp.audit",
        "sobelow --config --exit low",
        "deps.unlock --check-unused",
        "compile --warnings-as-errors",
        "credo --strict",
        "xref graph --label compile-connected --fail-above 0",
        "xref graph --format cycles --fail-above 2",
        "dialyzer --list-unused-filters",
        "docs"
      ]
    ]
  end
end
