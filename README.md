# Rex — `example-rex`

Standalone example app, independently built and released. It was migrated out of the
`holt` monorepo (`apps/rex-port` at holt `286a30230`) into its own repository, like
`studio` and `design-studio`, keeping only the public `opraying/verx` / `verx/effect`
SDK surface.

MoonBit Rex terminal clone: terminal capability, focus handling and native+js UI.

## Build

```bash
# MoonBit (standalone, registry-pinned deps in moon.mod)
# Set MOON_HOME to your local registry, e.g. <path-to-local-registry>/moon-home
: "${MOON_HOME:?set MOON_HOME to <path-to-local-registry>/moon-home}"
export MOON_HOME
moon check --deny-warn --target native
moon build --target native --release
```

Dependencies are the published MoonBit registry packages pinned in `moon.mod` (`opraying/verx`, `verx/effect`, …). No `opraying/holt/*` internal package is imported.

App builds (native shells, Hermes bundles, web) go through the `verx` toolchain
manifest `holt.jsonc` in this repo:

```bash
"${HOLT_ROOT:?set HOLT_ROOT to <path-to-holt>}/toolchain/scripts/verx" build . --platform macos
"${HOLT_ROOT:?set HOLT_ROOT to <path-to-holt>}/toolchain/scripts/verx" build . --platform web
```

(Or any installed `verx` binary: `verx build . --platform macos`.)

## Release

Independent of `holt` releases: bump `version` in ``moon.mod` and in `holt.jsonc`,
then tag `v<version>` in this repository.

## Layout

| Path | Role |
| --- | --- |
| `holt.jsonc` | verx app manifest (`name`/`id`/`entry`/`output`/`platforms`) |
| ``moon.mod` / `moon.pkg` | standalone module/package manifest |
| `main.mbt`/`main.tsx` | entry point |

Targets: {targets}.
