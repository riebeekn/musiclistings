defmodule MusicListings.Parsing.VenueParsers.JunctionUndergroundParser do
  @moduledoc """
  Parser for extracting events from https://junctionunderground.ca/

  The site runs The Events Calendar, read through its REST API - see
  `EventsCalendarApiParser`.
  """
  @behaviour MusicListings.Parsing.VenueParser

  alias MusicListings.Parsing.VenueParsers.BaseParsers.EventsCalendarApiParser

  @impl true
  def source_url, do: EventsCalendarApiParser.source_url("https://junctionunderground.ca")

  @impl true
  defdelegate retrieve_events_fun, to: EventsCalendarApiParser

  @impl true
  defdelegate events(body), to: EventsCalendarApiParser

  @impl true
  defdelegate next_page_url(body, current_url), to: EventsCalendarApiParser

  @impl true
  def event_id(event) do
    EventsCalendarApiParser.event_id(event, "junction_underground")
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
  defdelegate ticket_url(event), to: EventsCalendarApiParser

  @impl true
  defdelegate details_url(event), to: EventsCalendarApiParser
end
