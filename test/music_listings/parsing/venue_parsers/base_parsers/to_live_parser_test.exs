defmodule MusicListings.Parsing.VenueParsers.BaseParsers.ToLiveParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.VenueParsers.BaseParsers.ToLiveParser

  defp event(start_date_time, end_date_time, description) do
    %{
      "fields" => %{
        "dateTime" => start_date_time,
        "eventEndDateTime" => end_date_time,
        "tileDescription" => description
      }
    }
  end

  describe "additional_dates/1" do
    test "only returns the weekly day of a weekly series" do
      dates =
        "2026-10-01T00:00-04:00"
        |> event(
          "2026-12-17T13:00-04:00",
          "A free weekly concert series every Thursday at noon, featuring incredible Toronto-based artists."
        )
        |> ToLiveParser.additional_dates()

      assert 11 == Enum.count(dates)
      assert ~D[2026-10-08] == List.first(dates)
      assert ~D[2026-12-17] == List.last(dates)
      assert Enum.all?(dates, &(Date.day_of_week(&1) == 4))
    end

    test "returns every day of any other run" do
      expected = [~D[2026-10-07], ~D[2026-10-08]]

      for description <- ["One of the greatest musicals ever written.", nil] do
        event = event("2026-10-06T19:30-04:00", "2026-10-08T19:30-04:00", description)
        assert expected == ToLiveParser.additional_dates(event)
      end
    end
  end
end
