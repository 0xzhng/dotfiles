"""Smoke-test a disposable Molten session with multiple completed plot outputs.

Usage: nvim-venv/bin/python test_molten_layout.py SOCKET EDITOR_WINDOW OTHER_WINDOW
Use stable tmux IDs (e.g. @7), not indexes, because renumber-windows is enabled.
Requires pynvim. Does not execute buffer contents or edit files.
"""
import subprocess
import sys
import time

import pynvim

socket, editor_window, other_window = sys.argv[1:]
nvim = pynvim.attach("socket", path=socket)


def select(window):
    subprocess.run(["tmux", "select-window", "-t", window], check=True)
    time.sleep(0.8)


def images():
    return nvim.exec_lua("""
        local out = {}
        for _, image in ipairs(require('image').get_images()) do
          if image.is_rendered then
            local position = vim.api.nvim_buf_get_extmark_by_id(
              image.buffer, vim.api.nvim_get_namespaces()['image.nvim'], image.extmark.id, {})
            out[#out + 1] = { geometry = image.rendered_geometry,
              row = image.geometry.y, padding_row = position[1] }
          end
        end
        return out
    """)


try:
    select(editor_window)
    assert nvim.exec_lua("return require('image').is_enabled()")
    for _ in range(3):
        nvim.command("normal! G0zt")
        nvim.command("MoltenShowOutput")
        time.sleep(0.4)
        visible = sorted(images(), key=lambda image: image["geometry"]["y"])
        assert len(visible) >= 2, "Need at least two visible plots to test spacing"
        assert all(image["row"] == image["padding_row"] for image in visible)
        for first, second in zip(visible, visible[1:]):
            assert first["geometry"]["y"] + first["geometry"]["height"] <= second["geometry"]["y"]
    print("PASS: repeated output rebuilds preserve plot padding and non-overlapping rectangles")
    nvim.exec_lua("""
        vim.g.molten_idle_probe = { writes = 0, clears = 0, renders = 0 }
        local function count(key)
          local counts = vim.g.molten_idle_probe
          counts[key] = counts[key] + 1
          vim.g.molten_idle_probe = counts
        end
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          local buf = vim.api.nvim_win_get_buf(win)
          if vim.bo[buf].filetype == 'molten_output' then
            vim.api.nvim_buf_attach(buf, false, { on_lines = function() count('writes') end })
          end
        end
        local backend = require('image/backends/kitty')
        local clear, render = backend.clear, backend.render
        backend.clear = function(...) count('clears'); return clear(...) end
        backend.render = function(...) count('renders'); return render(...) end
    """)

    def assert_idle():
        time.sleep(0.8)  # Let scheduled rendering settle before measuring.
        nvim.vars["molten_idle_probe"] = {"writes": 0, "clears": 0, "renders": 0}
        time.sleep(3)
        counts = nvim.vars["molten_idle_probe"]
        assert counts == {"writes": 0, "clears": 0, "renders": 0}, counts

    assert_idle()
    main_window = nvim.current.window
    output_window = next(win for win in nvim.windows if win.buffer.options["filetype"] == "molten_output")
    nvim.current.window = output_window
    nvim.command("normal! 12Gzt")
    time.sleep(0.8)
    assert images(), "Scrolling hid every plot"
    assert_idle()
    nvim.current.window = main_window
    nvim.command("normal! G0zt")
    nvim.command("MoltenShowOutput")
    print("PASS: no idle buffer rewrites, image clears or redraws, including after scrolling")
    select(other_window)
    assert not nvim.exec_lua("return require('image').is_enabled()")
    assert images() == []
    nvim.command("MoltenShowOutput")
    time.sleep(0.4)
    assert images() == [], "Background Molten update leaked graphics"
    print("PASS: switching tmux windows clears graphics and prevents background redraw leaks")
finally:
    select(other_window)
