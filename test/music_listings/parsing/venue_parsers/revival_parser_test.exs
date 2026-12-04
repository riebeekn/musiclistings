defmodule MusicListings.Parsing.VenueParsers.RevivalParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.RevivalParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/revival/index.json"
      |> Path.expand()
      |> File.read!()

    events = RevivalParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 6722))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://www.revivaleventvenue.ca/wp-json/tribe/events/v1/events?per_page=50" ==
               RevivalParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 5 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == RevivalParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "revival_6722" == RevivalParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "revival_6722" == RevivalParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Orhan Zeynalli - live onstage" ==
               RevivalParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "Orhan Zeynalli - live onstage",
               openers: []
             } == RevivalParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-05] == RevivalParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == RevivalParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[19:30:00] == RevivalParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("88.75"), hi: Decimal.new("88.75")} ==
               RevivalParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == RevivalParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert "https://www.tickettailor.com/events/bakuproduction/2435389" ==
               RevivalParser.ticket_url(event)
    end

    test "decodes an html escaped url", %{events: events} do
      event = Enum.find(events, &(&1["id"] == 6763))

      assert "https://www.eventbrite.ca/e/afrikanah-afrobeats-experience-detty-december-3-w-la-french-tickets-2004250408926?aff=ebdssbdestsearch&dsrp_item_id=2004250408926&dsrp_sid=ba3cb82f-26f6-4b2c-89f8-42fb305d8a26" ==
               RevivalParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://www.revivaleventvenue.ca/event/orhan-zeynalli-live-onstage/" ==
               RevivalParser.details_url(event)
    end
  end
end
