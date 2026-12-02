return {
  -- release <leader>gd from LazyVim's default snacks_picker extra
  { "folke/snacks.nvim", keys = { { "<leader>gd", false } } },
  {
    "esmuellert/codediff.nvim",
    cmd = "CodeDiff",
    keys = {
      { "<leader>gd", "<cmd>CodeDiff<cr>", desc = "Diff Explorer (working tree)" },
      { "<leader>gf", "<cmd>CodeDiff history %<cr>", desc = "Git Current File History (CodeDiff)" },
    },
    opts = {
      explorer = {
        auto_open_on_cursor = true, -- open the diff for the file under cursor as you move with j/k, no <CR> needed
        focus_on_select = true, -- jump into the modified (editable) pane after selecting a file
      },
      keymaps = {
        view = {
          toggle_explorer = "<leader>e", -- match LazyVim's explorer toggle (frees <leader>b, drops focus_explorer)
          next_hunk = "<C-n>", -- easier than ]c on German keyboards (AltGr+8, c)
          prev_hunk = "<C-p>",
        },
      },
    },
    config = function(_, opts)
      require("codediff").setup(opts)

      -- "right only" view: squash the original (old) pane to a sliver so the
      -- modified pane fills the screen but keeps its side-by-side highlights.
      -- (closing the original window would make codediff tear down the diff)
      local layout = require("codediff.ui.layout")
      local lifecycle = require("codediff.ui.lifecycle")
      local right_only = false
      local arrange = layout.arrange
      layout.arrange = function(tabpage)
        arrange(tabpage)
        if not right_only then
          return
        end
        local s = lifecycle.get_session(tabpage)
        if not s or s.layout == "inline" or s.single_pane then
          return
        end
        local o, m = s.original_win, s.modified_win
        if o and m and o ~= m and vim.api.nvim_win_is_valid(o) and vim.api.nvim_win_is_valid(m) then
          if vim.api.nvim_get_current_win() == o then
            vim.api.nvim_set_current_win(m)
          end
          vim.api.nvim_win_set_width(o, 1)
        end
      end
      -- in right-only mode, skip over the squashed original pane:
      -- coming from the modified pane -> continue to the explorer, otherwise -> modified pane
      vim.api.nvim_create_autocmd("WinEnter", {
        callback = function()
          if not right_only then
            return
          end
          local tab = vim.api.nvim_get_current_tabpage()
          local s = lifecycle.get_session(tab)
          if not s or s.layout == "inline" or s.single_pane or vim.api.nvim_get_current_win() ~= s.original_win then
            return
          end
          local prev = vim.fn.win_getid(vim.fn.winnr("#"))
          local panel = s.explorer
          local panel_win = panel and not panel.is_hidden and panel.winid
          local target = s.modified_win
          if prev == s.modified_win and panel_win and vim.api.nvim_win_is_valid(panel_win) then
            target = panel_win
          end
          vim.schedule(function()
            if vim.api.nvim_win_is_valid(target) then
              vim.api.nvim_set_current_win(target)
            end
            layout.arrange(tab) -- undo the 'winwidth' grow from the brief focus
          end)
        end,
      })
      local function toggle_right_only()
        right_only = not right_only
        layout.arrange(vim.api.nvim_get_current_tabpage())
      end

      -- disable smooth scrolling in codediff buffers
      local touched = {}
      local function in_codediff_tab()
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          local name = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))
          if vim.fn.fnamemodify(name, ":t"):match("^CodeDiff ") then
            return true
          end
        end
        return false
      end
      vim.api.nvim_create_autocmd("BufWinEnter", {
        callback = function(args)
          vim.schedule(function()
            if vim.api.nvim_buf_is_valid(args.buf) and in_codediff_tab() then
              vim.b[args.buf].snacks_scroll = false
              touched[args.buf] = true
              vim.keymap.set("n", "T", toggle_right_only, { buffer = args.buf, desc = "CodeDiff: toggle new-file-only view" })
            end
          end)
        end,
      })
      vim.api.nvim_create_autocmd("User", {
        pattern = "CodeDiffClose",
        callback = function()
          for buf in pairs(touched) do
            if vim.api.nvim_buf_is_valid(buf) then
              vim.b[buf].snacks_scroll = nil
              pcall(vim.keymap.del, "n", "T", { buffer = buf })
            end
          end
          touched = {}
        end,
      })
    end,
  },
}
