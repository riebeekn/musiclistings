defmodule MusicListings.Parsing.VenueParsers.BaseParsers.OneDuckParser do
  @moduledoc """
  Base parser for venues listing their events with the OneDuck events widget.

  The venue's site embeds the widget in an iframe (look for
  `iframe#oneduck-events`), so the widget's own page, at
  `https://controlcenter.oneduck.ca/embed/events/<slug>`, is crawled instead.
  Each event is an `article.event` card, i.e.

      <article class="event" id="event-43" data-categories="12">
        <h2 class="event__title"><a href=".../embed/events/<slug>/43">Revolution Rock Revue</a></h2>
        <div class="event__date">Friday, Dec 18 · 7:00 pm – 11:00 pm</div>
        <a class="button event__tickets" href="https://www.eventbrite.ca/e/...">Get tickets</a>
      </article>

  `events/1` turns each card into a map that the other functions read from.
  The widget lists everything the venue puts on, music or not, so each event
  carries the names of its `categories` for the venue parser to filter on (the
  ids in `data-categories` are named by the widget's filter buttons).
  "CLOSED" notices, and cards whose date can't be read, are skipped.

  The date only carries a year for events after the current year, so it's
  inferred from the month and day otherwise.  The weekday may be written in
  full or abbreviated, and an event running past midnight writes its end as
  another date, so only the start date and time are read.

  The widget's numeric event id - each occurrence of a recurring event gets its
  own - keys the event.
  """
  import Meeseeks.CSS

  alias MusicListings.HttpClient
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.Selectors

  @closed_title ~r/^closed\b/i

  # [weekday,] month day[, year] · start – end
  @date_time ~r/^(?:[a-z]+,\s+)?(?<month>[a-z]+)\.?\s+(?<day>\d{1,2})(?:,\s*(?<year>\d{4}))?\s*·\s*(?<time>\d{1,2}(?::\d{2})?\s*[ap]\.?m\.?)/iu

  def source_url(slug), do: "https://controlcenter.oneduck.ca/embed/events/#{slug}"

  def retrieve_events_fun do
    fn url -> HttpClient.get(url) end
  end

  def events(body) do
    category_names = category_names(body)

    body
    |> Selectors.all_matches(css("article.event"))
    |> Enum.map(&parse_event(&1, category_names))
    |> Enum.reject(&(is_nil(&1) or &1.title =~ @closed_title))
  end

  def next_page_url(_body, _current_url), do: nil

  def event_id(venue_name, event), do: "#{venue_name}_oneduck_#{event.id}"

  def event_title(event), do: event.title

  def performers(event) do
    [event_title(event)]
    |> Performers.new()
  end

  def event_date(event), do: event.date

  def additional_dates(_event), do: []

  def event_time(event), do: event.time

  def price(_event), do: Price.unknown()

  def age_restriction(_event), do: :unknown

  def ticket_url(event), do: event.ticket_url

  def details_url(event), do: event.details_url

  # The filter buttons map each category id to its name
  defp category_names(body) do
    body
    |> Selectors.all_matches(css("button.filter__btn"))
    |> Map.new(fn button ->
      {Selectors.attr(button, "data-category"), button |> Selectors.text() |> clean_text()}
    end)
  end

  defp parse_event(card, category_names) do
    with "event-" <> id <- Selectors.attr(card, "id"),
         date_time when is_binary(date_time) <- Selectors.text(card, css(".event__date")),
         %{"month" => month, "day" => day, "year" => year, "time" => time} <-
           Regex.named_captures(@date_time, clean_text(date_time)),
         {:ok, date} <- build_date(year, month, day),
         {:ok, time} <- ParseHelpers.build_time_from_time_string(time) do
      %{
        id: id,
        title: card |> Selectors.text(css(".event__title")) |> clean_text(),
        categories: categories(card, category_names),
        date: date,
        time: time,
        details_url: Selectors.url(card, css(".event__title a")),
        ticket_url: Selectors.url(card, css("a.event__tickets"))
      }
    else
      _unreadable -> nil
    end
  end

  defp categories(card, category_names) do
    card
    |> Selectors.attr("data-categories")
    |> to_string()
    |> String.split(~r/[\s,]+/, trim: true)
    |> Enum.map(&Map.get(category_names, &1, &1))
  end

  defp build_date("", month, day), do: ParseHelpers.build_date_from_month_day_strings(month, day)

  defp build_date(year, month, day),
    do: ParseHelpers.build_date_from_year_month_day_strings(year, month, day)

  # Text can carry non-breaking spaces
  defp clean_text(text) do
    text
    |> to_string()
    |> String.replace(~r/\s+/u, " ")
    |> String.trim()
  end
end
