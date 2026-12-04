defmodule MusicListings.Parsing.VenueParsers.PilotParser do
  @moduledoc """
  Parser for extracting events from https://www.thepilot.ca/events

  The site's own event listing is empty: its events are in a OneDuck widget
  (see `OneDuckParser`).  The widget lists everything the bar puts on, and music
  isn't always categorised (the jazz matinées have no category), so events are
  kept unless they're only in categories known not to be music (sports,
  trivia), rather than only keeping the "Live Music" category.
  """
  @behaviour MusicListings.Parsing.VenueParser

  alias MusicListings.Parsing.VenueParsers.BaseParsers.OneDuckParser

  @venue_name "pilot"
  @slug "pilot"
  @non_music_categories ~w(afl nfl nhl nba mlb mls rugby soccer ufc trivia)

  @impl true
  def source_url, do: OneDuckParser.source_url(@slug)

  @impl true
  defdelegate retrieve_events_fun, to: OneDuckParser

  @impl true
  def events(body) do
    body
    |> OneDuckParser.events()
    |> Enum.reject(&non_music?/1)
  end

  defp non_music?(%{categories: []}), do: false

  defp non_music?(%{categories: categories}) do
    Enum.all?(categories, &(String.downcase(&1) in @non_music_categories))
  end

  @impl true
  defdelegate next_page_url(body, current_url), to: OneDuckParser

  @impl true
  def event_id(event), do: OneDuckParser.event_id(@venue_name, event)

  @impl true
  def ignored_event_id(event), do: event_id(event)

  @impl true
  defdelegate event_title(event), to: OneDuckParser

  @impl true
  defdelegate performers(event), to: OneDuckParser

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
