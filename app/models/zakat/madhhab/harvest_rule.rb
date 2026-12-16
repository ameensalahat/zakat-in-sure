module Zakat
  module Madhhab
    # A madhhab's rule for zakat on a harvest: the share of the crop due for each way the land
    # was watered, and the nisab in kilograms (nil: any amount is zakatable). notes_key picks the
    # notes the harvest page shows (zakat.harvests.show.notes.<notes_key>).
    HarvestRule = Data.define(:rates, :nisab_kg, :evidence, :notes_key) do
      def initialize(rates:, nisab_kg:, evidence:, notes_key: :majority) = super

      def irrigations = rates.keys
      def rate_for(irrigation) = rates.fetch(irrigation.to_s)
    end

    # The Shafi'i, Hanbali and Maliki rule: nothing is due on less than five awsuq (Bukhari
    # 1447), and the rates are the same as in the Hanafi school (Bukhari 1483). Five awsuq is
    # about 653 kg in the figure the crops table of zakat-rulings.md gives; scholars differ.
    HarvestRule::FIVE_AWSUQ = HarvestRule.new(
      rates: { "natural" => BigDecimal("0.10"), "costly" => BigDecimal("0.05") },
      nisab_kg: BigDecimal("653"),
      evidence: "Bukhari 1483; Bukhari 1447"
    )
  end
end
