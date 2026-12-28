# Lives outside lib/ as Credo isn't available in prod, so it isn't compiled with the app
Code.require_file("../../credo_checks/direct_meeseeks_usage.ex", __DIR__)

defmodule MusicListings.CredoChecks.DirectMeeseeksUsageTest do
  use Credo.Test.Case, async: true

  alias MusicListings.CredoChecks.DirectMeeseeksUsage

  setup_all do
    {:ok, _apps} = Application.ensure_all_started(:credo)
    :ok
  end

  defp check(body) do
    """
    defmodule SomeParser do
      #{body}
    end
    """
    |> to_source_file()
    |> run_check(DirectMeeseeksUsage)
  end

  describe "allowed usage" do
    test "importing Meeseeks.CSS" do
      "import Meeseeks.CSS" |> check() |> refute_issues()
      "import Meeseeks.CSS, only: [css: 1]" |> check() |> refute_issues()
    end

    test "typespecs" do
      "@callback events(String.t()) :: [Meeseeks.Result.t()]" |> check() |> refute_issues()
      "@spec title(Meeseeks.Result.t()) :: String.t()" |> check() |> refute_issues()
      "@type t :: %{raw_event: Meeseeks.Result.t()}" |> check() |> refute_issues()
    end

    test "going through Selectors" do
      ~s|def title(event), do: Selectors.text(event, css(".title"))|
      |> check()
      |> refute_issues()
    end
  end

  describe "disallowed usage" do
    test "function calls" do
      "def title(event), do: Meeseeks.text(event)"
      |> check()
      |> assert_issue(%{line_no: 2, trigger: "Meeseeks"})

      ~s|def id(event), do: Meeseeks.Result.attr(event, "id")|
      |> check()
      |> assert_issue(%{trigger: "Meeseeks.Result"})
    end

    test "function captures" do
      "def titles(events), do: Enum.map(events, &Meeseeks.text/1)" |> check() |> assert_issue()
    end

    test "matching on structs" do
      "def events(%Meeseeks.Document{} = document), do: document" |> check() |> assert_issue()
    end

    test "aliases and other imports" do
      "alias Meeseeks.Result" |> check() |> assert_issue()
      "alias Meeseeks.{Document, Result}" |> check() |> assert_issue()
      "import Meeseeks.XPath" |> check() |> assert_issue()
    end
  end
end
