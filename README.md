# treesitter-autostart

Minimal Neovim 0.12+ plugin for [`nvim-treesitter`](https://github.com/nvim-treesitter/nvim-treesitter) (`main` branch) that:

- **Autostarts Tree-sitter** immediately when a valid filetype's grammar is present.
- **Autodownloads & autostarts on file mount** when a valid filetype's grammar is missing.
- **Never starts unless a valid filetype is detected** (skips empty filetypes, `terminal`/`prompt`/`quickfix` buffers, `bigfile`, and UI buffers without a Tree-sitter grammar).

> Please note that this plugin was entirely LLM generated. It works, but you might want to know.
> I genuinely just got sick of trying to figure it out myself last year tbh.

## Requirements

- **Neovim >= 0.12**
- [`nvim-treesitter/nvim-treesitter`](https://github.com/nvim-treesitter/nvim-treesitter) (`main` branch)

## Installation (`lazy.nvim`)

GitHub:

```lua
{
  "themosthigh/treesitter-autostart",
  name = "treesitter-autostart",
  lazy = false,
  dependencies = {
    {
      "nvim-treesitter/nvim-treesitter",
      branch = "main",
      lazy = false,
      build = ":TSUpdate",
    },
  },
  opts = {
    enable = true,
    fileType = "all",
    ensure_installed = {},
  },
}
```

## Configuration

```lua
require("treesitter-autostart").setup({
  enable = true,         -- boolean: enable/disable plugin
  fileType = "all",      -- "all" | string[]: e.g. { "lua", "rust", "typescriptreact" }
  ensure_installed = {}, -- string[]: optional grammars to pre-install on setup
})
```
