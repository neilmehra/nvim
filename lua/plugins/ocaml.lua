return {
  {
    "tarides/ocaml.nvim",
    ft = { "ocaml", "ocamlinterface" },
    opts = {
      keymaps = {
        type_enclosing = "<leader>ot",
        type_enclosing_grow = "<Up>",
        type_enclosing_shrink = "<Down>",
        switch_ml_mli = "<leader>os",
        infer = "<leader>oi",
        jump_next_hole = "<leader>on",
        jump_prev_hole = "<leader>op",
        construct = "<leader>oc",
      },
    },
  },
}
