--!strict
local settings: OmniWMSettings = {
    general = {
        defaultLayoutType = "niri",
        ipcEnabled = true,
    },
    gaps = {
        size = 6,
        outer = { left = 3, right = 3, top = 3, bottom = 3 },
    },
    niri = {
        centerFocusedColumn = "onOverflow",
        keepStripEndsOnScreen = true,
        edgePeekPercent = 3,
    },
    borders = {
        enabled = true,
        width = 3,
        color = { red = 0.655, green = 0.753, blue = 0.502, alpha = 1.0 },
        darkColor = { red = 0.655, green = 0.753, blue = 0.502, alpha = 1.0 },
        floatingColor = { red = 0.859, green = 0.737, blue = 0.498, alpha = 1.0 },
        floatingDarkColor = { red = 0.859, green = 0.737, blue = 0.498, alpha = 1.0 },
        inactiveWindowDimming = {
            enabled = true,
            direction = "dark",
            strength = 0.08,
        },
    },
    workspaceBar = {
        notificationBadges = "dot",
        deduplicateAppIcons = true,
    },
    workspaces = {
        {
            id = "AF8278B3-38ED-4955-A41C-C43334685560",
            name = "1",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "2BBB69DB-8D8D-4AD7-8182-9091B67E958A",
            name = "2",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "5B4088B2-6056-42BE-A1C8-28ECF7787D3F",
            name = "3",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "71F5D273-4E2A-461C-9693-6408F1EA1570",
            name = "4",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "F24C2829-72FE-4BAF-854D-6ED853123F84",
            name = "5",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "F6592DAA-2964-4853-ABA2-00F4DC07CFBB",
            name = "6",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "0EF4E35D-A87D-4CC9-8D4C-5A0EC493A6FB",
            name = "7",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "664CD8F4-942D-4518-A1AA-7A76F4B8E2E1",
            name = "8",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "43FDC22D-2A32-4BA9-93A5-1B3ED756C9BA",
            name = "9",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
        {
            id = "AE512CCF-BF26-44E5-9010-A1E8BA11FC35",
            name = "10",
            displayName = "G",
            layoutType = "default",
            monitorAssignment = { type = "main" },
        },
    },
}

return settings
