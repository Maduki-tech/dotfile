return {
  "folke/snacks.nvim",
  opts = {
    image = {
      enabled = true,
      doc = {
        -- hide the source and show only the rendered image for math and mermaid
        conceal = function(_, type)
          return type == "math" or type == "chart"
        end,
      },
    },
  },
}
