# Contributing

Thanks for looking. This is the Swift binding of Ooidget's desktop host, with adapters that let source written for
Apple's frameworks run over it. Read [the architecture](https://github.com/Ooidget/ooidget-spec/blob/main/ARCHITECTURE.md)
first for where it sits among the other repositories.

## Set up

The package builds the host from two other checkouts, which sit beside this one:

```
ooidget/
  ooidget-core/
  ooidget-native/
  ooidget-swift/     <- this
```

`OOIDGET_CORE_DIR` and `OOIDGET_NATIVE_DIR` name them elsewhere. Requirements and the libraries the host needs are in
the [README](README.md#requirements). The host is built from the committed `HEAD` of the two checkouts, with the
patches in [`host/patches`](host/patches): what you have not committed there is not in it.

## Build and test

```sh
./test.sh                                                           # everything, headless
env -u WAYLAND_DISPLAY -u DISPLAY OOIDGET_UI_GPU=0 ./test.sh        # the same, certain to open nothing on your screen
./build.sh --name OoidgetSwift --id ooidget-swift swift test --filter OoidgetKitTests   # one target
```

`test.sh` is what CI runs and what a change has to pass: the pack tool's tests (node), `swift format lint --strict`,
the Swift tests, the libsecret test on a private message bus, and the Hello example's four pictures. It opens no window
and never touches your keyring. A test that needs a window or a bus skips itself rather than reaching the desktop.

## Checks every change passes

- **Format:** `swift format -i -r Sources Tests Examples Package.swift`, with the rules of `.swift-format`. `test.sh`
  fails on any finding.
- **Limits:** cyclomatic complexity 15 and 150 lines a function, as `lizard -l swift -C 15 -L 150 Sources Tests`
  counts them. Split a function that goes over; never raise a limit. (`Tests/OoidgetKitTests/KitSampleTypes.swift` is
  generated, below, and is not edited by hand.)
- **Comments say why**, not what. A public type or function says what it is for, which thread it may be used on, and
  what it throws.
- **Tests:** each change comes with a test that fails without it. A bug is first a failing test.
- **No personal data:** no names, addresses, tokens or paths of your machine in code, tests, fixtures or commit
  messages. Test credentials are made up and live in the test.
- **No symlinks** in the tree (a Windows checkout would break them) and no copies of what another repository owns.

## Generated files

`Tests/OoidgetKitTests/KitSampleTypes.swift` is written by `tools/swift-types.mjs` from `Tests/types/src`; `test.sh`
regenerates it and fails if the committed copy differs. Change the generator or its input, run
`node tools/swift-types.mjs Tests/types <out.swift> kit_sample`, and copy the output over.

## The host patches

`host/patches` holds patches to ooidget-native for calls it does not have yet (the draw list, driven input, a window's
bundle replaced), applied in the order of their numbered names by `host/patched.sh` with no fuzz. When one changes:

1. export the two checkouts' `HEAD` to a scratch folder and apply the patches in order;
2. edit there, then regenerate each patch from the difference (`git diff` of a scratch repository does it) so that it
   still applies to the commit named in the README;
3. run `./test.sh`.

A patch is meant to go away: the aim is for each call to land in ooidget-native, and then to delete the patch here.

## Commits and pull requests

- One logical change per commit, a short imperative subject, and a body that says why.
- Say what you ran, and what you could not.
- Keep to what the issue or the change asks for; list anything else you find in the pull request instead of fixing it
  in the same change.

By contributing you agree that your work is licensed under the [MIT licence](LICENSE).
