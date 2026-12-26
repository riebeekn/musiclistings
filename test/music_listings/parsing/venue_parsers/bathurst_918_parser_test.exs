defmodule MusicListings.Parsing.VenueParsers.Bathurst918ParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.Bathurst918Parser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/bathurst_918/index.json"
      |> Path.expand()
      |> File.read!()

    events = Bathurst918Parser.events(index_json)

    event = Enum.find(events, &(&1["event_date"] == "2026-11-27"))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "queries the events from today on" do
      uri = URI.parse(Bathurst918Parser.source_url())

      assert "https://lnljbwdkcimjnjxnvyun.supabase.co/rest/v1/events" ==
               "#{uri.scheme}://#{uri.host}#{uri.path}"

      query = URI.decode_query(uri.query)

      assert "gte.2024-08-01" == query["event_date"]
      assert "event_date.asc" == query["order"]
    end
  end

  describe "events/1" do
    test "returns the listed events", %{events: events} do
      titles = Enum.map(events, &Bathurst918Parser.event_title/1)

      assert "Westelaken - In it for the Lack - Album Release" in titles
      assert "Serenades: Mozart and Tchaikovsky" in titles
    end

    test "skips private bookings and multi-day exhibitions", %{
      index_json: index_json,
      events: events
    } do
      all_events = Jason.decode!(index_json)

      assert Enum.any?(all_events, & &1["is_private"])
      assert Enum.any?(all_events, & &1["end_date"])

      refute Enum.any?(events, & &1["is_private"])
      refute Enum.any?(events, &(&1["event_date"] == "2026-10-12"))
    end
  end

  describe "next_page_url/2" do
    test "returns nil", %{index_json: index_json} do
      assert nil == Bathurst918Parser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "918_bathurst_westelaken_in_it_for_the_lack_album_release_2026_11_27" ==
               Bathurst918Parser.event_id(event)
    end

    test "returns a unique id per event", %{events: events} do
      ids = Enum.map(events, &Bathurst918Parser.event_id/1)

      assert ids == Enum.uniq(ids)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "918_bathurst_westelaken_in_it_for_the_lack_album_release_2026_11_27" ==
               Bathurst918Parser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Westelaken - In it for the Lack - Album Release" ==
               Bathurst918Parser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "Westelaken - In it for the Lack - Album Release",
               openers: []
             } == Bathurst918Parser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-11-27] == Bathurst918Parser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == Bathurst918Parser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the show time", %{event: event} do
      assert ~T[20:00:00] == Bathurst918Parser.event_time(event)
    end

    test "returns nil when there is no time", %{event: event} do
      assert nil == Bathurst918Parser.event_time(%{event | "event_time" => nil})
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("20.00"), hi: Decimal.new("20.00")} ==
               Bathurst918Parser.price(event)
    end

    test "prefers the venue's own wording", %{event: event} do
      assert %Price{format: :range, lo: Decimal.new("15"), hi: Decimal.new("25")} ==
               Bathurst918Parser.price(%{event | "price_display" => "$15 - $25"})
    end

    test "is free when there is no amount", %{event: event} do
      for price <- [0, nil] do
        assert %Price{format: :free} == Bathurst918Parser.price(%{event | "price" => price})
      end
    end
  end

  describe "age_restriction/1" do
    test "returns unknown", %{event: event} do
      assert :unknown == Bathurst918Parser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event link", %{event: event} do
      assert "https://dandelion.events/e/g8hg7" == Bathurst918Parser.ticket_url(event)
    end

    test "strips tracking params", %{events: events} do
      event = Enum.find(events, &(&1["event_date"] == "2026-12-30"))

      assert "https://events.humanitix.com/belt-choir-seasons-of-love" ==
               Bathurst918Parser.ticket_url(event)
    end

    test "returns nil when there is no link", %{event: event} do
      assert nil == Bathurst918Parser.ticket_url(%{event | "event_link" => nil})
      assert nil == Bathurst918Parser.ticket_url(%{event | "event_link" => ""})
    end
  end

  describe "details_url/1" do
    test "returns the events page", %{event: event} do
      assert "https://www.918bathurst.com/events" == Bathurst918Parser.details_url(event)
    end
  end
end
