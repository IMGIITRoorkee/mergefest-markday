# Changelog

## 0.1.0 (unreleased)
- `MarkdayDayEvents` and `MarkdayAgenda` now show event end times (and end dates for multi-day events, or the date for full-day midnight-to-midnight events).
- Add optional `url` to `MarkdayEvent` and `onUrlTap` callbacks to `MarkdayDayEvents` and `MarkdayAgenda` to open event links.

- Move or restore individual sessions with `MarkdayRecurrence.rescheduled` and identify them by their original start.
- `MarkdayContinuousCalendar` scrolls through consecutive weeks across months. `MarkdayController.selectVisibleDay` selects a day without moving the current month or week.
- Add optional `group` field to `MarkdayEvent` and `MarkdayTimeline` to display events on a horizontal date axis with one pinned row per group, two-dimensional scrolling, pinch/wheel zoom, and RTL support.
- First version: a month calendar with event markers.
- Export events to iCalendar (`.ics`) via `eventsToIcs`.
- `MarkdayDayEvents` lists the selected day's events.
- `isDayEnabled` disables days that can't be selected.
- Events can repeat daily, weekly or monthly with `MarkdayRecurrence`.
- `MarkdayAgenda` lists upcoming events grouped by day. A multi-day event that's still going on is listed under the first day, with its dates.
- `MarkdayController` controls the visible month and selected day from code.
- `highlightWeekends` colours Saturdays and Sundays, on by default.
- `searchEvents` finds events by text, with the date of each occurrence.
- `googleCalendarLink` and `outlookCalendarLink` build calendar links for an event.
- `firstMonth` and `lastMonth` limit the months the user can move to.
- Days with more than three events show "+N" after the dots.
- `eventLoader` loads the events of each month as the user moves to it.
- `selectionMode: MarkdaySelectionMode.range` lets the user pick a range of days, reported through `onRangeSelected`.
- `firstDayOfWeek` chooses the day each week starts on, Monday by default.
- Add optional `end` field to `MarkdayEvent`, render multi-day events as bars across weeks, and export `eventCoversDay`.
- `dimPastDays` fades the number and event dots of days before today.
- `MarkdayAgenda` takes a `controller`: shared with a `MarkdayCalendar`, selecting a day, or the first day of a range, scrolls the agenda to it and scrolling the agenda shows its month in the calendar.
- Swipe, or drag with a mouse, to move between months, which now slide in and out.
- `onMonthChanged` is called with the first day of the new month whenever the month on screen changes (in week format, the month of the week's first day), but not when the calendar first appears.
- `MarkdayWeekView` shows a week with hours, with overlapping events side by side, and events of 24 hours or more in a strip above the hours. It takes the same `firstDayOfWeek` as `MarkdayCalendar`.
- `initialSelectedDay` starts the calendar with a day selected, without calling `onDaySelected`.
- `eventsToIcs`, `googleCalendarLink` and `outlookCalendarLink` use an event's `end`. The links' `duration` is now optional, and wins over `end` when given.
- `MarkdayFormat.week` shows one week and lets the arrows and swipes move by a week.
- Screen readers read each calendar day as its full date, with today, the number of events and the selected state. `eventCountLabel` translates the event count.
- `eventsToIcs` preserves recurring events, their duration and skipped dates. Each moved session is exported as an override with the series UID and original start.
- `ensureVisibleColor` and `colorContrastRatio` keep event colours visible on any background.
- `dimPastDays` fades the past part of multi-day event bars (and their `+N` overflow counts on past days), splitting bars that cross today so the title appears once on the unfaded part.
- `MarkdayCalendar`, `MarkdayAgenda` and `MarkdayTimeline` move on to the new day at midnight, without the app rebuilding them.
- `MarkdayYear` shows all twelve months as compact grids with event dots, year navigation, and `onMonthSelected` to open a month.
- Add `isDeadline` to `MarkdayEvent`, `MarkdayDeadlineLabels`, `deadlineCountdown`, diamond calendar markers, `"Due <time>"` row formatting, agenda countdown and closed styling, and zero-duration `.ics` (`CATEGORIES:DEADLINE`), Google Calendar, and Outlook exports.
