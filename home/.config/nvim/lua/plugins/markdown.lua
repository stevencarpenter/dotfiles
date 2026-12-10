-- markdownlint-cli2 has no --disable flag, and nvim-lint runs it over stdin, so it
-- resolves config only from nvim's CWD downward. Pass the config explicitly.
return {
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = {
      linters = {
        ["markdownlint-cli2"] = {
          prepend_args = { "--config", vim.fn.stdpath("config") .. "/markdownlint.yaml" },
        },
      },
    },
  },
}
