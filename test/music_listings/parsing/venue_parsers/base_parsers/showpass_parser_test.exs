defmodule MusicListings.Parsing.VenueParsers.BaseParsers.ShowpassParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.VenueParsers.BaseParsers.ShowpassParser

  @event %{
    "id" => 1,
    "starts_on" => "2027-01-22T01:30:00Z",
    "show_on_calendar" => true,
    "date_time_to_be_determined" => nil
  }

  defp listed?(overrides) do
    ShowpassParser.events(%{"results" => [Map.merge(@event, overrides)]}) != []
  end

  describe "events/1" do
    test "keeps events with a set date, whether the TBD flag is null or false" do
      assert listed?(%{"date_time_to_be_determined" => nil})
      assert listed?(%{"date_time_to_be_determined" => false})
    end

    test "drops events whose date is to be determined" do
      refute listed?(%{"date_time_to_be_determined" => true})
      refute listed?(%{"starts_on" => nil})
    end

    test "drops events hidden from the calendar" do
      refute listed?(%{"show_on_calendar" => false})
    end
  end
end
