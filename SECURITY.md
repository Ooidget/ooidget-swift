# Security

## Reporting a vulnerability

Please report one privately, not in a public issue: use GitHub's
["Report a vulnerability"](https://github.com/Ooidget/ooidget-swift/security/advisories/new) on this repository.
Say what you found, how to reproduce it, and the version or commit. You will get an answer within a week, and a fix
or a reasoned "not a vulnerability" as soon as one is ready; credit is given if you want it.

## What is in scope

- `OoidgetSecurity` (the `Security` adapter): it keeps generic passwords in the desktop's secret service through
  libsecret. A call that says success without the service showing the change, a secret written to disk or to standard
  error, or a query that reaches another item than the one named is a vulnerability.
- The host patches in `host/patches`, which read bytes an app gives the host (draw lists) and JSON (driven input):
  anything that lets such input crash, hang or corrupt the host.
- `tools/pack.mjs` and `build.sh` reading an app's files.

Not in scope: a locked or absent keyring behaving as the desktop makes it behave, and the Apple-named adapters being
unlike Apple's frameworks (that is a bug, not a vulnerability).

## Supported versions

Only the latest release and the main branch.
