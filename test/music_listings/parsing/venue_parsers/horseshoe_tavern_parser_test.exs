defmodule MusicListings.Parsing.VenueParsers.HorseshoeTavernParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.HorseshoeTavernParser

  setup do
    index_file_path = Path.expand("#{File.cwd!()}/test/data/horseshoe_tavern/index.html")

    single_event_file_path =
      Path.expand("#{File.cwd!()}/test/data/horseshoe_tavern/single_event.html")

    index_html = File.read!(index_file_path)

    event =
      single_event_file_path
      |> File.read!()
      |> HorseshoeTavernParser.events()
      |> List.first()

    %{index_html: index_html, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://www.horseshoetavern.com/events" == HorseshoeTavernParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{index_html: index_html} do
      events = HorseshoeTavernParser.events(index_html)

      assert 51 = Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns the next page url", %{index_html: index_html} do
      assert nil == HorseshoeTavernParser.next_page_url(index_html, nil)
    end
  end

  describe "event_id/1" do
    test "returns an id built from the show's Tixr event" do
      event = event_from("single_event_no_price.html")

      assert "horseshoe_tavern_tixr_188215" == HorseshoeTavernParser.event_id(event)
    end

    test "uses the venue's own Tixr event when a show lists two vendors" do
      event = event_from("single_event_two_vendors.html")

      assert "horseshoe_tavern_tixr_192036" == HorseshoeTavernParser.event_id(event)
    end

    # The legacy listing linked Showclix rather than Tixr
    test "raises without a Tixr link", %{event: event} do
      assert_raise RuntimeError, ~r/no Tixr link/, fn -> HorseshoeTavernParser.event_id(event) end
    end

    # Early and late shows share a date, so the date alone can't be the id
    test "gives every show on the listing its own id" do
      events =
        "#{File.cwd!()}/test/data/horseshoe_tavern/index_tixr.html"
        |> File.read!()
        |> HorseshoeTavernParser.events()

      ids = Enum.map(events, &HorseshoeTavernParser.event_id/1)

      assert 63 == length(ids)
      assert ids == Enum.uniq(ids)
      assert Enum.all?(ids, &String.starts_with?(&1, "horseshoe_tavern_tixr_"))
    end
  end

  describe "ignored_event_id/1" do
    # Built from date and time so an event without a Tixr link can still be ignored
    test "returns ignored event id", %{event: event} do
      assert "horseshoe_tavern_2024_09_06_" == HorseshoeTavernParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Philip Sayce" == HorseshoeTavernParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "Philip Sayce",
               openers: []
             } == HorseshoeTavernParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2024-09-06] == HorseshoeTavernParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns a list of additional dates", %{event: event} do
      assert [] == HorseshoeTavernParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert nil == HorseshoeTavernParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("30.00"), hi: Decimal.new("30.00")} ==
               HorseshoeTavernParser.price(event)
    end

    test "returns unknown when the price div has no number" do
      no_price_event =
        "#{File.cwd!()}/test/data/horseshoe_tavern/single_event_no_price.html"
        |> Path.expand()
        |> File.read!()
        |> HorseshoeTavernParser.events()
        |> List.first()

      assert %Price{format: :unknown, lo: nil, hi: nil} ==
               HorseshoeTavernParser.price(no_price_event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :nineteen_plus == HorseshoeTavernParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the ticket url from the overlay link" do
      event = event_from("single_event_no_price.html")

      assert "https://tixr.com/e/188215" == HorseshoeTavernParser.ticket_url(event)
    end

    # A co-promoted show also links the promoter's vendor; the venue's own link
    # is always first
    test "returns the venue's own link when a show lists two vendors" do
      event = event_from("single_event_two_vendors.html")

      assert "https://tixr.com/e/192036" == HorseshoeTavernParser.ticket_url(event)
    end

    # The listing served this shape until 2026, with the link on the button itself
    test "returns the event ticket url from the legacy markup", %{event: event} do
      assert "https:\/\/www.showclix.com\/event\/philip-sayce24" ==
               HorseshoeTavernParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    # The current listing has no per event pages at all
    test "returns nil when the listing links no event page" do
      event = event_from("single_event_no_price.html")

      assert nil == HorseshoeTavernParser.details_url(event)
    end

    test "returns the event details url from the legacy markup", %{event: event} do
      assert "https://www.horseshoetavern.com/event/philip-sayce24" ==
               HorseshoeTavernParser.details_url(event)
    end
  end

  defp event_from(fixture) do
    "#{File.cwd!()}/test/data/horseshoe_tavern/#{fixture}"
    |> Path.expand()
    |> File.read!()
    |> HorseshoeTavernParser.events()
    |> List.first()
  end
end
