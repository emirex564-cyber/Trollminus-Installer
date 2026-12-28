# Trollminus Installer

A rootless Dopamine-based jailbreak build for iPhone 11 / iOS 27.2.1 (24B156), using the Terminus profile from [EliasGabr/Dopamine-iPhone11](https://github.com/EliasGabr/Dopamine-iPhone11).

Trollminus intentionally does not install Sileo or Zebra. Its app manager can install an IPA into:

`/var/jb/Applications`

and register it with rootless `uicache`. Installed apps can be removed from the same UI by bundle identifier.

## Build

Push to `main` or run **Build Trollminus Installer** manually in GitHub Actions. The resulting artifact is:

`Trollminus-Installer-iPhone11-27.2.1`

The workflow compiles the upstream source in CI and applies the files in `Overlay/`.

## Scope

This is jailbreak-persistent app management: applications remain available while the Dopamine/Trollminus environment is active. It is not the historical TrollStore CoreTrust permasigning bug and does not make iOS 27 accept arbitrary signatures after a reboot without rejailbreaking.
