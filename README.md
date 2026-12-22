# Crimson Eye

A bloodshot ASCII eye that lives in a Windows command prompt and follows your mouse around the screen.

![Crimson Eye running in a console window](preview.png)

## Run it

1. Download [`crimson_eye.bat`](crimson_eye.bat) (use the download icon at the top right of the file page).
2. Double-click it.
3. Wait a few seconds on "Waking up...", then move your mouse.

Press **Q** or **Esc** to close it.

It's made for Windows 10 and 11. There's nothing to install, because it only uses PowerShell and .NET, which come with Windows.

Windows may warn you about an unknown publisher, as it does for most downloaded scripts. The whole thing is one plain text file, so you can open it in Notepad and read it before running it.

## What it does

- Follows your mouse across the whole screen, not just inside the window
- Blinks every few seconds, and the pupil slowly breathes
- Glitches out for about a second every 20 seconds or so
- Redraws to fit when you resize the window

![The eye mid-glitch, with rows torn sideways](glitch.png)

## How it works

The top of the `.bat` is a small launcher. It opens a classic console window, then has PowerShell compile the C# code in the rest of the file and run it.

The C# works out how bright and how red each character cell should be, picks a matching character, and sends only the part of the window that changed. It draws up to 20 times a second while the eye is moving and about 3 times a second when it is still, to stay light on the PC. There are no image files or stored frames, so the eye is all maths.

## Change it

Open `crimson_eye.bat` in Notepad and look for these:

| To change | Edit |
| --- | --- |
| Colours | `Palette` (values are blue, green, red, not the usual red, green, blue) |
| Characters used | `Glyphs`, from darkest to brightest |
| Eye shape | `Upper` and `Lower`, the two eyelid curves |
| Pupil size | `0.34` in the `Render(...)` call inside `Run` |
| Blink timing | `blinkAt` inside `Run` |
| Glitch timing | `glitchAt` inside `Run` (the first `20`, then `18` plus up to `4` seconds) |

## If something's off

- **It's laggy:** press Q, make sure only one eye is open, and lower both `52`s inside `Setup` (try `40`) for fewer, bigger characters.
- **An error about language mode, or a "blocked by your administrator" message:** the PC is locked down, which is common on school and work machines. Run it on your own.
- **Wrong colours:** they were checked in Wine (a Windows stand-in), not on every version of Windows. Open an issue with a screenshot.

Inspired by an ASCII eye clip on TikTok.
