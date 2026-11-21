# Tern Look Fixes

A [Tern](https://stencil.so/tern) plugin that fixes how Tern looks:

- **OMP layout** (`omp-layout.css`): expands OMP transcripts from Tern's centered Reader, Spine, or Console measure to the full pane width, and adds `36px` between the transcript tail and Tern's sticky composer. Affects only `data-surface="omp.session"` regions.
- **Square corners** (`square-corners.css`): removes rounded corners everywhere: tabs, cards, composer, popups, buttons. Round indicators such as status dots become small squares.
- **Tab bar** (`tab-bar.css`): larger tab titles, for use with a smaller `ui_font_size` in Tern's `settings.json`.
- **Folded tool calls and thoughts** (`collapse.css`): folded tool calls show only their head line instead of a clipped output preview; running tool calls (including edit/write diffs while they stream) and the live "Thinking…" block show only their head too. Clicking a finished tool call's head still expands it.
- **Spacing** (`spacing.css`): room below omp's footer lines (copy · time · tokens · cost under an answer; copy · rewind · time under your message) so what follows doesn't sit against them.
- **Background image** (`window.luau`): a picture behind every pane, under a dark layer that keeps text readable. Set it from the palette:
  - **Background image: choose…** asks for the path to a JPEG or PNG.
  - **Background image: darker / lighter** changes the dark layer in 5% steps (default 80%, from 30% to 95%).
  - **Background image: off** removes it.

  Tern's CSS doesn't load `file:` URLs, so the plugin embeds the picture in a stylesheet. It first scales it to at most 2560 px wide with PowerShell (Windows only) and caches that copy in `%LOCALAPPDATA%\Tern\tern-look-fixes\background.jpg`. The path and darkness are kept in the plugin's key/value store. The dark layer uses the `dark-github` theme's background color (`OVERLAY_RGB` in `window.luau`).

It supersedes [tern-omp-layout-fixes](https://github.com/0xGREG/tern-omp-layout-fixes); `omp-layout.css` is that plugin's stylesheet unchanged. Don't run both.

## Install

Link the checkout so edits reload in place:

```powershell
tern plugin link C:\path\to\tern-look-fixes
tern plugin list
```

Or copy it into Tern's plugins directory:

```powershell
tern plugin install C:\path\to\tern-look-fixes
```

If a window has not repainted, run `tern plugin reload`.

## Remove

```powershell
tern plugin unlink tern-look-fixes   # linked
tern plugin remove tern-look-fixes   # installed
```

## License

[MIT](LICENSE)
