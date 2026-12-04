defmodule MusicListings.Parsing.VenueParsers.BovineParser do
  @moduledoc """
  Parser for extracting events from https://www.bovinesexclub.com/

  The site's Elfsight widget keeps its events in a separate source (see
  `ElfsightParser`).
  """
  @behaviour MusicListings.Parsing.VenueParser

  alias MusicListings.Parsing.VenueParsers.BaseParsers.ElfsightParser

  @widget_id "235dbcca-3a0a-4622-a874-ce1dd5f36933"

  @impl true
  def source_url,
    do:
      "https://core.service.elfsight.com/p/boot/?page=https%3A%2F%2Fwww.bovinesexclub.com%2F&w=#{@widget_id}"

  @impl true
  def retrieve_events_fun, do: ElfsightParser.retrieve_source_events_fun(@widget_id)

  @impl true
  defdelegate events(body), to: ElfsightParser, as: :source_events

  @impl true
  defdelegate next_page_url(body, current_url), to: ElfsightParser

  @impl true
  defdelegate event_id(event), to: ElfsightParser, as: :source_event_id

  @impl true
  defdelegate ignored_event_id(event), to: ElfsightParser, as: :source_event_id

  @impl true
  defdelegate event_title(event), to: ElfsightParser

  @impl true
  defdelegate performers(event), to: ElfsightParser

  @impl true
  defdelegate event_date(event), to: ElfsightParser, as: :source_event_date

  @impl true
  defdelegate additional_dates(event), to: ElfsightParser

  @impl true
  defdelegate event_time(event), to: ElfsightParser

  @impl true
  defdelegate price(event), to: ElfsightParser

  @impl true
  defdelegate age_restriction(event), to: ElfsightParser

  @impl true
  defdelegate ticket_url(event), to: ElfsightParser

  @impl true
  def details_url(event) do
    "https://www.bovinesexclub.com/#calendar-#{@widget_id}-event-#{event["id"]}"
  end
end
