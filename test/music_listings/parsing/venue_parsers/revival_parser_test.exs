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
    test "returns the listed events", %{events: events} do
      assert 5 == Enum.count(events)
    end

    test "accepts an already decoded body", %{index_json: index_json} do
      assert 5 == index_json |> Jason.decode!() |> RevivalParser.events() |> Enum.count()
    end

    test "skips events that are unpublished or hidden from listings", %{event: event} do
      assert [] == RevivalParser.events(%{"events" => [%{event | "status" => "draft"}]})

      assert [] ==
               RevivalParser.events(%{"events" => [%{event | "hide_from_listings" => true}]})
    end

    test "returns no events for an unexpected body" do
      assert [] == RevivalParser.events(%{"code" => "rest_no_route"})
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == RevivalParser.next_page_url(index_json, nil)
    end

    test "returns the next page's url when there is one" do
      next_url =
        "https://www.revivaleventvenue.ca/wp-json/tribe/events/v1/events?per_page=50&page=2"

      assert next_url ==
               RevivalParser.next_page_url(%{"events" => [], "next_rest_url" => next_url}, nil)
    end
  end

  describe "event_id/1" do
    test "returns an id built from the post id", %{event: event} do
      assert "revival_6722" == RevivalParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "revival_6722" == RevivalParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns the event title with entities decoded", %{event: event} do
      assert "Orhan Zeynalli - live onstage" == RevivalParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{headliner: "Orhan Zeynalli - live onstage", openers: []} ==
               RevivalParser.performers(event)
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
    test "returns the local start time", %{event: event} do
      assert ~T[19:30:00] == RevivalParser.event_time(event)
    end

    test "returns nil for an all day event", %{event: event} do
      assert nil == RevivalParser.event_time(%{event | "all_day" => true})
    end
  end

  describe "price/1" do
    test "returns a fixed price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("88.75"), hi: Decimal.new("88.75")} ==
               RevivalParser.price(event)
    end

    test "returns a range", %{event: event} do
      event = put_in(event, ["cost_details", "values"], ["15", "25"])

      assert %Price{format: :range, lo: Decimal.new("15"), hi: Decimal.new("25")} ==
               RevivalParser.price(event)
    end

    test "returns free when the cost says so", %{event: event} do
      event = %{put_in(event, ["cost_details", "values"], []) | "cost" => "Free"}

      assert %Price{format: :free, lo: nil, hi: nil} == RevivalParser.price(event)
    end

    test "returns unknown when there's no cost", %{events: events} do
      event = Enum.find(events, &(&1["id"] == 6726))

      assert %Price{format: :unknown, lo: nil, hi: nil} == RevivalParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns unknown", %{event: event} do
      assert :unknown == RevivalParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the ticket vendor url", %{event: event} do
      assert "https://www.tickettailor.com/events/bakuproduction/2435389" ==
               RevivalParser.ticket_url(event)
    end

    test "decodes an html escaped url", %{events: events} do
      event = Enum.find(events, &(&1["id"] == 6763))

      assert "https://www.eventbrite.ca/e/afrikanah-afrobeats-experience-detty-december-3-w-la-french-tickets-2004250408926?aff=ebdssbdestsearch&dsrp_item_id=2004250408926&dsrp_sid=ba3cb82f-26f6-4b2c-89f8-42fb305d8a26" ==
               RevivalParser.ticket_url(event)
    end

    test "returns nil when there's no ticket url", %{event: event} do
      assert nil == RevivalParser.ticket_url(%{event | "website" => ""})
    end
  end

  describe "details_url/1" do
    test "returns the event page url", %{event: event} do
      assert "https://www.revivaleventvenue.ca/event/orhan-zeynalli-live-onstage/" ==
               RevivalParser.details_url(event)
    end
  end
end
