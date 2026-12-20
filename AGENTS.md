# SimpleUnitText Maintainer Notes

## Scope
- Keep the addon lightweight and text-first.
- Preserve the existing player/target HUD behavior unless a change is explicitly requested.
- Prefer small shared modules over growing another monolithic file.

## Midnight Safety
- Treat `UnitHealthPercent`, `UnitPowerPercent`, `UnitPower`, `UnitPowerMax`, `GetComboPoints`, and similar unit-resource APIs as potentially returning Secret values.
- Do not compare, add, subtract, clamp, cache, serialize, or stringify Secret values in normal Lua logic.
- Only pass Secret values directly into Blizzard APIs/widgets that are documented or already proven safe for redisplay.
- When a display transform is needed, prefer Blizzard curve objects (`CurveConstants`, `C_CurveUtil.CreateCurve`, `C_CurveUtil.CreateColorCurve`) over custom Lua math.

## Client Feature Flags
- One build supports 12.1.x and 12.2. Gate anything a newer client adds behind `ns.Features` (`SimpleUnitText_Features.lua`): detect the capability itself (an API, enum or tag), never a version number, and give the older client a working fallback.
- `abbreviatedNumbers` (12.2.0, `Enum.SecretTag.Quantity`): only then may Secret values go to `NumericFormatter:FormatNumber`. Without it presets show full numbers through `SetFormattedText`.
- Read flags at settings time, not in the render path. Tests cover both states.

## Display Rules
- Health and mana recoloring should flow through color curves, not manual percent thresholds.
- Secondary-resource redisplay should stay in the display lane: direct redisplay or Blizzard curve-based remapping only.
- If a new rendering path needs a numeric decision on a resource value, stop and verify it is not Secret-safe first.

## Config / Data Rules
- Shared settings belong in the DB/profile layer; UI code should not invent parallel state.
- Global vs character scope should keep using `SimpleUnitTextDB` plus `SimpleUnitTextCharDB`.
- Export/import payloads must contain settings only, never runtime or Secret-derived values.
- Account scope resolves as: account profile (`SimpleUnitTextDB.globalProfiles`) with class-owned sections (`secondary`) taken from `SimpleUnitTextDB.classProfiles[CLASS]`. Character scope (`SimpleUnitTextCharDB.charProfiles`) is a full override.
- Read and edit settings through `DB:GetActiveProfile()`; nested edits land in the owning layer. Invalidate via the DB API (scope/profile/class-layer setters), never by caching layer tables in UI code. Resolution happens at settings/login time, not in the render path.

## Options UI
- The options window follows the PopAuras editor style (`C:\projects\PopAuras` `Util/Theme.lua`, `Options/EditorDesign.lua`); keep tokens in `SimpleUnitText_UITheme.lua`.
- Module split: `SimpleUnitText_UIWidgets.lua` (factories, settings grid, stacks, dialogs), `SimpleUnitText_OptionsColor.lua` (color mode + curve editor), `SimpleUnitText_Options.lua` (window shell, nav, tabs), `SimpleUnitText_OptionsPages.lua` (HUD pages), `SimpleUnitText_OptionsLayout.lua` (Layout page: element anchors, snapping, HUD scale), `SimpleUnitText_OptionsProfiles.lua` (profiles, import/export).
- Add settings as declarative grid entries (`kind`, `label`, `get`, `set`, optional `shown`) that read/write the profile; register new pages with `ConfigWindow:RegisterPage`.
- Run `tests/runtime.lua`, `tests/profiles.lua`, `tests/options.lua` and `tests/layout.lua` with a Lua 5.1 interpreter from the repository root.

## HUD Elements / Layout
- Every text line is its own element window (`SimpleUnitText_Layout.lua` registry, frames in `SimpleUnitText_Elements.lua`). Element anchors live in `profile.elements[key]` (account profile); the secondary window keeps its anchor in the class-owned `profile.secondary`.
- An anchor whose `relativeTo` is another element key attaches the element to that element's group; anything else (UIParent, Blizzard frame, CUSTOM) makes it a group root. Keep the anchor graph acyclic (`ns.Snap.WouldCreateCycle`, `Layout.RepairCycles`).
- Snap/graph math stays pure in `SimpleUnitText_Snap.lua` (no WoW API) so it stays testable. Dragging is the only place with an `OnUpdate`, and only while a drag is in progress.
- Text formats are fixed presets (`SimpleUnitText_Formats.lua`), resolved to a format string + Blizzard formatter at settings time. Only offer a preset for an element when every value it shows has the Quantity secret tag accepted by `NumericFormatter:FormatNumber`, or is passed straight to `SetFormattedText`.
- Pre-v4 `mainFrame`/`layout` settings are converted by `DB:MigrateLegacyLayout` (also for old export strings without `layoutVersion`); the first v4 login keeps a copy in `layoutBackupV3`.
