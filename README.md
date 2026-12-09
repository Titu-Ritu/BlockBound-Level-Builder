# BlockBound Level Builder

A companion Roblox experience for designing levels for [BlockBound](../BlockBound). Players paint levels on a grid and publish them straight into the game. It's built with Luau, in about 1,450 lines.

[![Watch the BlockBound Level Builder demo](https://img.youtube.com/vi/yAkZPcfGiSk/maxresdefault.jpg)](https://www.youtube.com/watch?v=yAkZPcfGiSk)

*Click the image to watch the demo on YouTube.*

## Features

- **Grid editor:** brush, box and eraser tools, with panning and zooming. Left-drag paints, right-drag erases and middle-drag pans.
- **Full editing workflow:** undo and redo (Ctrl+Z / Ctrl+Y), save with Ctrl+S, and keyboard navigation (WASD or the arrow keys, plus +/− to zoom)
- **One block format shared with the game:** every palette entry (steel, ice, lasers, gems, coins and so on) is a cell type from BlockBound's level builder, so a saved level is exactly the grid the game already knows how to build
- **Publishing through DataStores:** levels are saved to the experience's DataStore with an index and per-level records (size, gems required, par time). Switching a level to "In game" makes BlockBound load it at runtime.
- **Consistent UI:** uses the same shared UI and style modules as BlockBound

## Architecture

| Area | Location |
|---|---|
| Editor (client) | `StarterPlayer/StarterPlayerScripts/LevelEditorClient.client.luau` |
| Saving and publishing (server) | `ServerScriptService/LevelEditorServer.server.luau` |
| Block palette | `ReplicatedStorage/Editor/Palette.luau` |
| Shared UI and style | `ReplicatedStorage/Goober/` |

## Repository Structure

The `src/` folder mirrors the game's Explorer hierarchy in Roblox Studio. File suffixes show where each script runs:

| Suffix | Roblox class | Runs on |
|---|---|---|
| `.server.luau` | Script | Server |
| `.client.luau` | LocalScript | Each player's client |
| `.luau` | ModuleScript | Wherever it is required |

When a folder has the same name as a script (for example `Renderer25D/` next to `Renderer25D.client.luau`), it holds that script's child modules.

**Technologies:** Luau, Roblox Studio, DataStoreService
