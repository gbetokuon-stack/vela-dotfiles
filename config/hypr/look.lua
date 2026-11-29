-- Vela "Nocturne Prism" Look & Feel (144Hz Butter-Smooth Fluid Springs + Obsidian Glass)
local c = require("colors")

hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 10,
        border_size = 1,
        col = {
            active_border   = { colors = { c.primary, c.tertiary }, angle = 35 },
            inactive_border = c.outline_variant,
        },
        resize_on_border        = true,
        extend_border_grab_area = 16,
        hover_icon_on_border    = true,
        allow_tearing           = true,
        layout                  = "dwindle",
    },

    render = {
        direct_scanout = 2, -- 0.57: fast path bypasses compositor for fullscreen & borderless games
    },

    xwayland = {
        force_zero_scaling = true,
    },

    decoration = {
        rounding         = 8,
        rounding_power   = 2.6,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,
        dim_inactive     = false,
        dim_modal        = true,
        dim_special      = 0.25,
        dim_strength     = 0.55,

        -- Full-screen finishing shader: soft vignette + micro-grain (Matugen palette untouched)
        screen_shader    = os.getenv("HOME") .. "/.config/hypr/shaders/vela-vignette.frag",

        -- Inner glow tinted by Matugen (new in 0.57). Disabled for games via window rules.
        glow = {
            enabled        = false,
            color          = c.primary,
            color_inactive = c.outline_variant,
            range          = 14,
            render_power   = 3,
        },

        -- Compiz-style springy window deformation (new in 0.57)
        wobble = {
            enabled   = false,
            mesh      = 12,
            stiffness = 200,
            damping   = 14,
            mass      = 1,
            intensity = 0.12,
        },

        -- Ready to toggle from Studio; off by default to protect NVIDIA RTD3 battery life.
        motion_blur = {
            enabled = false,
            samples = 5,
        },

        shadow = {
            enabled      = true,
            range        = 22,
            render_power = 3,
            color        = c.shadow,
            offset       = { 0, 5 },
        },

        -- Tuned for locked 144fps on AMD Radeon 740M iGPU (lush frosted look, ~40% lighter than 4-pass)
        blur = {
            enabled            = true,
            size               = 7,
            passes             = 1,
            new_optimizations  = true,
            ignore_opacity     = true,
            xray               = false,
            noise              = 0.012,
            contrast           = 1.06,
            brightness         = 1.00,
            vibrancy           = 0.24,
            vibrancy_darkness  = 0.08,
            popups             = true,
            popups_ignorealpha = 0.15,
            input_methods      = true,          -- blur Fcitx5 candidate boxes (VN/EN indicator)
            input_methods_ignorealpha = 0.2,
        },
    },

    animations = {
        enabled              = true,
        workspace_wraparound = true,   -- workspace 1 <-> 10 wraps smoothly
    },

    dwindle = {
        preserve_split        = true,
        smart_split           = false,
        smart_resizing        = true,
        default_split_ratio   = 1.0,
        use_active_for_splits = true,
    },

    master = {
        new_status     = "slave",
        mfact          = 0.55,
        smart_resizing = true,
        orientation    = "left",
    },

    scrolling = {
        fullscreen_on_one_column = true,
        column_width             = 0.5,
        explicit_column_widths   = "0.2, 0.3, 0.5, 0.7, 0.8, 1.0",
        follow_focus             = 1,
        focus_fit_method         = 1,
        direction                = "right",
    },

    misc = {
        force_default_wallpaper      = 0,
        disable_hyprland_logo        = true,
        disable_splash_rendering     = true,
        -- Fullscreen-only VRR: keeps desktop animations locked at silky 144Hz!
        vrr                          = 2,
        animate_manual_resizes       = true,
        animate_mouse_windowdragging = true,
        focus_on_activate            = true,
    },

    debug = {
        vfr = true,
    },

    cursor = {
        -- Force hardware DRM cursor plane on AMD Radeon 740M iGPU (eDP-1).
        -- Default (2 = auto) disables hardware cursors globally when NVIDIA dGPU is present,
        -- adding 15-25ms compositor frame latency to all mice (USB 8K receiver & Bluetooth).
        no_hardware_cursors    = 0,
        warp_on_monitor_change = 1,   -- follow focus to last window when swapping displays
    },

    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },

    input = {
        kb_layout     = "us",
        follow_mouse  = 1,
        sensitivity   = 0,
        accel_profile = "flat",
        repeat_rate   = 35,
        repeat_delay  = 250,

        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
            scroll_factor        = 0.8,
        },
    },
})

-- 3-finger horizontal touchpad swipe for workspaces (144Hz silky)
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- =============================================================================
--  144Hz Fluid Curves & Critically-Damped Springs (Zero-Jitter Apple/Impasto Feel)
-- =============================================================================
hl.curve("velaFluid",     { type = "bezier", points = { {0.16, 1.00}, {0.30, 1.00} } })
hl.curve("velaSilk",      { type = "bezier", points = { {0.22, 1.00}, {0.36, 1.00} } })
hl.curve("velaSnappy",    { type = "bezier", points = { {0.08, 0.92}, {0.18, 1.00} } })
hl.curve("velaWorkspace", { type = "bezier", points = { {0.12, 0.96}, {0.22, 1.00} } })
hl.curve("velaOut",       { type = "bezier", points = { {0.16, 1.00}, {0.30, 1.00} } })
hl.curve("velaLinear",    { type = "bezier", points = { {0.00, 0.00}, {1.00, 1.00} } })

-- Critically-damped springs: butter-smooth acceleration & velvet stop (no harsh wobble)
hl.curve("velaSpring",     { type = "spring", mass = 1.0, stiffness = 260, damping = 28 })
hl.curve("velaMoveSpring", { type = "spring", mass = 1.0, stiffness = 200, damping = 25 })

hl.animation({ leaf = "global",           enabled = true, speed = 6.0, bezier = "velaFluid" })
hl.animation({ leaf = "border",           enabled = true, speed = 5.0, bezier = "velaSilk" })
hl.animation({ leaf = "glowangle",        enabled = true, speed = 8.0, bezier = "velaFluid", style = "once" })
hl.animation({ leaf = "windows",          enabled = true, speed = 4.4, spring = "velaSpring" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4.2, spring = "velaSpring",     style = "popin 88%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 3.0, bezier = "velaFluid",      style = "popin 90%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 4.6, spring = "velaMoveSpring" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3.2, bezier = "velaSilk" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 2.8, bezier = "velaSilk" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 2.4, bezier = "velaSilk" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3.6, bezier = "velaFluid" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3.4, bezier = "velaFluid",      style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2.4, bezier = "velaSilk",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 2.8, bezier = "velaFluid" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 2.2, bezier = "velaSilk" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 4.2, bezier = "velaWorkspace",  style = "slide" })
hl.animation({ leaf = "workspacesIn",     enabled = true, speed = 4.2, bezier = "velaWorkspace",  style = "slide" })
hl.animation({ leaf = "workspacesOut",    enabled = true, speed = 4.2, bezier = "velaWorkspace",  style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4.2, bezier = "velaWorkspace",  style = "slidevert" })
