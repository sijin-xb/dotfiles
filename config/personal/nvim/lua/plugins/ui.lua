-- 配色不在这里声明插件：由 matugen 从壁纸生成到
-- ~/.config/nvim/colors/matugen.lua（模板见
-- dot_config/matugen/templates/editors/nvim.lua），走 nvim 原生的
-- :colorscheme 机制，与 kitty / fuzzel / walker / GTK / micro / Kate
-- 共用同一份 M3 色板。
--
-- 切换时机放在 transparent.lua 里（TransparentEnable 之后），
-- 因为 transparent.nvim 是靠 ColorScheme autocmd 重新清背景的：
-- 先 setup 把 autocmd 注册好、再切主题，透明才会被重新应用一遍。
return {
  {
    "snacks.nvim",
    opts = {
      dashboard = {
        sections = {
          -- 一行一个 section：text 数组是同行片段，只有文本内含 \n 才换行
          { text = { { [[██╗  ██╗ ██╗ ██████╗  ██╗ ███████╗]], hl = "SnacksDashboardHeader1" } }, align = "center" },
          { text = { { [[╚██╗██╔╝ ██║ ██╔══██╗ ██║ ██╔════╝]], hl = "SnacksDashboardHeader2" } }, align = "center" },
          { text = { { [[ ╚███╔╝  ██║ ██████╔╝ ██║ █████╗  ]], hl = "SnacksDashboardHeader3" } }, align = "center" },
          { text = { { [[ ██╔██╗  ██║ ██╔══██╗ ██║ ██╔══╝  ]], hl = "SnacksDashboardHeader4" } }, align = "center" },
          { text = { { [[██╔╝ ██╗ ██║ ██████╔╝ ██║ ███████╗]], hl = "SnacksDashboardHeader5" } }, align = "center" },
          { text = { { [[╚═╝  ╚═╝ ╚═╝ ╚═════╝  ╚═╝ ╚══════╝]], hl = "SnacksDashboardHeader6" } }, align = "center" },
          { section = "keys", padding = 1 },
          { section = "startup", padding = 1 },
        },
      },
    },
  },
}
