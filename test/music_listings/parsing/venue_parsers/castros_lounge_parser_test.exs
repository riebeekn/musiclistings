defmodule MusicListings.Parsing.VenueParsers.CastrosLoungeParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.CastrosLoungeParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/castros_lounge/index.json"
      |> Path.expand()
      |> File.read!()

    events = CastrosLoungeParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 4266))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://castroslounge.com/wp-json/tribe/events/v1/events?per_page=50" ==
               CastrosLoungeParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 18 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == CastrosLoungeParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "castros_lounge_4266" == CastrosLoungeParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "castros_lounge_4266" == CastrosLoungeParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Mike Daley & David Celia" ==
               CastrosLoungeParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "Mike Daley & David Celia",
               openers: []
             } == CastrosLoungeParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-03] == CastrosLoungeParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == CastrosLoungeParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[18:00:00] == CastrosLoungeParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :unknown, lo: nil, hi: nil} ==
               CastrosLoungeParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == CastrosLoungeParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert nil ==
               CastrosLoungeParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://castroslounge.com/event/mike-daley-david-celia-7/" ==
               CastrosLoungeParser.details_url(event)
    end
  end
end
