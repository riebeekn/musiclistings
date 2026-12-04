defmodule MusicListings.Parsing.VenueParsers.JazzBistroParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.JazzBistroParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/jazz_bistro/index.json"
      |> Path.expand()
      |> File.read!()

    events = JazzBistroParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 10_692))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://jazzbistro.ca/wp-json/tribe/events/v1/events?per_page=50" ==
               JazzBistroParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 45 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == JazzBistroParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "jazz_bistro_10692" == JazzBistroParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "jazz_bistro_10692" == JazzBistroParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "JAZZ BISTRO'S NEW YEAR'S EVE DANCE PARTY WITH SOUL STEW" ==
               JazzBistroParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "JAZZ BISTRO'S NEW YEAR'S EVE DANCE PARTY WITH SOUL STEW",
               openers: []
             } == JazzBistroParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-31] == JazzBistroParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == JazzBistroParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[20:00:00] == JazzBistroParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("199.5"), hi: Decimal.new("199.5")} ==
               JazzBistroParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == JazzBistroParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert nil ==
               JazzBistroParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://jazzbistro.ca/event/jazz-bistros-new-years-eve-dance-party-with-soul-stew-2/" ==
               JazzBistroParser.details_url(event)
    end
  end
end
