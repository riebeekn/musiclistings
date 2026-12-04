defmodule MusicListings.Parsing.VenueParsers.WiggleRoomParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.WiggleRoomParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/wiggle_room/index.json"
      |> Path.expand()
      |> File.read!()

    events = WiggleRoomParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 30_473))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://wiggleroomtoronto.com/wp-json/tribe/events/v1/events?per_page=50" ==
               WiggleRoomParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 14 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == WiggleRoomParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "wiggle_room_30473" == WiggleRoomParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "wiggle_room_30473" == WiggleRoomParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "WR Records: Marc DePulse [GER] & Tyler Hill | 4AM LAST CALL" ==
               WiggleRoomParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "WR Records: Marc DePulse [GER] & Tyler Hill | 4AM LAST CALL",
               openers: []
             } == WiggleRoomParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-04] == WiggleRoomParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == WiggleRoomParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[22:00:00] == WiggleRoomParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :unknown, lo: nil, hi: nil} ==
               WiggleRoomParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == WiggleRoomParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert "https://buytickets.at/wigglyevents/2490607" ==
               WiggleRoomParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://wiggleroomtoronto.com/event/wr-records-marc-depulse-ger-tyler-hill-release-party/" ==
               WiggleRoomParser.details_url(event)
    end
  end
end
