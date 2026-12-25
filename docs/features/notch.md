# Notch

An opt-in surface around the camera housing. It shows the current song, the next meeting or a volume
change, and opens on hover for playback controls and a **Join** button. Switch it on in
**Settings → Widgets → Notch**.

## Invariants

- **Off by default, and off costs nothing.** `AppCore` creates `NotchCoordinator` only when
  `notchEnabled` is on. Turning it off stops the player reads and releases the panel.
- **One thing at rest.** `NotchPresentation.resolve` decides: volume, then a due meeting, then the
  song. Nothing to show means no window on screen.
- **It has no data of its own.** The meeting is `CalendarCoordinator.cardedMeeting`, the same one the
  launcher's join card shows, and Calendar keeps its own switch. Playback goes through
  `PlayerService`. The notch never asks for a permission.
- **The panel is only as large as what it draws**, so the menu bar beside it stays clickable. During
  an animation it holds the larger of the two sizes, then shrinks to fit.
- **Nothing watches the mouse.** A tracking area on the panel reports the pointer. There is no global
  event monitor.
- **Full-screen Spaces are left alone** through `.fullScreenNone`. Nothing polls the window list.
- **It stays on this Mac.** `notchEnabled` is excluded from backups and has no `settings.json` key.

## Reading the player

Tinycast has no push source for the current track, so `NotchPlayerMonitor` reads it on a timer. Each
read starts `osascript`, as the [Now Playing widget](widgets.md#sources-and-lifetimes) does.

| State   | Interval   |
| ------- | ---------- |
| Open    | 3 seconds  |
| Playing | 6 seconds  |
| Idle    | 15 seconds |

Music and Spotify also post a notification when playback changes, which triggers a read at once. A
browser or another player waits for the next read. Reads stop while the displays sleep. A paused song
stays for 30 seconds so it can be resumed. A player that was already paused never appears.

A read can time out or land between two songs. While a song is showing, a read that finds nothing is
repeated every 2 seconds, and the song leaves after the fourth in a row. It leaves at once when its
player has quit.

## Displays

`NotchLayout` takes plain measurements, so the suite covers it without a display. The notch uses the
display with a camera housing. Without one it draws a stand-in at the centre of the menu-bar display,
only while there is something to show. That stand-in can cover the menus of an app with many of them.

Volume appears here only for Tinycast's own volume commands, and only when the pointer is on the same
display. Otherwise the usual volume HUD answers.

## Manual checks

- Play, pause and skip from Music, Spotify and a browser. The compact shape follows each one.
- Move the pointer across the notch to a menu without stopping. It stays closed.
- Open it with the pointer thrown at the very top edge of the screen.
- Click the menu-bar items right beside it, closed and just after closing.
- Turn **Show animations** off. It opens, closes and leaves the screen at once.
- Enter a full-screen app and use a Tinycast volume command. The volume HUD answers.
- Connect, disconnect and rearrange displays, and close the lid with one attached.
- With music playing and the palette closed, measure CPU and memory with the switch off and on.
