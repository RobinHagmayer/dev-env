# AGENTS.md snippets

This is a copy/paste reference, not an active instructions file. Start a
project’s `AGENTS.md` with the baseline, then copy only the optional snippets
that apply. Add project-specific commands and conventions in the project itself.

## Baseline for every project

- Before adding complexity for a speculative or vanishingly unlikely race or
  security edge case, explain the concrete failure mode, likelihood, and
  complexity cost to the user and get their buy-in. Do not silently expand
  scope for theoretical robustness.
- Keep logic in one function by default. Extract a helper when it enables
  meaningful composition or is actually reused. Do not extract single-use
  helpers preemptively; keep the logic at the call site unless the helper
  hides a genuinely complex boundary or has a clear independent name that
  makes the caller easier to read.
- Validate unknown values once at the boundary that owns them. Pass typed
  values inward instead of repeating `typeof value === "object"` and
  property-existence checks. Do not defensively revalidate values already
  guaranteed by a schema, constructor, or internal type.
- When constructing data that crosses a boundary, such as a database row,
  API payload, or log entry, prefer explicitly selecting fields over spreading
  an existing object. Check for unintended fields, property overrides, and
  shallow copies. Use spread where it makes the code clearer and those
  concerns do not apply, such as straightforward fixture composition.

## Optional snippets

<!-- Give each snippet a heading and a “Use when” note. Copy only the
instruction text into the project's AGENTS.md. -->
