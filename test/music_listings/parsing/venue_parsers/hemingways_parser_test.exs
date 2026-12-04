defmodule MusicListings.Parsing.VenueParsers.HemingwaysParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.HemingwaysParser

  # Dates without a year have it inferred relative to the test env's mock date
  # of 2024-08-01, making those events 2024 dates; dates with a year use it.
  setup do
    index_file_path = Path.expand("#{File.cwd!()}/test/data/hemingways/index.html")
    index_html = File.read!(index_file_path)

    events = HemingwaysParser.events(index_html)
    event = List.first(events)

    %{index_html: index_html, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://controlcenter.oneduck.ca/embed/events/hemingways" ==
               HemingwaysParser.source_url()
    end
  end

  describe "events/1" do
    test "returns only the live music events", %{events: events} do
      assert 26 == Enum.count(events)

      titles = Enum.map(events, &HemingwaysParser.event_title/1)
      refute Enum.any?(titles, &(&1 =~ ~r/trivia|ufc|boxing|christmas/i))
    end
  end

  describe "next_page_url/2" do
    test "returns nil", %{index_html: index_html} do
      assert nil == HemingwaysParser.next_page_url(index_html, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "hemingways_oneduck_48" == HemingwaysParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "hemingways_oneduck_48" == HemingwaysParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns the title without the live music prefix", %{event: event} do
      assert "Dan Kosub" == HemingwaysParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{headliner: "Dan Kosub", openers: []} ==
               HemingwaysParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2024-12-03] == HemingwaysParser.event_date(event)
    end

    test "reads a date with an abbreviated weekday", %{events: events} do
      # listed as "Fri, Jan 8, 2027 · 9:00 pm – Sat, Jan 9, 2027 · 11:45 pm"
      event = Enum.find(events, &(HemingwaysParser.event_title(&1) == "Jeff Eager"))

      assert ~D[2027-01-08] == HemingwaysParser.event_date(event)
      assert ~T[21:00:00] == HemingwaysParser.event_time(event)
    end
  end

  describe "additional_dates/1" do
    test "returns a list of additional dates", %{event: event} do
      assert [] == HemingwaysParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the start time", %{event: event} do
      assert ~T[20:00:00] == HemingwaysParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns unknown", %{event: event} do
      assert Price.unknown() == HemingwaysParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == HemingwaysParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns nil when there are no tickets", %{event: event} do
      assert nil == HemingwaysParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event's page", %{event: event} do
      assert "https://controlcenter.oneduck.ca/embed/events/hemingways/48" ==
               HemingwaysParser.details_url(event)
    end
  end
end
