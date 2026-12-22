# zinwe_ui

Zinwe design in code, shared by both apps. Values come from the Tokens board
(`_v2/boards/work/Tokens.dc.html`, same as zinwe-frontend `palette.css`).

- `ZinweColors`: ink `#141210`, ink 2, muted, surfaces, lines, accent `#F26A0A`, accent tint/text, ok / warn / danger.
- `ZinweType`: page title 30/700, phone title 26/700, heading 18/700, body 14/400, label 13/600, button 14/600, small 12.
- `ZinweSpacing` (4 … 40, 44 touch target) and `ZinweRadii` (8 control, 10 button, 12 card, 16 sheet, pill).
- `ZinweTheme.light()`: Material 3 theme from the tokens. Dark: none until dark boards exist.
- Widgets: `ZinwePrimaryButton`, `ZinweTextField`, `ZinweCodeField`, `ZinweChoiceRow`, `ZinweEmptyState`,
  `ZinweLoadingState`, `ZinweErrorState`, `ZinweOfflineState`, `ZinweOfflineBanner` (all copy in sentence case).
- From the OK'd app boards (proto/app ChatThread, Tasks, AddTask; MB8): `ZinweChatBubble`, `ZinweAvatar`,
  `ZinweDatePill`, `ZinweTaskCard`, `ZinwePill`, `ZinweSectionHeader`, `ZinweSheet` / `showZinweSheet`, and the
  undo toast `showZinweUndoToast` ("Done · Undo", "Approved · Undo", "Reopened · Undo", L2).
- Geist (OFL) ships in `fonts/` and is the theme font.
