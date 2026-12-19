defmodule MusicListingsSchema.Event do
  @moduledoc """
  Schema to represent an event
  """
  use MusicListingsSchema.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: pos_integer(),
          external_id: String.t(),
          title: String.t(),
          headliner: String.t(),
          openers: [String.t()],
          date: Date.t(),
          time: Time.t() | nil,
          price_format: :fixed | :free | :pwyc | :range | :unknown | :variable,
          price_lo: Decimal.t(),
          price_hi: Decimal.t(),
          age_restriction: :all_ages | :eighteen_plus | :nineteen_plus | :unknown,
          ticket_url: String.t(),
          details_url: String.t(),
          locked_from_updates?: boolean(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "events" do
    field :external_id, :string
    field :title, :string
    field :headliner, :string
    field :openers, {:array, :string}
    field :date, :date
    field :time, :time
    field :price_format, Ecto.Enum, values: [:fixed, :free, :pwyc, :range, :unknown, :variable]
    field :price_lo, :decimal
    field :price_hi, :decimal

    field :age_restriction, Ecto.Enum,
      values: [:all_ages, :eighteen_plus, :nineteen_plus, :unknown]

    field :ticket_url, :string
    field :details_url, :string
    field :deleted_at, :utc_datetime
    field :locked_from_updates?, :boolean, source: :locked_from_updates, default: false

    belongs_to :venue, MusicListingsSchema.Venue

    timestamps()
  end

  @doc """
  Builds a changeset for updating a listed event.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :title,
      :openers,
      :date,
      :time,
      :price_format,
      :price_lo,
      :price_hi,
      :age_restriction,
      :ticket_url,
      :details_url,
      :locked_from_updates?
    ])
    |> validate_required([:title, :date, :price_format, :age_restriction])
    |> sync_headliner()
  end

  # Most parsers use the title as the headliner.  The headliner isn't shown on the edit form,
  # so carry a title correction over to it rather than leave the old one in search and JSON-LD.
  defp sync_headliner(%Ecto.Changeset{data: %{title: same, headliner: same}} = changeset) do
    case fetch_change(changeset, :title) do
      {:ok, title} -> put_change(changeset, :headliner, title)
      :error -> changeset
    end
  end

  defp sync_headliner(changeset), do: changeset
end
