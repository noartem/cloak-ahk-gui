# cloak-ahk-gui

Fast Windows tray access for [Cloak CLI](https://github.com/jonathangjertsen/cloak) OTP codes.

`cloak-ahk-gui` keeps Cloak as the source of truth for account management while making the frequent part of the workflow, reading and copying OTP codes, quick and keyboard-friendly. Add or edit secrets with the CLI when needed; use the tray popup for day-to-day authentication.

![Preview](./preview.png)

## Highlights

- Instant tray popup for `cloak list`
- Global **Win+Alt+O** shortcut
- Keyboard-first account selection with **Enter** to copy
- Mouse click to copy for quick one-off use
- Automatic refresh on the 30-second TOTP boundary
- Countdown to the next refresh
- Hidden Cloak execution, with no terminal window flashing open
- Clipboard writes marked to stay out of Windows clipboard history
- Small AutoHotkey v2 codebase with no background service

## Requirements

- Windows 10 or Windows 11
- [Cloak CLI](https://github.com/jonathangjertsen/cloak) installed and available in `PATH`
- [AutoHotkey v2](https://www.autohotkey.com/) with the compiler at:

```text
C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe
```

## Installation

Clone the repository, then run:

```powershell
.\install.ps1
```

The installer:

1. Verifies that `cloak` is available in `PATH`
2. Uses Cloak's default account store at `~/.cloak`
3. Compiles `cloak.ahk` to `cloak.exe`
4. Adds `cloak.exe` to Windows Startup

Your account data stays in Cloak's standard location. The installer does not move, rewrite, or delete it.

## Usage

Use Cloak CLI for account setup:

```powershell
cloak add
cloak list
```

Then use the GUI for the common path:

1. Press **Win+Alt+O** or click the tray icon
2. Select an account with the arrow keys
3. Press **Enter** or click the row
4. Paste the copied OTP code where it is needed

The popup closes after copying. Press **Esc** or click outside it to dismiss without copying.

## Uninstallation

```powershell
.\uninstall.ps1
```

This removes the Startup shortcut. It does not uninstall Cloak CLI or delete your `~/.cloak` account data.
