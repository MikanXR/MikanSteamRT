# MikanSteamRT

The Linux release build host the MikanXR projects share: Valve's steamrt4 SDK image, which is the build environment of Steam Linux Runtime 4.0, run through podman. A binary built here links against the C library and C++ runtime a Steam title runs on, and the same folder checks a release tree inside the runtime's Platform image, which is what a player's machine gives a title.

One pin, `steamrt_build` in the `Dockerfile`, names the runtime build for every project that builds through this folder. Projects that ship together in one Steam package are built against the same pin, so they run inside the one runtime the package's Steam app selects.

## Using it from a project

Add this repository as a submodule at `tools/steamrt`. The scripts find the checkout two folders above themselves, so the path is part of the contract.

```bash
git submodule add https://github.com/MikanXR/MikanSteamRT tools/steamrt
```

The project then says what it needs in `tools/steamrt-project/`:

- `provision.sh` runs once as root while the image is built. It installs the project's build packages over the SDK image. Run time needs do not belong here: what the release tree needs and the Platform image lacks is bundled into the tree by the project's own packaging.

- `config.sh` is sourced by `run.sh` and sets:
	- `STEAMRT_IMAGE_NAME`, the local image's name
	- `STEAMRT_TREES`, a bash array of the checkout's folders the container gets its own copies of
	- `STEAMRT_PODMAN_ARGS`, an optional bash array of further arguments to `podman run`

```bash
STEAMRT_IMAGE_NAME="mikan-steamrt4"
STEAMRT_TREES=(build deps dist)
```

Each folder in `STEAMRT_TREES` lives under `build-steamrt/` on the host and is mounted over the checkout's folder of that name. Nothing inside the container needs a different path, and the host's own build trees are untouched. The container's home folder is kept under `build-steamrt/home`, which is where tools keep their caches between runs. Add `build-steamrt` to the project's `.gitignore`.

## Commands

```bash
tools/steamrt/run.sh <command> [arguments]
```

```bash
tools/steamrt/run.sh bash
```

```bash
MIKAN_STEAMRT_IMAGE=platform tools/steamrt/run.sh tools/steamrt/check_platform.sh [tree]
```

The first use builds the image. The image is tagged by a hash of the `Dockerfile` and the project's `provision.sh`, so an edit to either builds a new one.

`MIKAN_STEAMRT_IMAGE=platform` runs the command in the unmodified Platform image in place of the SDK image. `check_platform.sh` resolves every binary of a release tree there and fails on a library that is not found, or that resolves from the checkout outside the tree. The tree defaults to `dist/Linux64`. NVIDIA's libraries are left out of the check, since they depend on the driver's own libraries, which the runtime takes from the host.

`MIKAN_STEAMRT_PODMAN_ARGS` adds arguments to `podman run` for one invocation, `--memory=8g` on a small machine for one.

## Moving the pin

Edit `steamrt_build` in the `Dockerfile` to a build listed at `registry.gitlab.steamos.cloud/steamrt/steamrt4/sdk`, then move each project's submodule to the new commit. Projects that ship in one package move together.
