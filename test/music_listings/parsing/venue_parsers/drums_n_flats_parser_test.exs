defmodule MusicListings.Parsing.VenueParsers.DrumsNFlatsParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.DrumsNFlatsParser

  # Headings without a year have it inferred relative to the test env's mock
  # date of 2024-08-01, making those shows 2024 dates; headings with a year
  # (from January 2027 on) use it.
  setup do
    index_file_path = Path.expand("#{File.cwd!()}/test/data/drums_n_flats/index.html")
    index_html = File.read!(index_file_path)

    events = DrumsNFlatsParser.events(index_html)
    event = List.first(events)

    %{index_html: index_html, events: events, event: event}
  end

  defp event_titled(events, title), do: Enum.find(events, &(&1.title == title))

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://www.drumsnflats.com/live-music/" == DrumsNFlatsParser.source_url()
    end
  end

  describe "events/1" do
    test "returns one event per show card", %{events: events} do
      assert 19 == Enum.count(events)
    end

    test "has a unique id for each show", %{events: events} do
      ids = Enum.map(events, &DrumsNFlatsParser.event_id/1)

      assert ids == Enum.uniq(ids)
    end

    test "skips cards that can't be read" do
      html = """
      <div class="dnf-show"><h3>Saturday, December 5 – Zepology</h3><p>9pm · $20</p></div>
      <div class="dnf-show"><h3>TBD – Something</h3><p>9pm · $20</p></div>
      <div class="dnf-show"><h3>Friday, December 11 – No Time</h3><p>Time TBA</p></div>
      """

      assert ["Zepology"] == html |> DrumsNFlatsParser.events() |> Enum.map(& &1.title)
    end
  end

  describe "next_page_url/2" do
    test "returns nil", %{index_html: index_html} do
      assert nil == DrumsNFlatsParser.next_page_url(index_html, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "drums_n_flats_2024_12_04_21_00_00" == DrumsNFlatsParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "drums_n_flats_2024_12_04_21_00_00" == DrumsNFlatsParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns the title without the date", %{event: event} do
      assert "The Almost Hip (Tragically Hip tribute)" == DrumsNFlatsParser.event_title(event)
    end

    test "keeps dashes within the title", %{events: events} do
      assert event_titled(events, "The Material Men – 80s Night on Boxing Night")
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{headliner: "The Almost Hip (Tragically Hip tribute)", openers: []} ==
               DrumsNFlatsParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "infers the year when the heading has none", %{event: event} do
      assert ~D[2024-12-04] == DrumsNFlatsParser.event_date(event)
    end

    test "uses the year when the heading has one", %{events: events} do
      event = event_titled(events, "UK Calling")

      assert ~D[2027-01-02] == DrumsNFlatsParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns a list of additional dates", %{event: event} do
      assert [] == DrumsNFlatsParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event time", %{event: event} do
      assert ~T[21:00:00] == DrumsNFlatsParser.event_time(event)
    end

    test "returns a time with minutes", %{events: events} do
      event = event_titled(events, "Riff Raff")

      assert ~T[21:30:00] == DrumsNFlatsParser.event_time(event)
    end

    test "returns the start time when an end is given", %{events: events} do
      # listed as "9pm to close"
      event = event_titled(events, "The Material Men – 80s Night on Boxing Night")

      assert ~T[21:00:00] == DrumsNFlatsParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the ticket price", %{event: event} do
      assert %Price{format: :fixed, lo: Decimal.new("15"), hi: Decimal.new("15")} ==
               DrumsNFlatsParser.price(event)
    end

    test "returns the cover charge", %{events: events} do
      event = event_titled(events, "Highway 7 (new country, debut show)")

      assert %Price{format: :fixed, lo: Decimal.new("10"), hi: Decimal.new("10")} ==
               DrumsNFlatsParser.price(event)
    end

    test "returns an advance price", %{events: events} do
      # listed as "$20 advance required"
      event = event_titled(events, "Zepology")

      assert %Price{format: :fixed, lo: Decimal.new("20"), hi: Decimal.new("20")} ==
               DrumsNFlatsParser.price(event)
    end

    test "returns unknown when no price is listed" do
      [event] =
        DrumsNFlatsParser.events(
          ~s(<div class="dnf-show"><h3>December 5 – Zepology</h3><p>9pm</p></div>)
        )

      assert Price.unknown() == DrumsNFlatsParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == DrumsNFlatsParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the show's product page", %{event: event} do
      assert "https://www.drumsnflats.com/product/the-almost-hip-tragically-hip-tribute-live-at-drums-n-flats-fri-dec-4-2026/" ==
               DrumsNFlatsParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the show's product page", %{event: event} do
      assert "https://www.drumsnflats.com/product/the-almost-hip-tragically-hip-tribute-live-at-drums-n-flats-fri-dec-4-2026/" ==
               DrumsNFlatsParser.details_url(event)
    end

    test "falls back to the live music page without a product link" do
      [event] =
        DrumsNFlatsParser.events(
          ~s(<div class="dnf-show"><h3>December 5 – Zepology</h3><p>9pm</p></div>)
        )

      assert "https://www.drumsnflats.com/live-music/" == DrumsNFlatsParser.details_url(event)
    end
  end
end
