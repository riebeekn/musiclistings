defmodule MusicListings.Parsing.VenueParsers.HorseshoeTavernParser do
  @moduledoc """
  Parser for extracing events from https://www.horseshoetavern.com
  """
  @behaviour MusicListings.Parsing.VenueParser

  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.VenueParsers.BaseParsers.HorseshoeLeesParser

  @base_url "https://www.horseshoetavern.com"

  @impl true
  def source_url, do: HorseshoeLeesParser.source_url(@base_url)

  @impl true
  defdelegate retrieve_events_fun, to: HorseshoeLeesParser

  @impl true
  defdelegate events(body), to: HorseshoeLeesParser

  @impl true
  defdelegate next_page_url(body, current_url), to: HorseshoeLeesParser

  # Every show links to its Tixr event (https://tixr.com/e/206426), whose number
  # stays put when the venue changes the door time.  The id used to be built from
  # date + time, so a time change re-listed the show under a new id and left the
  # old row live alongside it.  The date alone isn't unique - early and late shows
  # share a night.
  #
  # A show without a Tixr link raises, so it is reported as a parse error rather
  # than stored under an id that changes with its time.  If that starts happening
  # the venue has changed ticket vendor and the id needs rethinking.
  @impl true
  def event_id(event) do
    case tixr_event_id(event) do
      nil -> raise "Horseshoe event has no Tixr link: #{inspect(ticket_url(event))}"
      tixr_id -> "horseshoe_tavern_tixr_#{tixr_id}"
    end
  end

  # Not event_id/1: ignoring a crawl error needs an id for the very event that
  # failed, which may be one without a Tixr link.
  @impl true
  def ignored_event_id(event) do
    ParseHelpers.build_id_from_venue_and_datetime(
      "horseshoe_tavern",
      event_date(event),
      event_time(event)
    )
  end

  defp tixr_event_id(event) do
    with url when is_binary(url) <- ticket_url(event),
         [_match, tixr_id] <- Regex.run(~r{tixr\.com/e/(\d+)}, url) do
      tixr_id
    else
      _no_tixr_link -> nil
    end
  end

  @impl true
  defdelegate event_title(event), to: HorseshoeLeesParser

  @impl true
  defdelegate performers(event), to: HorseshoeLeesParser

  @impl true
  defdelegate event_date(event), to: HorseshoeLeesParser

  @impl true
  defdelegate additional_dates(event), to: HorseshoeLeesParser

  @impl true
  defdelegate event_time(event), to: HorseshoeLeesParser

  @impl true
  defdelegate price(event), to: HorseshoeLeesParser

  @impl true
  defdelegate age_restriction(event), to: HorseshoeLeesParser

  @impl true
  defdelegate ticket_url(event), to: HorseshoeLeesParser

  @impl true
  def details_url(event) do
    HorseshoeLeesParser.details_url(event, @base_url)
  end
end
