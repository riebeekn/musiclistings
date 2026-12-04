defmodule MusicListings.Parsing.VenueParsers.RevivalParser do
  @moduledoc """
  Parser for extracting events from https://www.revivaleventvenue.ca/events/

  The site runs WordPress with The Events Calendar plugin, whose REST API serves
  the listing as JSON, i.e.

      %{"events" => [%{"id" => 6722,
                       "title" => "Orhan Zeynalli &#8211; live onstage",
                       "url" => "https://www.revivaleventvenue.ca/event/orhan-zeynalli-live-onstage/",
                       "start_date" => "2026-12-05 19:30:00",
                       "all_day" => false,
                       "cost" => "$88.75",
                       "cost_details" => %{"values" => ["88.75"], ...},
                       "website" => "https://www.tickettailor.com/events/bakuproduction/2435389",
                       ...}],
        "total_pages" => 1,
        "next_rest_url" => "..."}

  `next_rest_url` is only present when there's another page.
  """
  @behaviour MusicListings.Parsing.VenueParser

  alias MusicListings.HttpClient
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price

  @impl true
  def source_url,
    do: "https://www.revivaleventvenue.ca/wp-json/tribe/events/v1/events?per_page=50"

  @impl true
  def retrieve_events_fun do
    fn url -> HttpClient.get(url) end
  end

  @impl true
  def events(body) do
    body
    |> ParseHelpers.maybe_decode!()
    |> case do
      %{"events" => events} when is_list(events) -> Enum.filter(events, &listed?/1)
      _unexpected_shape -> []
    end
  end

  @impl true
  def next_page_url(body, _current_url) do
    case ParseHelpers.maybe_decode!(body) do
      %{"next_rest_url" => next_url} when is_binary(next_url) and next_url != "" -> next_url
      _last_page -> nil
    end
  end

  # Each occurrence of a recurring event is its own post with its own id
  @impl true
  def event_id(event), do: "revival_#{event["id"]}"

  @impl true
  def ignored_event_id(event), do: event_id(event)

  @impl true
  def event_title(event) do
    event["title"]
    |> ParseHelpers.fix_encoding()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  @impl true
  def performers(event) do
    [event_title(event)]
    |> Performers.new()
  end

  @impl true
  def event_date(event), do: event |> start_datetime() |> NaiveDateTime.to_date()

  @impl true
  def additional_dates(_event), do: []

  @impl true
  def event_time(%{"all_day" => true}), do: nil
  def event_time(event), do: event |> start_datetime() |> NaiveDateTime.to_time()

  # `cost_details.values` holds the bare amounts (one, or the low and high of a
  # range).  It's empty for a free or unpriced event, in which case the display
  # string ("Free", or "") is all there is.
  @impl true
  def price(event) do
    case get_in(event, ["cost_details", "values"]) do
      [_amount | _rest] = amounts -> amounts |> Enum.join("-") |> Price.new()
      _no_amounts -> Price.new(event["cost"])
    end
  end

  @impl true
  def age_restriction(_event), do: :unknown

  # The link is stored HTML escaped, so "&amp;" separates its query params
  @impl true
  def ticket_url(event) do
    case event["website"] do
      url when is_binary(url) and url != "" ->
        url |> ParseHelpers.fix_encoding() |> ParseHelpers.sanitize_ticket_url()

      _no_url ->
        nil
    end
  end

  @impl true
  def details_url(event), do: event["url"]

  defp listed?(event) do
    event["status"] == "publish" and event["hide_from_listings"] != true and
      is_binary(event["start_date"])
  end

  # The plugin's `start_date` is the venue's (Toronto) wall clock time
  defp start_datetime(event) do
    NaiveDateTime.from_iso8601!(event["start_date"])
  end
end
