defmodule MusicListingsWeb.EventFormComponents do
  @moduledoc """
  Hints shown under the fields of the admin forms that edit events and submitted events.
  """
  use Phoenix.Component

  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Price

  @doc """
  Renders a hint below a form input: `{:ok, message}`, `{:warn, message}` or nil for none.
  """
  attr :hint, :any, default: nil

  def field_hint(assigns) do
    ~H"""
    <p :if={@hint} class={["-mt-3 text-xs", hint_class(@hint)]}>{elem(@hint, 1)}</p>
    """
  end

  defp hint_class({:ok, _message}), do: "text-spotlight"
  defp hint_class({:warn, _message}), do: "text-ember"

  @doc """
  Builds the hint for a time: how it will be read, or `warning` if it can't be.
  """
  def time_hint(time, _warning) when time in [nil, ""], do: nil

  def time_hint(time, warning) do
    case ParseHelpers.build_time_from_time_string(time) do
      {:ok, parsed} -> {:ok, "→ Parses to #{Calendar.strftime(parsed, "%H:%M")}"}
      {:error, _reason} -> {:warn, warning}
    end
  end

  @doc """
  Builds the hint for a price: how it will be read, or `warning` if it can't be.
  """
  def price_hint(price, _warning) when price in [nil, ""], do: nil

  def price_hint(price, warning) do
    parsed = parse_price(price)

    case parsed.format do
      :unknown -> {:warn, warning}
      _format -> {:ok, "→ #{format_price_hint(parsed)}"}
    end
  end

  @doc """
  Parses a typed price, as unknown if it can't be read.
  """
  def parse_price(price) do
    Price.new(price)
  rescue
    _parse_error -> Price.unknown()
  end

  defp format_price_hint(%Price{format: :free}), do: "Free"
  defp format_price_hint(%Price{format: :pwyc}), do: "Pay what you can"
  defp format_price_hint(%Price{format: :fixed, lo: lo}), do: "$#{lo}"
  defp format_price_hint(%Price{format: :variable, lo: lo}), do: "$#{lo}+"
  defp format_price_hint(%Price{format: :range, lo: lo, hi: hi}), do: "$#{lo} – $#{hi}"
end
