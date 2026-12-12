# SolidCraft in Docker (VNC + MCP)

Runs [SolidCraft](https://solidcraft.io) in a container. You get the desktop app on a VNC desktop and `solidcraft-cli` as an MCP server, so an agent (Claude Code on the host) can build models in the live window while you watch.

## Start

```sh
make up                   # creates .env with your UID/GID if missing, then starts
make vnc                  # opens http://localhost:6080/
```

Edit `.env` to set `VNC_PASSWORD`, the resolution or the version, then `make rebuild`.

### Make targets

`make help` lists them all:

| Target | What it does |
|---|---|
| `up` / `down` / `restart` | Start, stop and remove, restart the container |
| `rebuild` | Rebuild the image and recreate the container (after changing the version or Dockerfile) |
| `logs` | Follow the container logs |
| `status` (`ps`) | Container status, and whether the app's control channel (7878) is up |
| `shell` / `root-shell` | Shell in the container as `cad` / as root |
| `vnc` | Open noVNC in your browser |
| `version` / `gpu` | Installed SolidCraft version / the renderer in use |
| `mcp-test` | Check that the `.mcp.json` server connects to the running app |
| `screenshot` | Save the VNC desktop to `data/screenshot.png` |
| `export` | Rebuild `data/$(DESIGN).json` (or `.sc`) headless and write `data/$(DESIGN).3mf` + `.stl` for printing (`DESIGN=16_A_socket_box`, `FORMATS="3mf stl"`, `QUALITY=fine`, `PARAMS="gland_z=30 clr=0.3"` to override parameters for that export only) |
| `clean` | Remove the container and image (keeps `data/`, `config/`, `state/`) |

| What | Where |
|---|---|
| Browser (noVNC) | http://localhost:6080/ |
| Native VNC client | `localhost:5900` |
| Designs | `./data` ⇄ `/home/cad/designs` |
| App preferences | `./config` ⇄ `/home/cad/.config/solidcraft` |
| App state (recovery, recents, logs) | `./state` ⇄ `/home/cad/.local/share/solidcraft` |

Both ports listen on 127.0.0.1 only. The container user `cad` gets your UID/GID (set `UID`/`GID` in `.env` if they aren't 1000), so the files it writes to `./data` belong to you.

## Agent (MCP)

`.mcp.json` registers a `solidcraft` server for Claude Code sessions started in this folder. Claude Code asks you to approve it the first time. The server runs:

```sh
docker exec -i -u cad -w /home/cad/designs solidcraft \
  solidcraft-cli mcp --connect 127.0.0.1:7878 --allow-path /home/cad/designs
```

It connects to the desktop app's control channel inside the container (`solidcraft --control 7878`), so everything the agent builds shows up in the VNC window. Ask the agent to save under `/home/cad/designs/…` and the files appear in `./data`.

**Headless variant** (no window, deterministic, for batch work): swap `--connect 127.0.0.1:7878` for `--headless`, or add a second entry to `.mcp.json`.

To use it from Claude Code outside this folder:

```sh
claude mcp add -s user solidcraft -- docker exec -i -u cad -w /home/cad/designs solidcraft \
  solidcraft-cli mcp --connect 127.0.0.1:7878 --allow-path /home/cad/designs
```

## CLI

`bin/sc` runs `solidcraft-cli` in the container, with `./data` as its working directory:

```sh
bin/sc --version
bin/sc gpu                                   # renderer in use
bin/sc snapshot cube.sc --out cube.png       # writes ./data/cube.png
```

## GPU

The default is software rendering (Mesa lavapipe/llvmpipe Vulkan), which works on any host. To use the host GPU (AMD/Intel), uncomment the `devices`/`group_add` block in `docker-compose.yml`, set `SOLIDCRAFT_GPU=hardware` in `.env` (and `RENDER_GID` to `getent group render | cut -d: -f3` if needed), then `docker compose up -d`.

## Upgrading

Set `SOLIDCRAFT_VERSION` in `.env` to a release tag (without the `v`), then `docker compose up -d --build`. The build checks the .deb against the release's `SHA256SUMS.txt`. The app's own "Update" button won't persist inside the container. Rebuild instead.
