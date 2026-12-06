return {
    {
        "neanias/everforest-nvim",
        version = false,
        lazy = false,
        priority = 1000, -- make sure to load this before all the other start plugins
        config = function()
            require("everforest").setup({
                transparent_background_level = 2,
                background = "hard",
                italics = true,
            })
            vim.cmd([[colorscheme everforest]])
        end,
    },
    {
        "folke/trouble.nvim",
        opts = {},
        cmd = "Trouble",
        keys = {
            {
                "<leader>xx",
                "<cmd>Trouble diagnostics toggle<cr>",
                desc = "Diagnostics (Trouble)",
            },
            {
                "<leader>xX",
                "<cmd>Trouble diagnostics toggle filter.buf=0<cr>",
                desc = "Buffer Diagnostics (Trouble)",
            },
            {
                "<leader>cs",
                "<cmd>Trouble symbols toggle focus=false<cr>",
                desc = "Symbols (Trouble)",
            },
            {
                "<leader>cl",
                "<cmd>Trouble lsp toggle focus=false win.position=right<cr>",
                desc = "LSP Definitions / references / ... (Trouble)",
            },
            {
                "<leader>xL",
                "<cmd>Trouble loclist toggle<cr>",
                desc = "Location List (Trouble)",
            },
            {
                "<leader>xQ",
                "<cmd>Trouble qflist toggle<cr>",
                desc = "Quickfix List (Trouble)",
            },
        },
    },
    {
      "folke/snacks.nvim",
      opts = {
        picker = {
          sources = {
              explorer = {
                hidden = true,
              },
            },
          },
      },
    },

    -- override nvim-cmp and add cmp-emoji
    {
        "hrsh7th/nvim-cmp",
        dependencies = { "hrsh7th/cmp-emoji" },
        ---@param opts cmp.ConfigSchema
        opts = function(_, opts)
            table.insert(opts.sources, { name = "emoji" })
        end,
    },
    {
      "ajbucci/ipynb.nvim",
      dependencies = {
        "nvim-treesitter/nvim-treesitter",
        "neovim/nvim-lspconfig",
        "nvim-tree/nvim-web-devicons", -- optional, for language icons
        "folke/snacks.nvim", -- optional, for inline images
      },
      opts = {},
    },

    {
        "nvim-telescope/telescope.nvim",
        keys = {
            -- stylua: ignore
            {
                "<leader>fp",
                function() require("telescope.builtin").find_files({ cwd = require("lazy.core.config").options.root }) end,
                desc = "Find Plugin File",
            },
        },
        opts = {
            defaults = {
                layout_strategy = "horizontal",
                layout_config = { prompt_position = "top" },
                sorting_strategy = "ascending",
                winblend = 0,
            },
        },
    },
    {
        "nvim-treesitter/nvim-treesitter",
        opts = {
            ensure_installed = {
                "bash",
                "json",
                "yaml",
                "toml",
                "make",
                "helm",
                "hcl",
                "rust",
                "sql",
                "terraform",
                "tsv",
                "javascript",
                "typescript",
                "jq",
                "csv",
                "dockerfile",
                "gitcommit",
                "gitignore",
                "gitattributes",
                "lua",
                "markdown",
                "python",
                "regex",
                "html",
                "css",
            },
        },
    }
}
