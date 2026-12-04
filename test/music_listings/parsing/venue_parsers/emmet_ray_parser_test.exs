defmodule MusicListings.Parsing.VenueParsers.EmmetRayParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.EmmetRayParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/emmet_ray/index.json"
      |> Path.expand()
      |> File.read!()

    events = EmmetRayParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 333_611))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://www.theemmetray.com/wp-json/tribe/events/v1/events?per_page=50" ==
               EmmetRayParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 39 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == EmmetRayParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "emmet_ray_333611" == EmmetRayParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "emmet_ray_333611" == EmmetRayParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Phil Jimenez trio, Charlie Brown Christmas Show, 17 Year Anniversary" ==
               EmmetRayParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "Phil Jimenez trio, Charlie Brown Christmas Show, 17 Year Anniversary",
               openers: []
             } == EmmetRayParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-03] == EmmetRayParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == EmmetRayParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[18:30:00] == EmmetRayParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("15"), hi: Decimal.new("15")} ==
               EmmetRayParser.price(event)
    end

    test "returns pay what you can", %{events: events} do
      event = Enum.find(events, &(&1["cost"] == "PWYC"))

      assert %Price{format: :pwyc, lo: nil, hi: nil} == EmmetRayParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == EmmetRayParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert nil ==
               EmmetRayParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://www.theemmetray.com/event/phil-jimenez-trio-charlie-brown-christmas-show-17-year-anniversary/" ==
               EmmetRayParser.details_url(event)
    end
  end
end
