<p align="center">
  <img src="Media/Gitzy_logo.png" alt="Multimail_logo" width="100">
</p>

<h1 align="center">Gitzy</h1>

<br>

A small macOS menu bar app. Your git projects, your GitHub profile and a branch widget, all in one place.

Needs macOS 26 or newer. Built with Xcode 27.1.

## Preview
![Gitzy Preview](Media/Preview1.png)

<p align="center">
  <img src="Media/WidgetPreview.png" alt="Widget Preview">
</p>

## Download
Grab the latest [Gitzy.dmg](https://github.com/izzyflestado/Gitzy/releases/latest/download/Gitzy.dmg) from the [Releases page](https://github.com/izzyflestado/Gitzy/releases).

Drag Gitzy to Applications. On first launch, click "Open Anyway" in System Settings, under Privacy & Security.

## Setup

1. Open the project in Xcode and run it. No Apple Developer account needed. Want your own signing? See `Local.xcconfig.example`.
   Builds without it are signed ad hoc, so macOS forgets the Accessibility permission after every rebuild. To keep it, sign in to Xcode with your Apple ID (Xcode, Settings, Accounts; a free account works), copy `Local.xcconfig.example` to `Local.xcconfig` and put your Team ID in it. `make-dmg.sh` uses it too.
2. Make a classic GitHub token with only `read:user` at github.com/settings/tokens.
3. Click the Gitzy icon in the menu bar, then press Settings (the gear at the bottom). Under GitHub account, paste your token and press Connect.
4. macOS will ask to let Gitzy control Xcode, VS Code, Finder and Terminal. Say yes. That's how it knows what's open. You can change it in System Settings, Privacy & Security, Automation.
5. When the widget is on and VS Code or Kiro comes to the front, macOS asks for Accessibility. Allow it in System Settings, Privacy & Security, Accessibility, so the widget follows you when you switch between windows of the same editor. Without it, the widget only updates when you switch apps, and it can be one window behind.


## Features

**Projects tab**
- Add a folder, or scan a folder and it finds every repo inside
- Shows the branch of each project
- Sort by custom (drag them), name, recently added or last commit
- Each row opens the project in Finder, Terminal, your IDE or its GitHub page
- Finder and Terminal can open a new window each time, or show the window that is already open. Press again while that window is in front and it opens a new one

**Widget tab**
- A small floating widget with the branch of the repo open in Xcode, VS Code or Kiro
- Follows switches between VS Code or Kiro windows (needs Accessibility)
- Press Return on the Widget tab to show or hide the widget
- Pick where it sits, its colors and its size
- App-Based Widget Visibility (in Settings): pick apps that show or hide the widget while they're on screen

**GitHub tab**
- Your @username, streak and the 12 month graph
- Recent activity under the graph. Pick GitHub or Local at the right of the heading:
  - GitHub: commits, pull requests, issues, reviews, new repos. A day with a single commit shows its message. Click one to open it
  - Local: every commit on this Mac in your saved projects from the last 30 days, pushed or not, one row each with its message. Today's show the exact time
  - Shows 5, scrolls, has Load more
- A dot on your picture:
  - grey: nothing today
  - orange: commits on this Mac but not on your graph yet (maybe didn't push)
  - green: already on your graph

  Hover it for today's numbers

**Streak reminders**
A macOS notification when today's square on your graph is still empty. Turn it on in Settings, under Streak reminders.
- The first reminder comes about 30 min before your usual last commit of the day (noon until Gitzy learns it), or at a time you set
- More follow until the square is lit, each a bit more urgent. None before 10 AM
- They mention your streak, and unpushed commits if you have any
- Pick a sound: Default, Arcade, Minima, Phantom, Retro or Wave
- Gitzy has to be running. Turn on "Open Gitzy when I log in" in Settings

**Shortcuts**

They work in every app. Change them in Settings.

| Keys | Does |
| --- | --- |
| ⌥⇧[ | Open the current project in Finder |
| ⌥⇧] | Open the current project in Terminal |
| ⌥⇧\ | Open the current project in your IDE |
| ⌥⇧Return | Open or close the Gitzy menu |
| ⌥⇧\` | Open the current project's GitHub repo in the browser |
| L, ;, ' | With the Gitzy menu open, switch to the Projects, Widget or GitHub tab. Change them in Settings, under Menu tab keys |
| ⌥⇧Tab | Open your GitHub profile in the browser (needs a connected token) |
| ⌥⇧(1-10) | Open the GitHub repo of the corresponding project in your list (follows the sort) |

"Current project" is the repo open in Xcode, VS Code or Kiro. It has to be saved in Gitzy.

## Privacy

- It only talks to `api.github.com` (with your token) and GitHub's profile picture server (never with the token)
- The token is one file, `~/Library/Application Support/Gitzy/github-token`. Only your user can read it. It's never logged
- Recent activity asks for the same info as your profile page. For a day with a single commit it also asks for your commit titles in that repo. No code, no file names
- Local recent activity reads this Mac's git logs in your saved projects. Nothing is saved
- Git stuff is read straight from the files. No git process, nothing is written to your repos
- App-Based Widget Visibility only looks at which windows are on screen and where. No titles, no contents, no screen recording permission
- With Accessibility allowed, the widget reads the title and open file path of the focused VS Code or Kiro window, only to match it to your saved projects. Nothing is clicked, typed or saved
- The dot reads this Mac's git logs for today's commits, only in projects that have a GitHub remote
- Streak reminders read this Mac's git logs for the time of your commits (not the messages) to learn your usual time. Nothing is saved except your reminder settings and which reminders were already sent today. Nothing leaves your Mac

## Roadmap
1. [x] Add Kiro for detected IDEs
2. [x] Add notifications
3. [x] Add tab keybinds: after ⌥⇧Return opens the menu, press L, ; or ' to switch tabs
4. [x] Add a shortcut (⌥⇧Tab) that opens your GitHub profile in the browser
5. [x] Notifications: ask for permission and send a macOS notification with a sound
6. [x] Notifications: random Duolingo-style streak messages that get more urgent, and know about your streak and unpushed commits
7. [x] Notifications: learn when you usually make your last contribution of the day
8. [x] Notifications: plan the day's reminders (a bit before your usual time, then more urgent ones, none after the square is lit)
9. [x] Notifications: send the reminders on time, check GitHub again right before sending, and stop once today's square is lit
10. [x] Settings: streak reminders (on/off, how early, fallback time, follow-ups, sound, test button)
11. [x] Settings: launch Gitzy at login, so reminders work without opening it
12. [x] Docs: describe the streak reminders, the privacy side and how to add a custom sound
13. [x] Fix: every reminder shows a banner again (not just the sound), and the test button steps through all kinds of messages
14. [x] Fix: reminder times keep the exact minute you type (6:10 no longer becomes 6:00)
15. [x] Fix: the fallback time is when the first reminder comes (6:10 means 6:10, not 5:40)
16. [x] Settings: remove "First reminder" (always 30 min before yesterday's last commit)
17. [x] Settings: remove "Most per day" (reminders repeat until the square is lit or the day ends)
18. [x] Settings: remove the fallback time (the first reminder is at noon until Gitzy learns your time)
19. [x] Settings: remove "Never earlier than" (no reminder before 10 AM)
20. [x] Settings: remove the explanation text under Streak reminders
21. [x] Settings: repeat times read as hours (1 hr, 1 hr 30 min, 2 hr)
22. [x] Settings: choose what the reminder time is based on (a set time, your commit habits, or both)
23. [x] Settings: "Both" sends a reminder at the set time and at the learned time (not just the earlier one)
24. [x] Fix: the reminder time field can be edited and left (the blue edit box goes away)
25. [x] Fix: the reminder time is a text field you confirm with Enter (the system time field got stuck in edit mode)
26. [x] Fix: the reminder time accepts any minute typed as "7 32", "732" or "7:32"
27. [x] Fix: the reminder time row no longer shows a stray "7:50 PM" next to the box
28. [x] Fix: changing the reminder settings no longer skips reminders (the last sent time is kept, not a count)
29. [x] Settings: the reminder time shows as plain text like the other rows, not a box
30. [x] Settings: the reminder time is the Apple time picker again, and Enter or clicking away finishes editing
31. [x] Settings: the reminder time has no box around it until you click it, like the other rows
32. [x] Settings: the reminder time has no stepper (the up and down arrows)
33. [x] Settings: the reminder time box has room on both sides while editing
34. [x] Settings: the reminder time box has the same gap on the left and the right
35. [x] Settings: the reminder time shows the same hover box as the other menus
36. [x] Settings: the reminder time hover box is as tall as the menu boxes
37. [x] Settings: the reminder time is an hour menu and a minute menu, the same native menus as the other rows
38. [x] Settings: the hour and minute menus open a short scrolling list (2 above and 2 below the current one)
39. [x] Settings: the reminder time is typed with the keyboard again (no menus, no scrolling list)
40. [x] Settings: the reminder time highlights on hover like the other rows
41. [x] Sounds: bundle the six GarageBand reminder sounds as .caf files (Default, Arcade, Low Tech, Muted, Retro, Wave)
42. [x] Settings: pick a sound theme under "Play a sound" (only shown while it is on), with a preview button
43. [x] Docs: replace the custom sound steps with the sound themes
44. [x] Fix: reminders play the chosen sound (Gitzy copies its sounds to ~/Library/Sounds at launch, where macOS can find them)
45. [x] Sounds: rename Muted to Phantom and Low Tech to Minima
46. [x] Docs: simplify the streak reminders section
47. [x] Release: v1.1.0
48. [x] Docs: the download link always points to the latest release
49. [x] Menu bar: use the white G logo as the menu bar icon
50. [x] Widget tab: Return shows or hides the widget
51. [x] Fix: the widget follows switches between VS Code or Kiro windows (through Accessibility)
52. [x] Build: sign with your own team through Local.xcconfig, so permissions survive rebuilds
53. [x] Release: v1.1.1
54. [x] Projects: with "Show the existing window", pressing again while that window is in front opens a new one
55. [x] Release: v1.1.2
56. [x] Fix: the "current project" shortcuts follow switches between VS Code or Kiro windows (through Accessibility)
57. [x] Release: v1.1.3
58. [x] Add a remind me later feature

## Limitations

- **The orange dot can be wrong.** GitHub only counts commits on the default branch (usually `main`) that use an email linked to your GitHub account. A commit on another branch, or with a different email, stays orange even after you push
- **The dot and the graph aren't live.** They update when you open the Gitzy menu, when you press refresh, and on the timer you pick in Settings (15, 30, 60 min or manual only). So after you push, the dot can stay orange until the next update
- **Reminders need Gitzy running.** macOS can't show them when Gitzy is quit, and they are not sent while your Mac sleeps (after waking you get the latest one that was due)
- **Your usual time comes from this Mac.** GitHub's graph only has days, not times, so commits made on another computer are not part of it until you pull them here
- **Only Xcode, VS Code and Kiro.** The widget and the "current project" shortcuts can't see other editors
- **Switching between two Xcode windows isn't followed.** The widget updates when Xcode comes to the front, not when you move between its windows
- **VS Code and Kiro windows are matched by the open file or the folder name in the title.** If you changed `window.title` so it hides the folder name and no file is open, or two saved projects share a folder name, the widget can't tell which project it is

