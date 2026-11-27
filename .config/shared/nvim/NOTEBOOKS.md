# Jupyter notebooks in Neovim

Open an existing notebook with `nvim notebook.ipynb`. Jupytext presents it as
Python `# %%` cells (Markdown cells are comments), not raw JSON. It converts
back to `.ipynb` on `:w`, preserving existing outputs for unchanged cells.

Leader is Space in LazyVim:

- `<leader>mi`: start the Python kernel; wait for the kernel-ready notification.
- Select code inside a cell, then `<leader>mv`: execute that selection.
- `<leader>mm` followed by a motion: execute a range (e.g. `ip` for a paragraph).
- `<leader>mo`: enter the output window.
- `<leader>mI`: import existing notebook outputs after starting the kernel.
- `:w`, then `<leader>me`: save code, then export the current Molten outputs.
- `<leader>mx`: interrupt execution.

Only execute notebooks you trust. Outputs are not automatically exported: save
and export explicitly. Molten's output matching is experimental; keep backups,
especially with duplicate code cells. Reopen Neovim if kernel teardown/reinit
reports a non-main-thread error.

## Plots in Ghostty / tmux

Matplotlib plots display through `image.nvim` (Kitty graphics + ImageMagick CLI).
Run setup and model cells before plotting cells. Use uppercase `V` to select
whole lines; lowercase `v` can accidentally execute a partial last line.
If the output is below the screen, move to the last executed line, press `0zt`,
then `<leader>mo`. Scroll inside the output window to see later figures.
The elapsed execution-time display is disabled: Molten otherwise rebuilds even
completed output every 500 ms, causing plot flicker. Kernel output still updates
when results arrive.

Images are disabled outside the active tmux pane, including copy mode. Focus
hooks clear them immediately when available; a 300 ms visibility check covers
missing focus events and prevents background kernel updates leaking into Pi.

`image.nvim` is pinned while `patches/image.nvim-molten-layout.patch` fixes two
upstream compatibility issues: floating-window coordinates must include virtual
padding, and cached padding anchors must be revalidated after Molten rebuilds
its output buffer. The plugin build hook reapplies this patch idempotently.
Remove the patch/pin when these fixes are available upstream.

`tests/test_molten_layout.py` checks repeated output rebuilds, plot rectangle
separation, zero idle redraws before/after scrolling, and cleanup/background-redraw
behavior across real tmux windows.
Run it with the Neovim Python environment and a disposable editor socket, plus
stable editor/other tmux window IDs (not indexes; window renumbering is enabled).

Jupytext uses a same-name `.py` companion while editing. Avoid opening a notebook
beside an unrelated same-name Python file; the plugin reuses an existing companion.

## Python environment

`lua/config/options.lua` points the Python provider at
`~/.local/share/nvim-venv/bin/python` and prepends its bin directory to Neovim's
PATH. This environment includes pynvim, jupyter-client, ipykernel, nbformat and
jupytext, NumPy, Matplotlib, scikit-learn and Pillow. Additional notebook libraries must be installed into this environment
(or use another registered Jupyter kernel).

To rebuild on this Mac:

```sh
uv venv --python 3.12 ~/.local/share/nvim-venv
uv pip install --python ~/.local/share/nvim-venv/bin/python \
  pynvim jupyter-client ipykernel nbformat jupytext numpy matplotlib scikit-learn pillow
brew install imagemagick
~/.local/share/nvim-venv/bin/python -m ipykernel install \
  --prefix ~/.local/share/nvim-venv --name python3 --display-name 'Python 3 (Neovim)'
~/.local/share/nvim-venv/bin/python -c \
  'from pathlib import Path; from jupyter_core.paths import jupyter_runtime_dir; Path(jupyter_runtime_dir()).mkdir(parents=True, exist_ok=True, mode=0o700)'
```

In Neovim, run `:Lazy load molten-nvim`, then `:UpdateRemotePlugins` and
restart Neovim. Integration test and setup logs for this installation are in
`~/.local/state/nvim-notebooks/`; the test uses only a disposable synthetic notebook.
