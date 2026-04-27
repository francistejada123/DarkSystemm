# Admin Resolved & Escalated Screens + Student Export Dialog

## Plan

### Files Created:
1. ✅ `lib/screens/resolved_tickets_screen.dart` — Dedicated screen for resolved tickets with category filter + CSV/PDF export
2. ✅ `lib/screens/escalated_tickets_screen.dart` — Dedicated screen for escalated tickets with category filter + CSV/PDF export

### Files Edited:
1. ✅ `lib/screens/admin_dashboard.dart` — Resolved & Escalated metric cards now tappable (navigate to dedicated screens)
2. ✅ `lib/screens/my_tickets_screen.dart` — Fixed buggy nested exports; replaced with single export button that opens CSV/PDF choice dialog
3. ✅ `lib/providers/ticket_provider.dart` — Added `resolvedTicketsStream()` and `escalatedTicketsStream()`
4. ✅ `lib/main.dart` — Registered `/resolved_tickets` and `/escalated_tickets` routes

## Progress
- [x] Create resolved_tickets_screen.dart
- [x] Create escalated_tickets_screen.dart
- [x] Update admin_dashboard.dart
- [x] Fix my_tickets_screen.dart exports
- [x] Update ticket_provider.dart
- [x] Update main.dart routes

## Completed 🎉
