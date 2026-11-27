return {
  {
    'GCBallesteros/jupytext.nvim',
    lazy = false,
    opts = { style = 'percent' },
  },
  {
    'benlubas/molten-nvim',
    -- Remote-plugin discovery must see Molten during startup and manifest rebuilds.
    lazy = false,
    version = '^1.0.0', -- use version <2.0.0 to avoid breaking changes
    build = ':UpdateRemotePlugins',
    dependencies = {
      {
        '3rd/image.nvim',
        commit = '365e2ace0f619164ae6fd2f6f1d2807775dd6849',
        -- Fix floating-window plot spacing and padding shifted by output rebuilds.
        build = function(plugin)
          local patch = vim.fn.stdpath('config') .. '/patches/image.nvim-molten-layout.patch'
          vim.fn.system({ 'git', '-C', plugin.dir, 'apply', '--reverse', '--check', patch })
          if vim.v.shell_error == 0 then
            return
          end
          local result = vim.fn.system({ 'git', '-C', plugin.dir, 'apply', patch })
          if vim.v.shell_error ~= 0 then
            error('image.nvim layout patch failed: ' .. result)
          end
        end,
        config = function(_, opts)
          local image = require('image')
          image.setup(opts)
          -- Kitty graphics bypass tmux's screen, so stop rendering when unfocused.
          local group = vim.api.nvim_create_augroup('MoltenImageFocus', { clear = true })
          vim.api.nvim_create_autocmd('FocusLost', { group = group, callback = image.disable })
          vim.api.nvim_create_autocmd('FocusGained', { group = group, callback = image.enable })
          if vim.env.TMUX and vim.env.TMUX_PANE then
            -- Some tmux/TUI combinations omit focus events on window switches.
            image.disable()
            local timer = assert(vim.uv.new_timer())
            local pending, closed = false, false
            timer:start(0, 300, vim.schedule_wrap(function()
              if pending or closed then return end
              pending = true
              vim.system({
                'tmux', 'display-message', '-p', '-t', vim.env.TMUX_PANE,
                '#{window_active}:#{pane_active}:#{pane_in_mode}',
              }, { text = true }, vim.schedule_wrap(function(result)
                pending = false
                if closed then return end
                local visible = result.code == 0 and vim.trim(result.stdout or '') == '1:1:0'
                if visible ~= image.is_enabled() then
                  if visible then image.enable() else image.disable() end
                end
              end))
            end))
            vim.api.nvim_create_autocmd('VimLeavePre', {
              group = group,
              once = true,
              callback = function()
                closed = true
                timer:stop()
                timer:close()
                image.disable()
              end,
            })
          end
        end,
        opts = {
          backend = 'kitty',
          processor = 'magick_cli',
          integrations = {
            markdown = { enabled = false },
            neorg = { enabled = false },
            asciidoc = { enabled = false },
            syslang = { enabled = false },
            typst = { enabled = false },
            html = { enabled = false },
            css = { enabled = false },
          },
          max_width = 100,
          max_height = 24,
          max_height_window_percentage = 60,
          tmux_show_only_in_active_window = true,
        },
      },
    },
    init = function()
      vim.g.molten_image_provider = 'image.nvim'
      vim.g.molten_output_win_max_height = 30
      vim.g.molten_output_virt_lines = true
      -- The execution-time clock rebuilds completed output every tick, flashing plots.
      vim.g.molten_output_show_exec_time = false
    end,
    keys = {
      {
        '<leader>mi',
        ':MoltenInit python3<CR>',
        desc = 'Molten: init python kernel',
      },
      {
        '<leader>mm',
        ':MoltenEvaluateOperator<CR>',
        mode = 'n',
        desc = 'Molten: run motion',
      },
      {
        '<leader>mv',
        ':<C-U>MoltenEvaluateVisual<CR>',
        mode = 'v',
        desc = 'Molten: run selection',
      },
      {
        '<leader>mo',
        ':MoltenEnterOutput<CR>',
        desc = 'Molten: enter output window',
      },
      {
        '<leader>mI',
        ':MoltenImportOutput<CR>',
        desc = 'Molten: import notebook outputs',
      },
      {
        '<leader>me',
        ':MoltenExportOutput!<CR>',
        desc = 'Molten: export outputs (save notebook first)',
      },
      {
        '<leader>mx',
        ':MoltenInterrupt<CR>',
        desc = 'Molten: interrupt kernel',
      },
    },
  },
}
