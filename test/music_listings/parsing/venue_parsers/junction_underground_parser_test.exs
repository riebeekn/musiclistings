defmodule MusicListings.Parsing.VenueParsers.JunctionUndergroundParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.JunctionUndergroundParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/junction_underground/index.json"
      |> Path.expand()
      |> File.read!()

    events = JunctionUndergroundParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 15_941))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://junctionunderground.ca/wp-json/tribe/events/v1/events?per_page=50" ==
               JunctionUndergroundParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 9 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == JunctionUndergroundParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "junction_underground_15941" ==
               JunctionUndergroundParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "junction_underground_15941" ==
               JunctionUndergroundParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "New Year’s Eve" ==
               JunctionUndergroundParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "New Year’s Eve",
               openers: []
             } == JunctionUndergroundParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-31] == JunctionUndergroundParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == JunctionUndergroundParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[20:00:00] == JunctionUndergroundParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("20.00"), hi: Decimal.new("20.00")} ==
               JunctionUndergroundParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == JunctionUndergroundParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert nil ==
               JunctionUndergroundParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://junctionunderground.ca/event/new-years-eve/" ==
               JunctionUndergroundParser.details_url(event)
    end
  end
end
