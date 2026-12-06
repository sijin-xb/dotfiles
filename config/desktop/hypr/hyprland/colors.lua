hl.config({
    general = {
        col = {
            -- Note: the dynamic (lua) config setter parses a single color;
            -- multi-stop gradients are only accepted by window rules
            active_border   = "rgba(ffb59eAA)",
            inactive_border = "rgba(241b1833)",
        },
    },
    misc = {
        background_color = "rgba(1a110fFF)",
    },
    -- 阴影：参数对齐 Caelestia（小范围 + 柔和羽化 + 主题色），
    -- 颜色用 inverse_primary，随壁纸主题变化
    decoration = {
        shadow = {
            enabled      = true,
            range        = 15,
            render_power = 4,
            offset       = {0, 0},
            color        = "rgba(80402b1A)",
        },
    },
})

hl.window_rule({
    match        = { pin = 1 },
    border_color = "rgba(ffb59eAA) rgba(ffb59e77)",
})
