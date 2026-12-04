defmodule MusicListings.Parsing.VenueParsers.BaseParsers.EventsCalendarApiParser do
  @moduledoc """
  Base parser for WordPress sites running The Events Calendar plugin (`tribe-events`),
  read through the plugin's REST API at `/wp-json/tribe/events/v1/events`.

  The API serves every upcoming event as JSON, with a price and ticket link the
  listing page's ld+json leaves out, i.e.

      %{"events" => [%{"id" => 6722,
                       "title" => "Orhan Zeynalli &#8211; live onstage",
                       "url" => "https://www.revivaleventvenue.ca/event/orhan-zeynalli-live-onstage/",
                       "status" => "publish",
                       "start_date" => "2026-12-05 19:30:00",
                       "all_day" => false,
                       "cost" => "$88.75",
                       "cost_details" => %{"values" => ["88.75"], ...},
                       "website" => "https://www.tickettailor.com/events/bakuproduction/2435389",
                       "description" => "<p>...</p>",
                       ...}],
        "total_pages" => 1,
        "next_rest_url" => "..."}

  `next_rest_url` is only present when there's another page.
  """
  alias MusicListings.HttpClient
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price

  @doc """
  The API's listing url for a site, given its root url (without a trailing slash)
  """
  def source_url(site_url), do: "#{site_url}/wp-json/tribe/events/v1/events?per_page=50"

  def retrieve_events_fun do
    fn url -> HttpClient.get(url) end
  end

  def events(body) do
    body
    |> ParseHelpers.maybe_decode!()
    |> case do
      %{"events" => events} when is_list(events) -> Enum.filter(events, &listed?/1)
      _unexpected_shape -> []
    end
  end

  def next_page_url(body, _current_url) do
    case ParseHelpers.maybe_decode!(body) do
      %{"next_rest_url" => next_url} when is_binary(next_url) and next_url != "" -> next_url
      _last_page -> nil
    end
  end

  @doc """
  An id built from the venue and the event's WordPress post id.  Each occurrence
  of a recurring event is its own post, and a post keeps its id when the event is
  rescheduled, so the stored event is updated rather than duplicated.
  """
  def event_id(event, venue_name), do: "#{venue_name}_#{event["id"]}"

  def event_title(event) do
    event["title"]
    |> ParseHelpers.fix_encoding()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  def performers(event) do
    [event_title(event)]
    |> Performers.new()
  end

  def event_date(event), do: event |> start_datetime() |> NaiveDateTime.to_date()

  def additional_dates(_event), do: []

  def event_time(%{"all_day" => true}), do: nil
  def event_time(event), do: event |> start_datetime() |> NaiveDateTime.to_time()

  # `cost_details.values` holds the bare amounts (one, or the low and high of a
  # range).  It's empty for a free or unpriced event, in which case the display
  # string ("Free", or "") is all there is.
  def price(event) do
    case get_in(event, ["cost_details", "values"]) do
      [_amount | _rest] = amounts -> amounts |> Enum.join("-") |> Price.new()
      _no_amounts -> Price.new(event["cost"])
    end
  end

  def age_restriction(_event), do: :unknown

  # The link is stored HTML escaped, so "&amp;" separates its query params
  def ticket_url(event) do
    case event["website"] do
      url when is_binary(url) and url != "" ->
        url |> ParseHelpers.fix_encoding() |> ParseHelpers.sanitize_ticket_url()

      _no_url ->
        nil
    end
  end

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
