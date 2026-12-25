vim.keymap.set("n", "<leader>cf", function()
  require("config.cleanup").run()
end, { desc = "Fix, organize imports, format, and lint" })
