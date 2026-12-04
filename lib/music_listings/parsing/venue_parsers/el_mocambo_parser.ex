defmodule MusicListings.Parsing.VenueParsers.ElMocamboParser do
  @moduledoc """
  Parser for extracting events from https://elmocambo.com/

  The site runs The Events Calendar, read through its REST API - see
  `EventsCalendarApiParser`.
  """
  @behaviour MusicListings.Parsing.VenueParser

  import Meeseeks.CSS

  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Selectors
  alias MusicListings.Parsing.VenueParsers.BaseParsers.EventsCalendarApiParser

  # Events that leave the plugin's Website field empty instead label a link
  # "GET TICKETS HERE!" in their description.  The description also carries
  # unrelated links (a trailer, a charity the show supports), so the ticket link
  # is found by its label rather than by position.
  @ticket_link_text_regex ~r/\btickets?\b/i

  @impl true
  def source_url, do: EventsCalendarApiParser.source_url("https://elmocambo.com")

  @impl true
  defdelegate retrieve_events_fun, to: EventsCalendarApiParser

  @impl true
  defdelegate events(body), to: EventsCalendarApiParser

  @impl true
  defdelegate next_page_url(body, current_url), to: EventsCalendarApiParser

  @impl true
  def event_id(event) do
    EventsCalendarApiParser.event_id(event, "el_mocambo")
  end

  @impl true
  def ignored_event_id(event) do
    event_id(event)
  end

  @impl true
  defdelegate event_title(event), to: EventsCalendarApiParser

  @impl true
  defdelegate performers(event), to: EventsCalendarApiParser

  @impl true
  defdelegate event_date(event), to: EventsCalendarApiParser

  @impl true
  defdelegate additional_dates(event), to: EventsCalendarApiParser

  @impl true
  defdelegate event_time(event), to: EventsCalendarApiParser

  @impl true
  defdelegate price(event), to: EventsCalendarApiParser

  @impl true
  defdelegate age_restriction(event), to: EventsCalendarApiParser

  @impl true
  def ticket_url(event) do
    case EventsCalendarApiParser.ticket_url(event) do
      nil -> ticket_url_from_description(event["description"])
      ticket_url -> ticket_url
    end
  end

  @impl true
  defdelegate details_url(event), to: EventsCalendarApiParser

  defp ticket_url_from_description(description)
       when is_binary(description) and description != "" do
    description
    |> Selectors.all_matches(css("a[href]"))
    |> Enum.find(&Regex.match?(@ticket_link_text_regex, Selectors.text(&1)))
    |> case do
      nil -> nil
      link -> link |> Selectors.attr("href") |> ParseHelpers.sanitize_ticket_url()
    end
  end

  defp ticket_url_from_description(_no_description), do: nil
end
