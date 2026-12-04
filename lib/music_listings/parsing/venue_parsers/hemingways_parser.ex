defmodule MusicListings.Parsing.VenueParsers.HemingwaysParser do
  @moduledoc """
  Parser for extracting events from https://hemingways.to/events

  The site's events are in a OneDuck widget (see `OneDuckParser`).  Only the
  events in the "Live Music" category are of interest, the rest are sports,
  trivia and the like (some uncategorised, so it's not enough to drop the
  non-music categories).  Titles are prefixed "Live Music: ", which is dropped.
  """
  @behaviour MusicListings.Parsing.VenueParser

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.VenueParsers.BaseParsers.OneDuckParser

  @venue_name "hemingways"
  @slug "hemingways"
  @title_prefix_regex ~r/^live music\s*[-–—:]\s*/i

  @impl true
  def source_url, do: OneDuckParser.source_url(@slug)

  @impl true
  defdelegate retrieve_events_fun, to: OneDuckParser

  @impl true
  def events(body) do
    body
    |> OneDuckParser.events()
    |> Enum.filter(fn event ->
      Enum.any?(event.categories, &(String.downcase(&1) == "live music"))
    end)
  end

  @impl true
  defdelegate next_page_url(body, current_url), to: OneDuckParser

  @impl true
  def event_id(event), do: OneDuckParser.event_id(@venue_name, event)

  @impl true
  def ignored_event_id(event), do: event_id(event)

  @impl true
  def event_title(event) do
    event
    |> OneDuckParser.event_title()
    |> String.replace(@title_prefix_regex, "")
  end

  @impl true
  def performers(event) do
    [event_title(event)]
    |> Performers.new()
  end

  @impl true
  defdelegate event_date(event), to: OneDuckParser

  @impl true
  defdelegate additional_dates(event), to: OneDuckParser

  @impl true
  defdelegate event_time(event), to: OneDuckParser

  @impl true
  defdelegate price(event), to: OneDuckParser

  @impl true
  defdelegate age_restriction(event), to: OneDuckParser

  @impl true
  defdelegate ticket_url(event), to: OneDuckParser

  @impl true
  defdelegate details_url(event), to: OneDuckParser
end
