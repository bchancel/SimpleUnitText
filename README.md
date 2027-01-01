# PopUnitText (Formerly SimpleUnitText)

Lightweight text HUD for WoW Retail.

- `/put` (or `/sut`) opens the standalone config window.
- Resize the editor from the bottom-right corner. Use **UI Scale** in the sidebar to zoom without changing HUD size. Click the percentage to reset zoom.
- **Arrange HUD** temporarily unlocks placement and hides the editor. Drag near another element to attach it, Ctrl-drag to move a group or Shift-drag to skip snapping. The grid is a visual guide. **Cancel** restores positions and snapping. **Save & Exit** keeps changes and returns to the editor. Both preserve your HUD lock.
- Choose **General > Style > Global Font** for the profile. Each text section can follow **Default** or pin its own face. **Standard** always uses the WoW font. Search also includes installed fonts registered with LibSharedMedia. Hover to try a face before selecting it.
- Click the chevron beside **Preview** to collapse or expand the sample. Switch between 20%, 60% and 100% to compare colors and fills. Samples use illustrative values and shrink to fit when needed.
- **Secondary > Style** combines graphics, text and colors. **Test Fill** cycles the preview and HUD together. The **Layout** button beside **Arrange HUD** opens the anchor settings for the current Player, Target or Secondary section.
- Under **Secondary > Style**, choose **Color Curve** for custom stops or **Fixed Breakpoints** for First Point, Halfway and Last Point. **All Points Together** colors filled points by the total. **Each Point Its Own** samples each slot separately. Full-color and flash effects still apply at maximum.
- For **Combo Points**, the curve shows the percentage at each whole point. With a cap of five, one point is 20% and three are 60%. The editor uses a labeled five-point sample when the cap is unavailable. Enabled overrides take priority in this order — individual spec, All Druid or All Rogue, All Specs, then Default.
- Druids using Auto Detect or Combo Points can enable **Hide When Inactive / Wrong Form** and **Show Unspent Points Outside Cat Form** under **Secondary > General**. This keeps unspent points visible in Bear Form and hides the display at zero outside Cat Form.
- Secondary resources (combo points, chi, holy power, ...) as text or as orbs, blocks, slanted bars, diamonds, a segmented bar, pips or an arc.
- Supports global or character-scoped profiles, export/import, advanced font styling, a secondary resource window, and color-curve based HP/mana recoloring.
