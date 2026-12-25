# Service reminders

A reminder has a service (e.g. "Oil Change"), a due odometer reading and/or a due date, optional
repeat rules (`repeat_every_km`, `repeat_every_months`) and how early it turns "due soon"
(`remind_before_km` default 1000, `remind_before_days` default 7).

**Status** (computed on the server): `overdue` when the date has passed or the tracked odometer is
past the due reading; `due_soon` inside the margins; otherwise `upcoming`. The distance part relies on
the vehicle's tracked odometer (see TRIPS.md / odometer tracking).

**Rolling forward**
- Logging a service closes the open reminders for the same service type (case-insensitive) on that
  vehicle, and a repeating one creates the next from the service's odometer and date.
- `POST /maintenance-reminders/{id}/complete/` does the same using the current odometer and today.
- `POST /maintenance-reminders/{id}/dismiss/` skips it without rolling forward.
- A backdated service from before the reminder existed does not count.

**Notifications**
- Web: browser notifications (opt-in button on the Service page) when a reminder becomes due or
  overdue, once per reminder and status. Needs the page open.
- Flutter: local notifications. Date-based reminders are scheduled with the system at 08:00 on the
  heads-up day and the due day, so they arrive with the app closed. Distance-based ones (due soon /
  overdue) are shown when the app refreshes its reminders after a sync.
- Not implemented: server-sent push (FCM/APNs), which would be needed to alert about distance
  reaching the margin while the app is closed.
