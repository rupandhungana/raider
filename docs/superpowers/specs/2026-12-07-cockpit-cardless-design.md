# Cardless ride cockpit design

## Intent

Make the Flutter ride screen feel less like a stack of cards by matching the
original React Native cockpit's open layout. Keep the important ride data easy
to read at a glance while riding.

## Goals

- Remove the inset-card treatment from ride stats and the bike viewer.
- Keep the large speed readout, two-column ride stats, lean information, and
  bike viewer visually open and readable.
- Preserve navigation guidance, permission notices, crash alerts, ride controls,
  accessibility labels, and the current 3D bike.

## Non-goals and constraints

- Do not change ride recording, navigation, or sensor behavior.
- Keep the route map and turn banner presentation, since they are essential
  navigation UI.
- Keep controls and permission notices functional; this is a visual-only change.
- Preserve existing uncommitted cockpit and bike-viewer work.

## Approaches

- **Match RN layout (selected):** unbox the ride stats and bike viewer, keeping
  the large speed, lean readout, and two-column stats. This directly addresses
  the card-heavy appearance and follows the requested reference.
- **Flatten stats only:** keep the bike viewer inside its card. Smaller scope,
  but leaves the cockpit feeling card-heavy.

## Implementation calls

Reuse Flutter's existing Material styles and theme tokens. Keep necessary
rounded map clipping and action-button shapes; "cardless" applies to content
surfaces, not every control.
