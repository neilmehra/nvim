-- lua/kb/snippets/markdown.lua
-- Generic markdown helpers for the KB (Typst math syntax).

local ls = require("luasnip")
local s = ls.snippet
local t = ls.text_node
local i = ls.insert_node
local fmt = require("luasnip.extras.fmt").fmt

ls.add_snippets("markdown", {
  -- Inline entity ref
  s("er", fmt("<entity/{}>", { i(1) })),

  -- Typst math
  s("dm", fmt("$$\n{}\n$$", { i(1) })),
  s("im", fmt("${}$", { i(1) })),
  s("ra", { t("$arrow.r$") }),
  s("la", { t("$arrow.l$") }),
  s("mt", { t("$arrow.r.bar$") }),
})
