defmodule MusicListings.Parsing.VenueParsers.PilotParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.PilotParser

  # Dates without a year have it inferred relative to the test env's mock date
  # of 2024-08-01, making those events 2024 dates; dates with a year use it.
  setup do
    index_file_path = Path.expand("#{File.cwd!()}/test/data/pilot/index.html")
    index_html = File.read!(index_file_path)

    events = PilotParser.events(index_html)
    event = Enum.find(events, &(&1.id == "43"))

    %{index_html: index_html, events: events, event: event}
  end

  defp event_with_id(events, id), do: Enum.find(events, &(&1.id == id))

  defp card(id, title, categories, date \\ "Friday, Dec 18 · 7:00 pm – 11:00 pm") do
    """
    <article class="event" id="event-#{id}" data-categories="#{categories}">
      <h2 class="event__title"><a href="https://controlcenter.oneduck.ca/embed/events/the-pilot/#{id}">#{title}</a></h2>
      <div class="event__date">#{date}</div>
    </article>
    """
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://controlcenter.oneduck.ca/embed/events/pilot" == PilotParser.source_url()
    end
  end

  describe "events/1" do
    test "returns the events, skipping the closed notices", %{events: events} do
      assert 7 == Enum.count(events)
      refute Enum.any?(events, &(&1.title =~ ~r/closed/i))
    end

    test "skips events only in non-music categories, keeping uncategorised ones" do
      html = """
      <nav class="filter">
        <button type="button" class="filter__btn" data-category="">All</button>
        <button type="button" class="filter__btn" data-category="10">NFL</button>
        <button type="button" class="filter__btn" data-category="12">Live Music</button>
        <button type="button" class="filter__btn" data-category="13">Trivia</button>
      </nav>
      #{card(1, "Bills vs Jets", "10")}
      #{card(2, "Trivia Night", "13")}
      #{card(3, "Band", "12")}
      #{card(4, "Jazz Matinée", "")}
      #{card(5, "Trivia & Tunes", "12 13")}
      """

      assert ["Band", "Jazz Matinée", "Trivia & Tunes"] ==
               html |> PilotParser.events() |> Enum.map(& &1.title)
    end

    test "skips events whose date can't be read" do
      html = card(1, "Band", "", "Date TBA") <> card(2, "Other Band", "")

      assert ["Other Band"] == html |> PilotParser.events() |> Enum.map(& &1.title)
    end
  end

  describe "next_page_url/2" do
    test "returns nil", %{index_html: index_html} do
      assert nil == PilotParser.next_page_url(index_html, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "pilot_oneduck_43" == PilotParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "pilot_oneduck_43" == PilotParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Revolution Rock Revue - 4th Annual Christmas Party! Best of 80s, 90s & 2000s" ==
               PilotParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner:
                 "Revolution Rock Revue - 4th Annual Christmas Party! Best of 80s, 90s & 2000s",
               openers: []
             } == PilotParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "infers the year when the date has none", %{event: event} do
      assert ~D[2024-12-18] == PilotParser.event_date(event)
    end

    test "uses the year when the date has one", %{events: events} do
      event = event_with_id(events, "42")

      assert ~D[2027-02-06] == PilotParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns a list of additional dates", %{event: event} do
      assert [] == PilotParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the start time", %{event: event} do
      assert ~T[19:00:00] == PilotParser.event_time(event)
    end

    test "returns an afternoon start time", %{events: events} do
      event = event_with_id(events, "8")

      assert ~T[13:00:00] == PilotParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns unknown", %{event: event} do
      assert Price.unknown() == PilotParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == PilotParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the eventbrite link", %{event: event} do
      assert "https://www.eventbrite.ca/e/revolution-rock-revue-4th-annual-christmas-party-best-of-80s-90s-2000s-tickets-2004770082283" ==
               PilotParser.ticket_url(event)
    end

    test "returns nil when there are no tickets", %{events: events} do
      event = event_with_id(events, "74")

      assert nil == PilotParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event's page", %{event: event} do
      assert "https://controlcenter.oneduck.ca/embed/events/the-pilot/43" ==
               PilotParser.details_url(event)
    end
  end
end
