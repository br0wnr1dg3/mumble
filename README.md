# Mumble

> **macOS only.** Needs macOS 26 or newer and a Mac with Apple silicon. It does not run on Windows, Linux, or iOS.

Press **Fn**, talk, and your words are pasted into whatever app you're using, with the "um"s and slips cleaned up.

Transcription and cleanup use Apple's built-in models on your Mac. There is no account, no API key, and no fee.

| You say | Mumble pastes |
| --- | --- |
| Um, so I think we should, uh, meet on Tuesday, no wait, Wednesday | So I think we should meet on Wednesday |
| Can you send the invoice to Bob? Actually to Sarah? | Can you send the invoice to Sarah? |

## What you need

- A Mac with Apple silicon (M1 or newer)
- macOS 26 or newer. Only tested on macOS 27.2.
- Apple Intelligence turned on. Without it, Mumble only removes simple fillers like "um."
- [Xcode](https://developer.apple.com/xcode/) 26 or newer, opened once to finish its setup
- A microphone. The Mac Studio and Mac mini don't have one built in.

## Install

There is no ready-made download. You build it on your Mac:

```sh
git clone https://github.com/br0wnr1dg3/mumble.git
cd mumble
./build.sh
open /Applications/Mumble.app
```

The first launch may download Apple's speech model, so be online for it.

### First-time setup

1. **Microphone:** click **Allow** when macOS asks.
2. **Accessibility:** in System Settings → Privacy & Security → Accessibility, turn on **Mumble**. It needs this to notice the Fn key and paste for you.
3. **Fn key:** in System Settings → Keyboard, set "Press 🌐 key to" to **Do Nothing**.

## Use

Click into a text box, then:

- **Tap Fn** to start, and tap again to stop and paste.
- **Or hold Fn** while you talk, then let go.
- **Press Esc** to cancel.

Recordings stop after 10 minutes and paste what you said.

Click the mic icon in the menu bar to copy recent dictations, add names it should spell correctly, turn cleanup off, or open Mumble at login.

## Privacy

- Mumble's own code makes no calls to online services, apart from asking macOS to download Apple's speech model.
- Audio isn't saved. Your last 10 dictations stay in memory until you quit.
- It sees key presses so it can notice Fn and Esc. It doesn't record what you type.
- To paste, it briefly puts your text on the clipboard, then restores what was there.

## Limits

- **Cleanup can change your meaning.** In testing, "I told Mike no wait times were promised" became "I told Mike times were promised." Reread anything important.
- It uses your Mac's language if Apple's speech model supports it, or US English if not. Cleanup was only tested in English.

## Fix problems

**Fn does nothing, or it hears nothing, after a rebuild or update:** macOS is holding permissions for the old build. Quit Mumble, run this, then allow both permissions again:

```sh
tccutil reset Accessibility local.mumble.app
tccutil reset Microphone local.mumble.app
open /Applications/Mumble.app
```

**"No microphone connected":** plug one in and choose it in System Settings → Sound → Input.

**Anything else:** click the menu bar icon and look for a line marked ⚠️.

## Update

Quit Mumble, then:

```sh
git pull
./build.sh
```

Then reset the permissions as shown above.

## Uninstall

1. If you turned on "Open at login," turn it off in the menu.
2. Quit Mumble and delete it from Applications.
3. Run the two `tccutil` lines above, and delete `~/Library/Application Support/Mumble`.

## Develop

```sh
swift test
APP=/tmp/Mumble.app ./build.sh   # build without replacing your installed copy
/tmp/Mumble.app/Contents/MacOS/Mumble --file recording.wav
```

## License

[MIT](LICENSE)
