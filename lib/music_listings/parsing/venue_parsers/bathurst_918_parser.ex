defmodule MusicListings.Parsing.VenueParsers.Bathurst918Parser do
  @moduledoc """
  Parser for extracting events from https://www.918bathurst.com/events

  The site is a React app whose events page is filled in by JavaScript from the
  venue's Supabase project.  This parser reads the same table the page does, through
  Supabase's REST API, using the public `anon` key shipped in the site's JavaScript
  bundle (it's meant to be public: every visitor's browser sends it), i.e.

      [%{"id" => "...",
         "name" => "Westelaken - In it for the Lack - Album Release",
         "event_date" => "2026-11-27",
         "end_date" => nil,
         "event_time" => "20:00:00",
         "price" => 20.0,
         "price_display" => nil,
         "event_link" => "https://dandelion.events/e/g8hg7",
         "is_private" => false}]

  Private bookings are skipped, as are runs of several days: those are the centre's
  exhibitions.

  The page used to be rendered through Firecrawl, but it was sometimes captured
  before its events had loaded, which looks the same as having none.  The id is still
  built from the title and date, as it was then, so stored events keep matching.

  If the venue rotates the key, the new one is in the site's JS bundle (look for
  `supabase.co`).
  """
  @behaviour MusicListings.Parsing.VenueParser

  alias MusicListings.HttpClient
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListingsUtilities.DateHelpers

  @events_page_url "https://www.918bathurst.com/events"
  @events_url "https://lnljbwdkcimjnjxnvyun.supabase.co/rest/v1/events"
  @anon_key "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxubGpid2RrY2ltam5qeG52eXVuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTk1NTc5ODUsImV4cCI6MjA3NTEzMzk4NX0.ytmKMdpXFQvaEuQEknlUS3CcFBBakaf6THTBdj5-pR0"
  @fields "id,name,event_date,end_date,event_time,price,price_display,event_link,is_private"

  @impl true
  def source_url do
    query =
      URI.encode_query(%{
        "select" => @fields,
        "event_date" => "gte.#{DateHelpers.today()}",
        "order" => "event_date.asc"
      })

    "#{@events_url}?#{query}"
  end

  @impl true
  def retrieve_events_fun do
    fn url ->
      HttpClient.get(url, [
        {"apikey", @anon_key},
        {"authorization", "Bearer #{@anon_key}"},
        {"accept", "application/json"}
      ])
    end
  end

  @impl true
  def events(body) do
    body
    |> ParseHelpers.maybe_decode!()
    |> Enum.filter(&listed?/1)
  end

  @impl true
  def next_page_url(_body, _current_url), do: nil

  @impl true
  def event_id(event) do
    ParseHelpers.build_id_from_title_and_date(
      "918_bathurst_#{event_title(event)}",
      event_date(event)
    )
  end

  @impl true
  def ignored_event_id(event), do: event_id(event)

  @impl true
  def event_title(event) do
    event["name"]
    |> String.split()
    |> Enum.join(" ")
  end

  @impl true
  def performers(event) do
    [event_title(event)]
    |> Performers.new()
  end

  @impl true
  def event_date(event), do: Date.from_iso8601!(event["event_date"])

  @impl true
  def additional_dates(_event), do: []

  @impl true
  def event_time(%{"event_time" => time}) when is_binary(time) do
    case Time.from_iso8601(time) do
      {:ok, time} -> time
      {:error, _reason} -> nil
    end
  end

  def event_time(_event), do: nil

  # As on the site: the venue's own wording if there is any, otherwise the amount,
  # and no amount is shown as "Free"
  @impl true
  def price(event) do
    display = String.trim(event["price_display"] || "")
    amount = event["price"]

    cond do
      display != "" -> Price.new(display)
      is_number(amount) and amount > 0 -> amount |> format_amount() |> Price.new()
      true -> Price.new("free")
    end
  end

  @impl true
  def age_restriction(_event), do: :unknown

  @impl true
  def ticket_url(%{"event_link" => "http" <> _rest = url}) do
    ParseHelpers.sanitize_ticket_url(url)
  end

  def ticket_url(_event), do: nil

  # Events don't have a page of their own, just a popup on the events page
  @impl true
  def details_url(_event), do: @events_page_url

  defp listed?(event) do
    event["is_private"] != true and not multi_day?(event) and
      (event["name"] || "") =~ ~r/[[:alnum:]]/u
  end

  # ISO dates, so they compare as strings
  defp multi_day?(event) do
    is_binary(event["end_date"]) and event["end_date"] > event["event_date"]
  end

  defp format_amount(amount), do: "$#{:erlang.float_to_binary(amount / 1, decimals: 2)}"
end
