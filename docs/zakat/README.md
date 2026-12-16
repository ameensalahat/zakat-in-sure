# Zakat in Sure: round two

Round two asked for a stronger version of the hackathon solution with no new features, so this is
about design, not scope. Everything here lives in the zakat files. The rest of Sure is untouched.

## What I changed, and why

**The madhhab setting now does what it said.** The hackathon version had a `madhhab` setting
and a registry, but only Hanafi existed, so the setting was a dropdown with one entry and the
architecture promised something it did not deliver. The rulings doc already held the difference
between all four schools, with sources. I made the code match it.

| Change | Why |
| --- | --- |
| Hanafi, Shafi'i, Hanbali and Maliki are all real rule sets | The rulings table already existed and was verified. The setting is now a real choice |
| The rules the four schools share (interest, bonds, insurance, crypto, pensions, property) moved out of the Hanafi folder into `Zakat::Madhhab::AccountRules` | They were stated once as Hanafi rules. They are the same in all four, so they should be written once. Each school now states only where it differs: worn jewellery, money owed to the user, and debts |
| `Base` lists the questions every school must answer, and a missing one raises | Before, the calculator asked `respond_to?` and quietly used a default when a school did not define a policy. A new school could be wrong without any error |
| `deduct_debts?` (true or false) became `debt_deduction` (`:full`, `:none`, `:from_cash`) | Maliki debts come off cash only. A yes/no could not say that |
| The year check is its own class per family of rule (`Hawl` for Hanafi, `UnbrokenHawl` for the rest) | The schools differ on whether a dip below nisab breaks the year. This was a boolean tucked inside one class. Now the page explains it ("fell below nisab on 10 January") and shows the day on the timeline |
| The Maliki do not offer a payment button for an estimate | Their school does not allow paying zakat before the year ends. The calculator knew this; the page still showed the button |
| Harvest rules per school, with notes per school | Hanafi has no nisab on crops. The other three need five awsuq |
| Two new questions (`debt_kind`, `debt_coverable`), asked only to the Maliki | The Maliki rule depends on the kind of money owed and on whether other goods could pay a debt. I ask rather than guess |

## What I did not do

These are in the rulings table. They are not implemented because I found no sourced method, and
the doc says not to invent one.

- **New money mid-year.** Shafi'i, Hanbali and Maliki give money received during the year its
  own year. A bank balance cannot tell new money from old. The balance is treated as one year,
  as the Hanafi do.
- **Trade profit** follows the same limit.
- **The trade-goods exception** to a dip below nisab: Sure does not know which part of an account is trade goods.
- **The 653 kg figure** for five awsuq is a common estimate. The rulings doc marks it
  NEEDS_SCHOLAR. The page says so and tells the user to ask a scholar if the harvest is close to it.
- The Maliki year check takes debts off cash by account type, while the calculation uses the
  user's answer per debt.

## How to check it

Every row of the madhhab table in `zakat-rulings.md` has a test in
`test/models/zakat/madhhab/schools_test.rb`, and `schools_calculator_test.rb` runs the real
calculator on the same balances under each school and compares the answers. `unbroken_hawl_test.rb`
covers the year check day by day.

```
bin/rails test test/models/zakat test/controllers/zakat test/controllers/zakat_controller_test.rb \
  test/views/zakat test/models/demo/zakat_generator_test.rb
```

370 tests, no failures. The suite had 329 before.
