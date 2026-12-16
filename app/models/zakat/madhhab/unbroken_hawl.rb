# The hawl of the Shafi'i, Hanbali and Maliki schools: net wealth must stay at or above
# nisab on every day of the year. A day below nisab ends the year, and it starts again on
# the day wealth reaches nisab (zakat-rulings.md, nisab drops during the year, cash, gold
# and silver; al-Nawawi, al-Majmu' 5/506; al-Bahuti, Kashshaf al-Qina' 2/179).
#
# Two rules in that table are not modelled because Sure cannot tell the money apart: money
# received mid-year has its own year, and trade profit follows its capital. The whole
# balance of an account is treated as one year.
class Zakat::Madhhab::UnbrokenHawl < Zakat::Madhhab::Hawl
  def self.breaks_below_nisab? = true

  private
    def watch_nisab(day, net)
      # The first and the last day have their own reasons (below_nisab_at_start, below_nisab_at_end).
      return if day == start_date || day == zakat_date || @dipped_below_nisab_on

      nisab = nisab_for(day)
      return :missing_nisab if nisab.nil?

      @dipped_below_nisab_on = day if net < nisab
      nil
    end
end
