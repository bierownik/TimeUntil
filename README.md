# Time Until

A plugin that shows how many Days/Hours/Minutes remain until a date.

Inspired by [DankMaterialShell](https://danklinux.com/) plugin [timeuntil](https://github.com/duxlabs-dev/dux-plugin-registry/issues/402).

## Features

- Remaining time is displayed on the Bar (horizontal).
- Remaining time is recalculated:
  - When changing settings.
  - When enough time passes for each unit to tick down by 0.1 or once a day, whichever is first.
- Time is shown with up to 1 decimal value.
- Time is calculated against your OS time.
- When the target date time passes, the widget shows the time overdue instead.

## Screenshot

![Screenshot bar](img/screenshot-bar.png)

## Plugin

| **key**               | **type** | **default**        |
|-----------------------|----------|--------------------|
| timeuntil_target_date | string   | "2027-11-03 12:00" |
| timeuntil_time_units  | select   | "days              |
| timeuntil_after       | ""       |                    |