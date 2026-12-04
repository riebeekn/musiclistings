defmodule MusicListings.Parsing.VenueParsers.PilotParser do
  @moduledoc """
  Parser for extracting events from https://www.thepilot.ca/events

  The site's own event listing is empty: the events page embeds a OneDuck
  events widget in an iframe, so the widget's page is crawled instead.  Each
  event is an `article.event` card, i.e.

      <article class="event" id="event-43" data-categories="12">
        <h2 class="event__title"><a href=".../embed/events/the-pilot/43">Revolution Rock Revue</a></h2>
        <div class="event__date">Friday, Dec 18 · 7:00 pm – 11:00 pm</div>
        <a class="button event__tickets" href="https://www.eventbrite.ca/e/...">Get tickets</a>
      </article>

  The date only carries a year for events after the current year, so it's
  inferred from the month and day otherwise.  The widget lists everything the
  bar puts on, so "CLOSED" notices and events filed only under a non-music
  category (sports, trivia) are skipped.  Music isn't always categorised (the
  jazz matinées have no category), so events are kept unless they're known not
  to be music, rather than only keeping the "Live Music" category.

  The widget's numeric event id - each occurrence of a recurring event gets
  its own - keys the event.
  """
  @behaviour MusicListings.Parsing.VenueParser

  import Meeseeks.CSS

  alias MusicListings.HttpClient
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.Selectors

  @source_url "https://controlcenter.oneduck.ca/embed/events/pilot"

  @non_music_categories ~w(afl nfl nhl nba mlb mls rugby soccer ufc trivia)
  @closed_title ~r/^closed\b/i

  # [weekday,] month day[, year] · start – end
  @date_time ~r/^(?:[a-z]+day,?\s+)?(?<month>[a-z]+)\.?\s+(?<day>\d{1,2})(?:,\s*(?<year>\d{4}))?\s*·\s*(?<time>\d{1,2}(?::\d{2})?\s*[ap]\.?m\.?)/iu

  @impl true
  def source_url, do: @source_url

  @impl true
  def retrieve_events_fun do
    fn url -> HttpClient.get(url) end
  end

  @impl true
  def events(body) do
    non_music_ids = non_music_category_ids(body)

    body
    |> Selectors.all_matches(css("article.event"))
    |> Enum.reject(&(closed?(&1) or non_music?(&1, non_music_ids)))
    |> Enum.map(&parse_event/1)
    |> Enum.reject(&is_nil/1)
  end

  @impl true
  def next_page_url(_body, _current_url), do: nil

  @impl true
  def event_id(event), do: "pilot_oneduck_#{event.id}"

  @impl true
  def ignored_event_id(event), do: event_id(event)

  @impl true
  def event_title(event), do: event.title

  @impl true
  def performers(event) do
    [event.title]
    |> Performers.new()
  end

  @impl true
  def event_date(event), do: event.date

  @impl true
  def additional_dates(_event), do: []

  @impl true
  def event_time(event), do: event.time

  @impl true
  def price(_event), do: Price.unknown()

  @impl true
  def age_restriction(_event), do: :unknown

  @impl true
  def ticket_url(event), do: event.ticket_url

  @impl true
  def details_url(event), do: event.details_url

  # The filter buttons map each category id to its name
  defp non_music_category_ids(body) do
    body
    |> Selectors.all_matches(css("button.filter__btn"))
    |> Enum.filter(fn button ->
      button
      |> Selectors.text()
      |> String.trim()
      |> String.downcase()
      |> Kernel.in(@non_music_categories)
    end)
    |> MapSet.new(&Selectors.attr(&1, "data-category"))
  end

  defp closed?(card), do: card |> title() |> Kernel.=~(@closed_title)

  defp non_music?(card, non_music_ids) do
    case card
         |> Selectors.attr("data-categories")
         |> to_string()
         |> String.split(~r/[\s,]+/, trim: true) do
      [] -> false
      category_ids -> Enum.all?(category_ids, &MapSet.member?(non_music_ids, &1))
    end
  end

  defp parse_event(card) do
    with "event-" <> id <- Selectors.attr(card, "id"),
         date_time when is_binary(date_time) <- Selectors.text(card, css(".event__date")),
         %{"month" => month, "day" => day, "year" => year, "time" => time} <-
           Regex.named_captures(@date_time, String.trim(date_time)),
         {:ok, date} <- build_date(year, month, day),
         {:ok, time} <- ParseHelpers.build_time_from_time_string(time) do
      %{
        id: id,
        title: title(card),
        date: date,
        time: time,
        details_url: Selectors.url(card, css(".event__title a")),
        ticket_url: Selectors.url(card, css("a.event__tickets"))
      }
    else
      _unreadable -> nil
    end
  end

  defp title(card) do
    card
    |> Selectors.text(css(".event__title"))
    |> to_string()
    # titles can carry non-breaking spaces
    |> String.replace(~r/\s+/u, " ")
    |> String.trim()
  end

  defp build_date("", month, day), do: ParseHelpers.build_date_from_month_day_strings(month, day)

  defp build_date(year, month, day),
    do: ParseHelpers.build_date_from_year_month_day_strings(year, month, day)
end
