defmodule MusicListings.Parsing.VenueParsers.GrossmansParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.GrossmansParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/grossmans/index.json"
      |> Path.expand()
      |> File.read!()

    events = GrossmansParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 3171))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://grossmanstavern.com/wp-json/tribe/events/v1/events?per_page=50" ==
               GrossmansParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 30 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == GrossmansParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "grossmans_3171" == GrossmansParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "grossmans_3171" == GrossmansParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "The Jelly Donuts" ==
               GrossmansParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "The Jelly Donuts",
               openers: []
             } == GrossmansParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-03] == GrossmansParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == GrossmansParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[21:00:00] == GrossmansParser.event_time(event)
    end

    test "returns nil for an all day event", %{events: events} do
      event = Enum.find(events, &(&1["id"] == 3033))

      assert nil == GrossmansParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :unknown, lo: nil, hi: nil} ==
               GrossmansParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == GrossmansParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert nil ==
               GrossmansParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://grossmanstavern.com/event/the-jelly-donuts-24/" ==
               GrossmansParser.details_url(event)
    end
  end
end
