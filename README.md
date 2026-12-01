# ssh-clipboard-paste

Paste screenshots and Finder files into an SSH session in iTerm2.

You run a coding agent (Claude Code, Codex) or any other terminal program on a remote machine. You want to show it a screenshot. Cmd-V can't send an image over SSH. This script can.

Copy a screenshot or a few files on your Mac, then press a shortcut in iTerm2. The script uploads them to the remote machine over SSH and types their remote paths at your cursor:

```
/home/you/.cache/ssh-paste/4F1C…-1-screenshot.png
```

It never presses Enter. You finish the prompt and send it yourself.

## How it works

- iTerm2 runs the script as a **coprocess**. Anything a coprocess prints is typed into the session as if you typed it.
- The script reads the clipboard. Copied Finder files win. Otherwise it saves the clipboard image with `pngpaste`.
- Each file streams over `ssh` to `NAME.part`, then is renamed. A program on the server never sees half a file.
- Paths are typed only after every upload succeeds, wrapped in a bracketed paste so the remote shell or agent treats them as pasted text.
- SSH runs with `BatchMode=yes`. A missing key fails fast instead of hanging on a password prompt.

Uploads use your existing SSH config: keys, `ProxyJump`, and `ControlMaster` sharing all apply.

## Requirements

- macOS and [iTerm2](https://iterm2.com).
- [`pngpaste`](https://github.com/jcsalterego/pngpaste) for images: `brew install pngpaste`.
- Key-based SSH login to the server. Check it with `ssh -o BatchMode=yes myserver true`.
- On the server: a POSIX shell, and a home directory path made of letters, digits, `/`, `.`, `_` and `-`.

## Install

```sh
git clone https://github.com/aditya0shah/ssh-clipboard-paste
mkdir -p ~/.local/bin
install -m 755 ssh-clipboard-paste/ssh-clipboard-paste ~/.local/bin/
```

## Set up the shortcut

1. Open **iTerm2 → Settings → Profiles** and pick the profile you use for the server (or make one).
2. Under **Keys → Key Mappings**, add a shortcut such as **⌘⇧V**, and choose the action **Run Coprocess**.
3. For the command, enter (with your home directory and SSH host):

   ```
   /bin/bash /Users/you/.local/bin/ssh-clipboard-paste myserver
   ```

The host is fixed per profile, so use that profile for sessions on that server. If you reach the same account two ways, for example over a VPN and over the LAN, add the second alias as a fallback: `… ssh-clipboard-paste myserver-vpn myserver-lan`.

To upload somewhere other than `~/.cache/ssh-paste`, set a directory relative to the remote home:

```
SSH_PASTE_DIR=uploads/screens /bin/bash /Users/you/.local/bin/ssh-clipboard-paste myserver
```

## Use it

- Screenshot to the clipboard with **⌃⇧⌘4**, or copy an image in any app.
- Or select files in Finder and press **⌘C**.
- Click into the SSH session and press **⌘⇧V**.

Uploaded files stay on the server until you delete them.

## Troubleshooting

Nothing appeared? Read the log:

```sh
tail -n 30 ~/Library/Logs/ssh-clipboard-paste.log
```

Then check that the session uses the profile with the mapping, and that `ssh -o BatchMode=yes myserver true` works. If your server's shell startup files print text, the script rejects the result, because that text would end up in the path. Move such output to stderr, or print it only for interactive shells.

## Test

```sh
tests/run.sh
```

The test replaces `osascript` and `ssh` with stubs and uploads into a temporary directory. No network needed.

## License

MIT
