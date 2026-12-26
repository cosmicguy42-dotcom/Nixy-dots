[global]
    frame_color = "{{colors.outline_variant.default.hex}}"
    separator_color = frame
    highlight = "{{colors.primary.default.hex}}"

[urgency_low]
    background = "{{colors.background.default.hex}}"
    foreground = "{{colors.on_surface_variant.default.hex}}"
    frame_color = "{{colors.outline_variant.default.hex}}"
    highlight = "{{colors.primary.default.hex}}"
    timeout = 4

[urgency_normal]
    background = "{{colors.background.default.hex}}"
    foreground = "{{colors.on_surface.default.hex}}"
    frame_color = "{{colors.primary.default.hex}}"
    highlight = "{{colors.primary.default.hex}}"
    timeout = 6

[urgency_critical]
    background = "{{colors.surface_container.default.hex}}"
    foreground = "{{colors.on_surface.default.hex}}"
    frame_color = "{{colors.error.default.hex}}"
    highlight = "{{colors.error.default.hex}}"
    timeout = 0
