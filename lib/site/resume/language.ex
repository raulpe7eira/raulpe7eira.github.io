defmodule Site.Resume.Language do
  @moduledoc "A spoken language. Proficiency levels are LinkedIn's; their labels come from Gettext."

  use Ecto.Schema

  import Ecto.Changeset

  alias Site.Resume.Translated

  @proficiencies [
    :elementary,
    :limited_working,
    :professional_working,
    :full_professional,
    :native_or_bilingual
  ]

  @primary_key false
  embedded_schema do
    embeds_one :name, Translated
    field :proficiency, Ecto.Enum, values: @proficiencies
  end

  @doc "Step of a proficiency on LinkedIn's scale, from 1 (elementary) to 5 (native)."
  def level(proficiency), do: Enum.find_index(@proficiencies, &(&1 == proficiency)) + 1

  @doc "Number of steps on the proficiency scale."
  def levels, do: length(@proficiencies)

  @doc false
  def changeset(language, attrs) do
    language
    |> cast(attrs, [:proficiency])
    |> cast_embed(:name, required: true)
    |> validate_required([:proficiency])
  end
end
