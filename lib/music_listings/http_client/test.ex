defmodule MusicListings.HttpClient.Test do
  @moduledoc """
  Test HttpClient implementation that serves fixture files for known
  URL patterns and returns errors for everything else. This allows
  parsers that fetch detail pages to exercise their actual parsing
  logic in tests rather than only testing fallback paths.
  """
  @behaviour MusicListings.HttpClient

  alias MusicListings.HttpClient.Firecrawl.OutOfCreditsError
  alias MusicListings.HttpClient.Response

  @fixture_base "test/data"

  # Hosts that answer every request with a fixed status - e.g. a site that
  # has started serving a bot-mitigation challenge.
  @status_hosts [{"challenged.mhrth.test", 403}]

  # Hosts whose every request fails as Firecrawl does once the account has run
  # out of credits.
  @out_of_credits_hosts ["out-of-credits.mhrth.test"]

  @impl true
  def get(url, _headers \\ [], _opts \\ []) do
    host = URI.parse(url).host

    cond do
      host in @out_of_credits_hosts ->
        {:error, %OutOfCreditsError{detail: "Payment required to access this resource."}}

      status_host = List.keyfind(@status_hosts, host, 0) ->
        {_host, status} = status_host
        {:ok, Response.new(status, "")}

      true ->
        get_fixture(url)
    end
  end

  defp get_fixture(url) do
    case fixture_for_url(url) do
      {:ok, body} -> {:ok, Response.new(200, body)}
      :error -> {:error, :test_env}
    end
  end

  @impl true
  def post(_url, _body, _headers), do: {:error, :test_env}

  defp fixture_for_url(url) do
    url
    |> match_fixture()
    |> read_fixture()
  end

  defp match_fixture(url) do
    Enum.find_value(fixtures(), fn {pattern, fixture_path} ->
      if String.contains?(url, pattern), do: fixture_path
    end)
  end

  defp read_fixture(nil), do: :error

  defp read_fixture(fixture_path) do
    @fixture_base
    |> Path.join(fixture_path)
    |> File.read()
    |> case do
      {:ok, body} -> {:ok, body}
      {:error, _reason} -> :error
    end
  end

  defp fixtures do
    [
      # Bovine Sex Club - its Elfsight widget's boot response, and the
      # occurrences and events from the widget's source
      {"core.service.elfsight.com/p/boot/?page=https%3A%2F%2Fwww.bovinesexclub.com",
       "bovine/boot.json"},
      {"sources/4b93a4d6-3be7-4a05-a794-543e6227fbd2/query?", "bovine/query.json"},
      {"sources/4b93a4d6-3be7-4a05-a794-543e6227fbd2/items?", "bovine/items.json"},
      # Massey Hall, Roy Thomson Hall and TD Music Hall - an event's details
      # page, as a browser renders it (see MhRthTdmhParser.showings/1)
      {"roythomsonhall.mhrth.com/tickets/", "roy_thomson_hall/detail.html"},
      {"masseyhall.mhrth.com/tickets/", "massey_hall/detail.html"},
      {"tdmusichall.mhrth.com/tickets/", "td_music_hall/detail.html"},
      # Drake Underground - the event page is the only place the show date
      # appears, so each fixture stands for a different shape of that page.
      # Deliberately no catch-all: an event with no fixture exercises the
      # "couldn't reach the page" path.
      {"thedrake.ca/event/3809/", "drake_underground/detail.html"},
      {"thedrake.ca/event/i-feel-free", "drake_underground/detail_image_date_only.html"},
      {"thedrake.ca/event/with-love-ramaan", "drake_underground/detail_stale_listing.html"},
      {"thedrake.ca/event/bo-staloch", "drake_underground/detail_implausible_image_date.html"},
      {"thedrake.ca/event/stacey-ryan", "drake_underground/detail_no_date.html"},
      # The Bowl at Sobeys Stadium - each show has its own page holding the
      # ticket vendor link and the show time.  Only the shows the tests care
      # about have a fixture; the rest are left unmatched on purpose so the
      # parser's "no show page" fallbacks are exercised too.
      {"liveatthebowl.com/howard-jones", "bowl/howard-jones.html"},
      {"liveatthebowl.com/heroes-a-video-game-symphony",
       "bowl/heroes-a-video-game-symphony.html"},
      {"liveatthebowl.com/interpol", "bowl/interpol.html"},
      # The Great Hall - the calendar carries no vendor link at all, so each
      # fixture stands for a different shape of an event's own page.  As above,
      # the calendar's other events are left unmatched on purpose so the
      # "couldn't reach the page" path is exercised too.
      {"thegreathall.ca/event/brass-camel-featuring-a-short-walk-to-pluto",
       "great_hall/detail.html"},
      {"thegreathall.ca/event/casey-mq", "great_hall/detail_no_button.html"},
      {"thegreathall.ca/event/nada-surf", "great_hall/detail_link_protect.html"},
      # El Mocambo - only the events that leave the calendar's website icon
      # empty need their own page fetched, so these stand for the two shapes
      # that page comes in.  The rest are left unmatched on purpose.
      {"elmocambo.com/event/sousapalooza-day-1", "el_mocambo/detail.html"},
      {"elmocambo.com/event/high-flyer-release-show", "el_mocambo/detail_no_ticket_link.html"},
      # The Phoenix - the index carries neither the vendor link nor the price,
      # so each fixture stands for a different shape of an event's own page.
      # ladytron is deliberately left unmatched to exercise the "couldn't reach
      # the page" fallbacks.
      {"thephoenixconcerttheatre.com/events/event/tinariwen", "phoenix/detail.html"},
      {"thephoenixconcerttheatre.com/events/event/the-volunteers",
       "phoenix/detail_and_up_price.html"},
      {"thephoenixconcerttheatre.com/events/event/homixide-gang", "phoenix/detail_no_price.html"},
      # BSMT 254 - the listing carries no ticket link, start time or price, so
      # each fixture stands for a different shape of an event's own page.  As
      # above, the listing's other events are left unmatched on purpose so the
      # "couldn't reach the page" fallbacks are exercised too.
      # Carbonhouse - a run of shows lists no ticket link of its own, so each night's
      # link is read off the event's own page.  Deliberately no catch-all: the
      # listing's single date events must not fetch anything.
      {"historytoronto.com/events/detail/isoxo", "carbonhouse/detail_showings.html"},
      {"bsmt254.com/event/rhythm-n-bingo", "bsmt254/detail.html"},
      {"bsmt254.com/event/not-a-bbq-x-hit-play", "bsmt254/detail_no_ticket_link.html"},
      {"bsmt254.com/event/project-nowhere-night-1", "bsmt254/detail_pwyc_price.html"},
      {"bsmt254.com/event/project-nowhere-night-2", "bsmt254/detail_prose_price.html"},
      # The Bad Angel - the home page links to the month's music page, which
      # holds the shows.  The month's page must come first, the home page
      # pattern matches it too.
      {"badangelbar.com/musicnovember2026.html", "bad_angel/music.html"},
      {"badangelbar.com/", "bad_angel/index.html"},
      # The Pilot - the listing's date carries no year, so it is read off the
      # event's own page.  Deliberately no catch-all: an event with no fixture
      # exercises the "couldn't reach the page" path.
      {"thepilot.ca/events/23421/", "pilot/detail.html"},
      # Story — token endpoint is fetched first, then the events API is called
      # with the token it yields.
      {"storytoronto.ca/_api/v1/access-tokens", "story/access_tokens.json"},
      {"storytoronto.ca/_api/wix-one-events-server", "story/index.json"},
      # CONTXT by Trane — the venue's public Google Calendar
      {"googleapis.com/calendar/v3/calendars/027559b2", "contxt_by_trane/index.json"},
      # Hugh's Room — the Showpass events API behind the site's widget.  Only
      # the first page has a fixture; the second is left unmatched on purpose.
      {"showpass.com/api/public/events/?ends_on__gte=2024-08-01T12:00:00Z&only_parents=true&ordering=starts_on,id&page=1&page_size=50&venue__in=5705",
       "hughs_room/index.json"}
    ]
  end
end
