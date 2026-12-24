# P1 Provisional Balance Profile

**Status:** IMPLEMENTATION SCAFFOLDING ONLY — NOT A PRODUCT APPROVAL.

This document records numeric values currently present in P1 source so they are visible and cannot be mistaken for approved balance. These values let the connected systems exercise clock advancement, effects, treatment, persistence and restore during integration testing. They remain provisional wherever the decision register leaves exact rates, coefficients, effect magnitudes or treatment times open.

Approved decisions in `P1_NEEDS_CONTRACT.md` and `P1_SURVIVAL_SYSTEM_SPEC.md` take precedence. This document does not approve any new mechanic or numeric value. Replace provisional values only through an explicit decision update; do not silently promote them to final balance.

## Provisional values currently used by source

| System | Current [PLACEHOLDER] source value | Status / notes |
|---|---|---|
| Hunger depletion | 1.0 need point per in-game hour | Provisional implementation value; exact depletion rate remains open. |
| Thirst depletion | 2.0 need points per in-game hour | Provisional implementation value; exact depletion rate remains open. |
| Hunger / thirst activity penalties | At 20–39: activity multiplier ×0.9; at 1–19: ×0.8 (zero uses the separate Health-damage path) | Provisional thresholds/effects; exact performance consequences remain open. |
| Hunger at zero | 1.0 Health point per in-game hour | Provisional damage magnitude; not approved final balance. |
| Thirst at zero | 2.0 Health points per in-game hour | Provisional damage magnitude; not approved final balance. |
| Environmental exposure accumulation | Cold: 1 point/hour for 0<T<5°C, 2/hour for −10°C≤T≤0°C, 3/hour below −10°C; heat: 1/hour for 30°C<T≤35°C, 2/hour for 35°C<T≤40°C, 3/hour above 40°C | Rates and inner band boundaries are provisional. The danger thresholds (<5°C and >30°C) are approved. |
| Environmental protection | Clothing ×0.7; shelter ×0.5; heating/cooling ×0.25; wind, rain and wetness each ×1.25 | Provisional coefficients; exact coefficients remain open. |
| Safe-environment recovery | 2 exposure-index points/hour; 3/hour with suitable shelter conditions | Provisional recovery coefficients. |
| Environmental exposure performance | Activity multiplier ×0.9 at exposure index ≥50 | Provisional effect magnitude; the 50 threshold for performance consequences is approved, the exact penalty is not. |
| Environmental exposure Health damage | 1 Health point/hour at index ≥75; 2/hour at index ≥90 | Provisional damage magnitudes; the 75 threshold allowing Health damage is approved, exact rates are not. |
| General illness Health damage | Serious: 1/6 Health point/hour; critical: 1/hour after the approved 48-hour response window | Provisional damage magnitudes. The one-illness model, severity tiers and stage timing are approved; exact damage magnitude remains open. |
| Injury Health damage | Wound/bite: minor 0.25, serious 1.0, critical 2.0 Health/hour; impact: serious 0.25, critical 1.0; burn: serious 0.5, critical 1.5 | Provisional effect magnitudes; injury family/severity semantics are approved, detailed damage mapping remains open. |
| Injury movement / weapon use | Serious ×0.9; critical ×0.8 for the relevant body location | Provisional impairment coefficients; detailed mapping remains open. |
| Injury treatment duration | Minor 4h; serious 12h; critical 24h; bite wound 6h | Provisional treatment-time baselines. |
| Doctor infection treatment | 12h base duration, subject to current facility/doctor modifiers | Provisional duration; not an approved final treatment time. |
| Facility treatment modifiers | Facility level 1 ×0.75; level 2 ×0.5; doctor presence ×0.75 | Provisional duration multipliers; upgrade multipliers remain open. |
| Medicine dose consumption | One inventory item per general-medicine or special anti-infection activation | Provisional dose-count default; exact dose/stock rules remain open. |
| World-climate sample | Neutral ambient 20°C; one sample per 1.0 real-time second; any safehouse within 5 world units is treated as sheltered/safe/suitable | Integration-only static producer. This is not a weather model, final safehouse radius or world climate design decision. |

## Approved values — do not confuse with provisional rows

- Fatigue range/bands, continuous wakefulness depletion over 24 in-game hours, two-hour rest recovery and eight-hour safe sleep recovery are approved by the DEC register.
- Ambient danger thresholds are below 5°C for cold and above 30°C for heatstroke. The exact threshold boundaries are enforced continuously in source; the rates and coefficients remain provisional.
- Environmental exposure index thresholds 25 / 50 / 75 for warning, performance consequences and permission for Health damage are approved. The exact penalty/damage magnitudes remain provisional.
- General illness has one unresolved case, three severity tiers, 12/24/48-hour progression/response baselines, and 12/24/48-hour stage recovery durations. General medicine doubles recovery speed. Exact Health damage magnitude remains provisional.
- Zombie infection 24-hour active and 48-hour critical windows, bite thresholds and warning milestones remain governed by the approved DEC decisions.
- Treatment separation (general illness vs. zombie infection vs. physical injury) and special anti-infection medicine rescue rules remain governed by the approved DEC decisions.

## Runtime and balance gates

- Godot 4.8 parser/import and P1 foundation fixtures must run before runtime behavior is claimed.
- Godot testing should verify that each provisional parameter is wired to the correct state owner and that no duplicate Health authority or duplicate damage path exists.
- Provisional rates must not be described as approved or release-ready. Balance validation and any value changes require a separate evidence-based decision.
- This profile does not block source integration or pre-Godot static QA; it explicitly preserves the open design decisions rather than guessing them.
