require("tokyonight").setup({
  style = "moon",         -- The theme comes in three styles, `storm`, `moon`, a darker variant `night` and `day`
  light_style = "day",    -- The theme is used when the background is set to light
  terminal_colors = true, -- Configure the colors used when opening a `:terminal` in Neovim
  on_colors = function(colors) end,
  transparent = true,    -- Enable this to disable setting the background color
  on_highlights = function(highlights, colors)
    -- Inline `code` as plain green text (no block bg), like the opencode TUI
    highlights["@markup.raw.markdown_inline"] = { fg = colors.green, bg = "NONE" }
    highlights.RenderMarkdownCodeInline = { fg = colors.green, bg = "NONE" }
    -- List "-" markers in purple instead of orange dots (opencode panel)
    highlights.RenderMarkdownBullet = { fg = colors.magenta }
  end,
})
