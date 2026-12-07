# Birdcage

A macOS menu bar app that cages Twitter / `x.com` with one click. Unblocking is quick and humiliating; time back on X is handed out in small, auto-expiring passes.

## Origin

Built from this prompt with [Amp](https://ampcode.com) using Gemini 4 Neon:

> dude, I need a fucking tool that stops me from opening twitter/x.com when I have it activated. I need a button in the menu bar that lets me block it. and then when I unblock it, it needs to make fun of me and it needs to be a fucking unskippable hassle. Like, I dont' want to block it for all eternity, but I need to stop cmd-tabbing to it. I need to focus on what my goals are for the day and get to those and not cmd-tab to twitter everytime I wait for an agent.

## What it does

- **1-click blocking from the menu bar:** Blocks `x.com`, `twitter.com`, and their subdomains (`www`, `mobile`, `api`, `pro`, `tweetdeck`, `syndication`, `abs.twimg.com`, `pbs.twimg.com`) in `/etc/hosts` (IPv4 + IPv6) and flushes the macOS DNS cache.
- **Active browser tab watchdog:** Watches running browsers (Chrome, Brave, Arc, Safari) and immediately redirects any open or newly opened X/Twitter tab to a local focus page (`http://127.0.0.1:48912/blocked`) displaying your goals for the day (with working checkboxes) and a roast.
- **No sneaky exit:** While caged, `Quit` and `⌘Q` are disabled. Even if you force-kill the app, `/etc/hosts` stays blocked and Birdcage resumes in caged mode on relaunch.
- **Optional 1-click root helper:** Installs a tiny hardcoded root script at `/usr/local/libexec/birdcage-hosts` with a narrow `/etc/sudoers.d/birdcage` rule (`block`, `unblock`, `status` only) so locking never asks for your password again.
- **Daily goals & scoreboard:** Track today's goals right in the menu bar popover. They stare back at you on the blocked browser page and in the Walk of Shame.

<p align="center">
  <img src="screenshots/popover-open.png" alt="Birdcage menu bar popover unlocked" width="320" />
  <img src="screenshots/popover-caged.png" alt="Birdcage menu bar popover caged" width="320" />
</p>

![Blocked browser tab focus page](screenshots/blocked-page.png)

## The Walk of Shame

One screen, no mini-games. Unblocking is easy on purpose, because the cage is what does the work: every timed pass slams shut on its own.

Opening **Unblock X (Walk of Shame)** shows how long you lasted, how many times you were caught peeking, a roast, and your unfinished goals for the day. Then you pick how much X you actually need:

| Pass | Behavior |
| --- | --- |
| **1 min** (green) | Auto-relocks after 60 seconds. |
| **5 min** (orange) | Auto-relocks after 5 minutes. |
| **15 min** (red) | Auto-relocks after 15 minutes. |
| **No timer** (small link) | Stays open until you lock it yourself. |

Timed passes show a live countdown in the menu bar and close the cage automatically when they run out — no second walk of shame required. The big green **Never Mind — Back To Work** button is always one click away.

## Build & Install

Requires macOS 14+ and Swift (Command Line Tools are enough — no full Xcode required).

```sh
# Run unit tests
make test

# Build, ad-hoc sign, install to /Applications/Birdcage.app, and launch
make install
```

To remove the app:

```sh
make uninstall
```

If you installed the 1-click helper and want to remove it too:

```sh
sudo /usr/local/libexec/birdcage-hosts unblock
sudo rm -f /usr/local/libexec/birdcage-hosts /etc/sudoers.d/birdcage
```
