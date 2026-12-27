# Rex Cheatsheets

Browse prompts, Markdown files and skill references in one floating [Rex](https://www.superlogical.com/rex) picker. You start with **Prompts** and **Skills**. **Docs** appears when you add a Markdown file. Each tab remembers its search and selection until you close the picker.

[Install Rex Cheatsheets](#install) · [Copy a setup prompt](#prompts-for-your-assistant) · [Try the picker](#try-it)

## Watch the walkthrough

One click on Pay produced two receipts. Did checkout save two orders or send one email twice? Follow the investigation, save a prompt to trace a retry and add a **Playbooks** tab for the regression test.

[**Watch the video (1:10, MP4)**](docs/demo/walkthrough.mp4?raw=true) · [English captions](docs/demo/walkthrough.vtt) · [Try the examples (ZIP)](docs/demo/rex-cheatsheets-demo.zip?raw=true)

[![Rex Cheatsheets showing prompts grouped by Investigate, Implement and Review, with a preview of Trace a request](docs/demo/prompts.png)](docs/demo/walkthrough.mp4?raw=true)

<details>
<summary>Follow along in screenshots</summary>

The demo uses fictional prompts, skill cards and Markdown files from the ZIP. Keep your existing files and copy only the entries you want.

**0:07 · Find a debugging checklist**

Press **Tab** to switch to Docs and **Enter** to read the checklist.

![Debugging checklist with steps to describe the failure, ask for evidence and verify the fix](docs/demo/docs.png)

Press **Esc** to return to the list, then **Tab** to browse Skills.

![Trace a retry skill card suggesting a comparison of the two requests](docs/demo/skills.png)

**0:19 · Save a prompt**

Back in Prompts, press **n**. Use **Enter** to move between fields. In the prompt body, press **Enter** between lines and **Ctrl+D** to save.

```text
We saved the order, but the client timed out.
Trace a retry with the same request ID.
What stops a second insert? Show me the code.
```

![New prompt asking whether a retry after a timeout can create a second order](docs/demo/editor.png)

Press **/**, type `retry` and press **Enter** to keep the filter. If your original pane supports bracketed paste, press **Enter** again to paste all three lines. Otherwise, press **c** to copy the prompt.

![Search results showing only the saved Trace a retry prompt](docs/demo/search.png)

**0:42 · Add a tab**

[Configure your tabs](#configure-tabs) and include **Playbooks**. Run `rex config check`, save any open drafts and run `rex config reload`.

![Lua configuration with a fourth tab named Playbooks pointing to a Markdown folder](docs/demo/config.png)

**0:55 · Add the first playbook**

Save `retries.md` in `~/.config/rex/cheatsheets/playbooks/`. The tab stays hidden until the folder contains a Markdown file.

![Markdown source for a checklist that simulates a timeout and retries the same order](docs/demo/source.png)

Reopen the picker. With all four example tabs visible, press **4** and then **Enter** to read the checklist.

![Playbooks tab displaying the retry checklist and its check that only one order exists](docs/demo/playbooks.png)

</details>

## Install

Install on the machine that runs the Rex server. Use a version of Rex that supports Lua block plugins. The [CI workflow](.github/workflows/ci.yml) checks file operations with Rex 1.1.0-preview.4 on Linux, macOS, Windows and FreeBSD. The interactive picker tests run on Linux.

For an existing checkout, see [Existing installations](#existing-installations). If you set `REX_CONFIG`, edit that file and put `plugins/` beside it. Personal files still live under the Rex configuration directory.

### Linux, macOS and FreeBSD

For a fresh install, use the following command. If you set `XDG_CONFIG_HOME`, replace `~/.config` with that directory.

```sh
git clone --depth 1 https://github.com/dcsg/rex-cheatsheets.git ~/.config/rex/plugins/cheatsheets
```

Edit `~/.config/rex/init.lua`.

### Windows

Use the current branch for Windows support. The v1.0.0 tag assumes Unix paths. Run this command in PowerShell.

```powershell
git clone --depth 1 https://github.com/dcsg/rex-cheatsheets.git "$env:APPDATA\rex\plugins\cheatsheets"
```

Edit `%APPDATA%\rex\init.lua`. In the rest of this guide, use `%APPDATA%\rex` wherever you see `~/.config/rex`. In Lua, use forward slashes, for example `local dir = os.getenv("APPDATA") .. "/rex/cheatsheets/"`.

### Load the plugin

Load Cheatsheets once. The sample shortcuts use the Mac Command key. Choose shortcuts for your client or omit the bindings and use `rex do prompts_cheatsheet`.

```lua
require("plugins.cheatsheets")
rex.bind("ctrl+cmd+p", "prompts_cheatsheet")
rex.bind("ctrl+cmd+s", "skills_cheatsheet")
```

Run `rex config check`. If it passes, save open drafts and run `rex config reload`.

### Existing installations

You can keep your existing checkout and loader. If you switch to the new layout, replace the old loader line and keep your key bindings.

The Markdown tab is now called **Docs**. To keep reading your files from `~/.config/rex/guides/`, [configure a custom tab](#configure-tabs) for that folder or copy your files into `~/.config/rex/cheatsheets/docs/`. The plugin leaves the old folder alone.

## Prompts for your assistant

### Install alongside my other plugins

```text
Help me install Rex Cheatsheets from https://github.com/dcsg/rex-cheatsheets
on the machine running my Rex server. Check the server OS and follow the
installation steps at https://github.com/dcsg/rex-cheatsheets#install

Check my active Rex config for an existing installation and shortcut conflicts.
Show me the proposed changes first. Preserve my plugins, bindings and personal files.
After I approve, install it and run rex config check. If it passes, let me save
open drafts before reloading. Show me how to open the picker and undo the install.
```

### Create my first cheatsheet

```text
Help me create prompts for Rex Cheatsheets using the format documented at
https://github.com/dcsg/rex-cheatsheets#add-a-prompt

Ask me to describe a task I repeat and give two examples. Use only what I share.
Draft three reusable prompts for that task. Give each a short name and say
when to use it. Show me the Markdown with a # section, a ## heading per
prompt, a > note, a blank line and the text to paste. Leave out secrets.
Find the source of my Rex Cheatsheets Prompts tab and show me the path.
After I approve, add the entries without replacing or duplicating existing
ones. Skip Git sync. Show me how to find and preview a prompt in Rex.
```

## Try it

1. With the example bindings and prompts, press **Ctrl+Cmd+P**, then **j** to select **Trace a request**.
2. Press **/**, type `request` and press **Enter** to keep the filter. Press **Esc** to clear it.
3. Press **Tab** to browse the next tab. Press **Shift+Tab** to return to your prompt.
4. Press **Enter** on a prompt to paste its body into the original pane. Review the text before sending it.

| Action | Keys |
| --- | --- |
| Switch tabs | Tab, Shift+Tab, left/right, 1–9 or click a tab |
| Select an item | j/k, up/down, wheel or click |
| Filter | / to search, Enter to keep, Esc to cancel or clear |
| Jump to the first or last item | g or G, Home or End |
| Scroll the preview | Space or b, or wheel over the preview |
| Read a document | Enter to open, j/k for lines, d/u for pages, g/G for top and bottom |
| Copy a prompt or reference name | c |
| Add, edit or delete a prompt | n, e or d. Confirm deletion with y |
| Edit a prompt | Enter advances or adds a line. Up/down moves between lines. Ctrl+D saves. Esc twice discards the draft |
| Go back or close | Esc or q outside the editor |

The shortcuts toggle the picker. While editing, pressing a shortcut leaves the draft open. If the pane lacks bracketed paste, the picker refuses multiline pastes. Use **c** to copy the text instead.

## Your files

Keep personal files outside the plugin checkout. Reopen the picker to see changes you made elsewhere.

| Tab | Default source | Format |
| --- | --- | --- |
| Prompts | `~/.config/rex/cheatsheets/prompts.md` | [Markdown sections and prompts](defaults/prompts.md) |
| Docs | `~/.config/rex/cheatsheets/docs/` | Markdown files |
| Skills | `~/.config/rex/cheatsheets/skills.txt` or the bundled table | [Reference cards](defaults/skills.txt) |

### Add a prompt

On first open, the plugin copies the starter prompts if the default file is missing. Press **n** in Prompts. Enter a section, a name, an optional note and the text to paste. Press **Ctrl+D** to save.

You can also edit `prompts.md` directly. Use `#` for a section and `##` for a prompt. The optional note takes the form `when | result | usage`. Only the body goes to the target pane. Put literal Markdown headings inside a fenced code block.

```markdown
# Review

## Check examples
> Before publishing. | A list of stale examples.

Compare each example with the current interface.
```

### Read your Markdown files

Save a file such as `release.md` in `~/.config/rex/cheatsheets/docs/`. Reopen the picker and select **Docs**. Press **Enter** to read the file and **Esc** to return to the list. You can also run `rex do prompt_guide topic=release` from a Rex pane.

The viewer scans eight directory levels, skips hidden entries and symlinks, and reads up to 64 KiB per document. When no Markdown files remain, the tab disappears the next time you open the picker.

### Customize skill cards

Use `@ ` for a section, `# ` for a group and `name|when|what` for each card. These entries are text references. Selecting one does not run code.

The Rex server environment variables `PROMPTS_FILE` and `SKILLS_FILE` override the default paths and disable the corresponding starter files. Each file has a 256 KiB limit.

## Configure tabs

Replace the `require` line in the installation example with this configuration. Keep the key bindings. This list replaces the default tabs. Give each a unique name. You can have several tabs of the same type.

```lua
local dir = "~/.config/rex/cheatsheets/"

require("plugins.cheatsheets").setup({
  tabs = {
    { name = "Prompts",   type = "prompts",  source = dir .. "prompts.md" },
    { name = "Docs",      type = "markdown", source = dir .. "docs" },
    { name = "Skills",    type = "skills",   source = dir .. "skills.txt" },
    { name = "Playbooks", type = "markdown", source = dir .. "playbooks" },
  },
})
```

This example uses your own `prompts.md` and `skills.txt`. If you use the bundled skill cards, copy [skills.txt](defaults/skills.txt) to the configured path first. Use absolute paths or `~/` for sources. Check and reload Rex after changing tab definitions. To add another playbook, save a Markdown file in the `playbooks` folder and reopen the picker.

## Saving and sync

The editor creates a temporary file beside the prompts file and replaces the original on save. It uses `mktemp` on Unix and Windows PowerShell on Windows. The new file inherits directory permissions on Windows, so keep personal prompts in a private folder. Point the source at the real file to edit a symlinked prompt list. Avoid editing the same file from two places. If the file changed on disk, press **Ctrl+Y** to copy your draft as Markdown before reopening the picker.

Git sync is **off by default**. Only enable it for a trusted checkout with the intended upstream. Set `REX_CHEATSHEETS_SYNC=1` in the Rex server environment. Press **s**, then **y** to commit the prompt file, merge upstream and push the branch. This can publish other local commits too.

## Development

The [workflow](.github/workflows/ci.yml) lists the tools and versions. Each platform runs `rex config check` with a disposable configuration to verify plugin registration, first-run setup, saves, stale edits and nested Markdown files. FreeBSD runs in a VM. The Linux job also runs the full suite. Install the tools on your PATH or in `ci-tools/bin` under the clone's shared Git directory.

1. Run `make hooks` once per clone to install the local push guard.
2. Run `make check` while editing to check the working tree.
3. After committing, run `make ci`. It runs `make check` in a temporary detached checkout of the current commit. It uses a fresh home directory and still runs code on your machine, so use it only with trusted code.
4. Push your branch and open a pull request. Run `make ci` again after amending or rebasing.

The hook rejects direct updates and deletions of `main`. For each other branch or tag you push, it checks that the target commit passed locally. The `ci-passed` file in the shared Git directory records successful commit IDs across worktrees. These checks apply only to clones with the hook installed.

For just the plugin tests, run `sh tests/run.sh` with Rex, Lua and Python 3.11 or newer. Tests use temporary homes and isolated Rex servers.

## License

[MIT](LICENSE).
