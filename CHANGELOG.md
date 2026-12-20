# Changelog

## Unreleased

- Works on 12.1.7 and 12.2 from one build. Short numbers (1.84M, +24.1k, Stagger 15.3k) turn on automatically on 12.2; on 12.1.7 those presets show full numbers instead of blank text. `/sut features` lists which client features are active. Added 12.1.7 (120107) to the TOC.

- Every HUD line is now its own small window: player health, player power, player shields, target name, target health, target power and the secondary resource can each be enabled and placed on their own. Unlock the HUD (options open) to see outlines; drag to move, drop near another element to snap and attach it, drag a group's first element (or Ctrl-drag any member) to move the whole group, Shift-drag to place without snapping. New Layout page with anchor target, points, offsets, detach and reset per element, plus HUD scale and snap distance.
- Existing layouts are converted automatically and look the same (player health keeps the old position, the other lines are attached with the old gaps). A copy of the old layout settings is kept in the SavedVariables. Old export strings still import.
- Text format presets for health and power: Percent, Percent %, Current (1.84M), Current / Max, Percent + Current, Missing (-540k), full number. Defaults are unchanged.
- New: player shield and heal absorb text, target name line with level and elite/rare/boss marker, DEAD / GHOST / OFFLINE status text, HUD fade by combat / target state, hide in vehicles and pet battles, hide health at full, font shadow.
- Secondary resource: Arcane Charges, Essence and Stagger, and "/ max". The secondary now shows the actual count by default; "Scaled to Display Max" remains as an option. Auto Detect resources switch to the actual count on upgrade (a shared display max could show e.g. a druid's 5 combo points as 6); an explicitly chosen resource keeps its scaling.
- Options window: scroll bar hidden when nothing scrolls, footer shows the active scope and profile again, settings grids no longer start in one column on first open.

- Redesigned the options window to match the PopAuras editor: two-column settings grids, sliders for sizes and spacing, flat swatches, confirmation for destructive profile actions.
- Improved HUD performance by refreshing only affected displays.
- Reduced background updates while retaining Soul Fragments support.
- Fixed secondary resource and specialization color overrides.
- Secondary resource settings are now saved per class and shared automatically by every character of that class on the account (e.g. set up combo points once for all Rogues). Fonts, layout and health/power text stay in the account profile; character profiles still override everything. Existing settings are migrated automatically.

## v12.1.1

- Fixed an error when targeting units whose class or resource data is restricted.
- Updated target health and power colors to use Secret-safe color curves.

## v12.1.0

- Update UI
- Add support for 12.1.0
- Cleanup Color Selector
- Remove unused options

## v0.1.1

- Fix CurseForge release metadata
- Remove local helper scripts from the repository
- Clean up README release references

## v0.1.0

- Initial Addon
