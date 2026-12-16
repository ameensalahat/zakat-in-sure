module Zakat
  module Madhhab
    # The four Sunni schools, in the order the settings page lists them. Each key names the
    # rule set that decides how a school treats every account (zakat-rulings.md).
    REGISTRY = {
      "hanafi" => "Zakat::Madhhab::Hanafi",
      "shafii" => "Zakat::Madhhab::Shafii",
      "hanbali" => "Zakat::Madhhab::Hanbali",
      "maliki" => "Zakat::Madhhab::Maliki"
    }.freeze

    def self.available = REGISTRY.keys

    def self.for(key)
      class_name = REGISTRY.fetch(key.to_s) { raise ArgumentError, "Unknown madhhab: #{key}" }
      class_name.constantize.new
    end
  end
end
