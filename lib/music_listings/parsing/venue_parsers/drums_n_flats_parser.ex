defmodule MusicListings.Parsing.VenueParsers.DrumsNFlatsParser do
  @moduledoc """
  Parser for extracting events from https://www.drumsnflats.com/live-music/

  The site is on WordPress, but the shows aren't in any events plugin or
  structured data: the live music page lists each one as a `.dnf-show` card,
  i.e.

      <div class="dnf-show">
        <p><a class="button" href=".../product/zepology-live-at-...-sat-dec-5-2026/">Get Tickets</a></p>
        <h3>Saturday, December 5 – Zepology</h3>
        <p>9pm · $20 advance required</p>
      </div>

  The heading only carries a year for shows after the current year, so it's
  inferred from the month and day otherwise, and the weekday is ignored. Cards
  whose heading or time can't be read are skipped rather than failing the
  crawl. Tickets are sold as WooCommerce products, so each show's product page
  is used as both its ticket and details url.

  Shows have no id, so it's built from the date and time.

  The site's host, SiteGround, answers requests from Render's IP with a `202`
  bot challenge instead of the page, so it's fetched through Firecrawl.
  """
  @behaviour MusicListings.Parsing.VenueParser

  import Meeseeks.CSS

  alias MusicListings.HttpClient
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.Selectors

  @source_url "https://www.drumsnflats.com/live-music/"

  # [weekday,] month day[, year] – title
  @heading ~r/^(?:[a-z]+day,?\s+)?(?<month>[a-z]+)\.?\s+(?<day>\d{1,2})(?:st|nd|rd|th)?(?:,\s*(?<year>\d{4}))?\s*[-–—]\s*(?<title>.+)$/iu
  @time ~r/\d{1,2}(?::\d{2})?\s*[ap]\.?m\.?/i

  @impl true
  def source_url, do: @source_url

  @impl true
  def retrieve_events_fun do
    fn url -> HttpClient.get(url, [], firecrawl: true) end
  end

  @impl true
  def events(body) do
    body
    |> Selectors.all_matches(css(".dnf-show"))
    |> Enum.map(&parse_show/1)
    |> Enum.reject(&is_nil/1)
  end

  @impl true
  def next_page_url(_body, _current_url), do: nil

  @impl true
  def event_id(event) do
    ParseHelpers.build_id_from_venue_and_datetime("drums_n_flats", event.date, event.time)
  end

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

  # i.e. "$15", "$10 cover", "$15 tickets" or "$20 advance required"
  @impl true
  def price(%{price: nil}), do: Price.unknown()

  def price(event) do
    event.price
    |> String.replace(~r/tickets?|cover|required/i, "")
    |> String.replace("/", "-")
    |> Price.new()
  end

  @impl true
  def age_restriction(_event), do: :unknown

  @impl true
  def ticket_url(event), do: event.url

  @impl true
  def details_url(event), do: event.url || @source_url

  defp parse_show(show) do
    with heading when is_binary(heading) <- show |> Selectors.text(css("h3")) |> trim(),
         %{"month" => month, "day" => day, "year" => year, "title" => title} <-
           Regex.named_captures(@heading, heading),
         {:ok, date} <- build_date(year, month, day),
         {time_string, price} <- show |> details_line() |> split_details(),
         {:ok, time} <- ParseHelpers.build_time_from_time_string(time_string) do
      %{
        date: date,
        time: time,
        title: String.trim(title),
        price: price,
        url: Selectors.url(show, css("a.button"))
      }
    else
      _not_a_show -> nil
    end
  end

  defp build_date("", month, day), do: ParseHelpers.build_date_from_month_day_strings(month, day)

  defp build_date(year, month, day),
    do: ParseHelpers.build_date_from_year_month_day_strings(year, month, day)

  # The "9pm · $15" line: the paragraph after the heading
  defp details_line(show) do
    show
    |> Selectors.all_matches(css("h3 + p"))
    |> List.first()
    |> case do
      nil -> ""
      paragraph -> paragraph |> Selectors.text() |> trim()
    end
  end

  defp split_details(details) do
    {time_part, price} =
      case String.split(details, "·", parts: 2) do
        [time_part, price] -> {time_part, nilify(String.trim(price))}
        [time_part] -> {time_part, nil}
      end

    case Regex.run(@time, time_part) do
      [time_string] -> {time_string, price}
      nil -> nil
    end
  end

  defp trim(nil), do: nil
  defp trim(text), do: String.trim(text)

  defp nilify(""), do: nil
  defp nilify(text), do: text
end
