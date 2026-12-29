## pve-nag-buster 
https://github.com/enginefeeder101/pve-nag-buster

See also the [Proxmox Backup Server version](https://github.com/enginefeeder101/pve-nag-buster/tree/pbs)

`pve-nag-buster` is a dpkg hook script that persistently removes the
"No valid subscription" popup from the Proxmox VE 6.x - 9.x web UI (tested
design target: PVE 9.x, Debian 13 trixie). Install it once and you won't see another
license nag until the Proxmox team changes their web-ui code in a way that breaks the patch.

Please support the Proxmox team by [buying a subscription](https://www.proxmox.com/en/proxmox-ve/pricing) if it's within your
means. High quality open source software like Proxmox needs our support!

### News:

v07: fixed a bug where every run after a successful patch reported "nag text
present but pattern did not match" and exited with an error, because the popup
text stays in the file. The patch now leaves a `/* pve-nag-buster */` marker
next to its `false` and the script uses that to see the file is already patched.
A host patched by v06 has no marker, so it keeps showing that warning until
`proxmox-widget-toolkit` is upgraded or reinstalled
(`apt-get install --reinstall proxmox-widget-toolkit`); the hook then patches it again with the marker.

v06: updated for PVE 9 (trixie). The APT repository handling is now opt-in
(`--repos`) and no longer runs by default or from the dpkg hook; pveproxy is
no longer restarted; no `/tmp` flag file. The pattern is based on the current
`Proxmox.Utils.checked_command` code in proxmox-widget-toolkit. Not yet verified on
a real PVE 9 host by the author at the time of writing.

### How does it work?

The hook script patches the "No valid subscription" check in
`/usr/share/javascript/proxmox-widget-toolkit/proxmoxlib.js` (the only place
the popup lives; the mobile UI has none). It matches the
`...data.status.toLowerCase() !== 'active'` comparison, also when it is wrapped
over several lines, and replaces it by `false`. Re-running does nothing once
patched. The pristine file is copied to `proxmoxlib.js.pve-nag-buster.orig`
before patching. If the pattern stops matching, the script says so and leaves the
file alone.

The installer copies the script to `/usr/share/pve-nag-buster.sh`, adds an APT
`DPkg::Post-Invoke` hook (`/etc/apt/apt.conf.d/86pve-nags`) that runs it after
every dpkg run, and runs it once. After the patch, hard-refresh the browser
(Ctrl+F5). Nothing else is changed: no network access at runtime, no service
restart, and **APT sources are not touched** unless you ask for it.

Optional repository handling (`--repos`, off by default): the installer writes
`/etc/apt/sources.list.d/pve-no-subscription.sources` (deb822, signed by
`proxmox-archive-keyring.gpg`, suite = your Debian codename) and the script renames
the enterprise sources (`pve-enterprise` and `ceph`, `.list` or `.sources`, only if they
point at `enterprise.proxmox.com`) to `*.disabled`. If you manage your APT
sources yourself (Ansible etc.), do not use it. There are no external dependencies beyond
the base packages installed with PVE (bash, perl).

### Installation
```sh
wget https://raw.githubusercontent.com/enginefeeder101/pve-nag-buster/master/install.sh

# Always read scripts downloaded from the internet before running them with sudo
sudo bash install.sh

# or ..
chmod +x install.sh && sudo ./install.sh
```

With Git:
```sh
git clone https://github.com/enginefeeder101/pve-nag-buster.git

# Always read scripts downloaded from the internet before running them with sudo
cd pve-nag-buster && sudo ./install.sh
```

Add `--repos` to also create the no-subscription source and disable the enterprise ones:
```sh
sudo ./install.sh --repos
```

### Uninstall:
```sh
sudo ./install.sh --uninstall
# restore the unpatched web UI:
sudo apt-get install --reinstall proxmox-widget-toolkit
```
APT sources are never touched by the uninstaller.

### Notes:

#### Why is there base64 in my peanut-butter?

For convenience the install script also contains a base64 encoded copy of the
hook script, this makes installation possible without access to github or a
full clone of the project directory.

To inspect the base64 encoded script run `./install.sh --emit`; this dumps the
encoded copy to stdout and quits. To install using the stored copy just run
`sudo ./install.sh --offline`, no internet required.

### Thanks to:

- John McLaren for his [blog post](https://www.reddit.com/user/seaqueue) documenting the web gui patch.
- [Marlin Sööse](https://github.com/msoose) for the update for PVE 6.3+
- [foundObjects](https://github.com/foundObjects/pve-nag-buster) for the root of this fork

### Contact:

[Open an issue](https://github.com/enginefeeder101/pve-nag-buster/issues) on GitHub

Please get in touch if you find a way to improve anything, otherwise enjoy!

