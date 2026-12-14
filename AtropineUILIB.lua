--[[=========================================================================
    AtropineUI  ·  standalone UI library
    --------------------------------------------------------------------------
    Wyciagniete z: script_atropine_wheel_bar_1_3.lua (UI framework only).
    Caly "game logic" (aimbot, ESP, blacklista, funkcje gry) zostal usuniety.
    Zostal sam framework: panel, sidebar, zakladki, sekcje, grupy, toggle,
    slider, button, label, dropdown, keybind, color picker, theme picker,
    powiadomienia, tooltipy, dzwieki, blur/opacity.

    Szybki start:
        local UI = loadstring(game:HttpGet("URL"))()
        local Window = UI.new({ Title = "Moje UI" })

        local Tab = Window:Tab("Main")
        local Sec = Window:Section(Tab, "Combat")

        local aim = Window:Toggle(Sec, "Aim lock", {
            Default = true,
            Tooltip = "Wlacza/wylacza aim.",
            Flag = "aimlock",
            OnChanged = function(on) print(on) end,
        })

        Window:Slider(Sec, "FOV", {
            Min = 20, Max = 400, Step = 1, Default = 120,
            Format = function(v) return tostring(v) .. " px" end,
            Flag = "fov",
        })

        Window:Button(Sec, "Wypisz cos", function() print("klik") end)
        Window:Keybind(Sec, "Aim key", { Default = Enum.KeyCode.Q, Flag = "aimkey" })
        Window:Dropdown(Sec, "Cel", {"Any in FOV", "Gracz 1"}, { Flag = "target" })

    Metody okna:
        Window:Tab(name, opts)
        Window:Section(parent, text, order)
        Window:Group(parent, text, { Open = true })
        Window:Toggle / Slider / Button / Label / Dropdown / Keybind /
        Window:ColorPicker / Window:ThemePicker / Window:Notify
        Window:SetTheme("Violet") / Window:SetAccent(Color3...) /
        Window:SetOpacity(0..1) / Window:SetBlur(0..24) /
        Window:SetVisible(bool) / Window:ToggleVisibility() / Window:Destroy()
        Window:GetConfig() / Window:SetConfig(t) / Window:SaveConfig(name) /
        Window:LoadConfig(name)

    Kazdy komponent zwraca handle:
        handle:Set(value)  handle:Get()  handle.Button / handle.Row
=========================================================================]]

local UI = {}
UI.__index = UI

--=========================================================================
-- SERVICES
--=========================================================================
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local LOCAL_PLAYER = Players.LocalPlayer
local PLAYER_GUI = LOCAL_PLAYER:WaitForChild("PlayerGui")

local TWEEN_FAST = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

--=========================================================================
-- FONTKIT  (Inter z CDN, fallback = BuilderSans)
--=========================================================================
local FontKit = {}
do
    local FOLDER = "AtropineUI_Fonts"
    local MIN_BYTES = 50000
    local WEIGHTS = {
        { name = "Regular", weight = 400, file = "Inter-Regular.otf" },
        { name = "Medium", weight = 500, file = "Inter-Medium.otf" },
        { name = "SemiBold", weight = 600, file = "Inter-SemiBold.otf" },
        { name = "Bold", weight = 700, file = "Inter-Bold.otf" },
    }
    local SOURCES = {
        "https://cdn.jsdelivr.net/gh/rsms/inter@v3.19/docs/font-files/",
        "https://raw.githubusercontent.com/rsms/inter/v3.19/docs/font-files/",
    }
    local getAsset = getcustomasset or getsynasset
    local httpRequest = (syn and syn.request) or http_request or request

    local function isFontData(body)
        if type(body) ~= "string" or #body < MIN_BYTES then
            return false
        end
        local magic = body:sub(1, 4)
        return magic == "OTTO" or magic == "\0\1\0\0" or magic == "true"
    end

    local function download(url)
        local ok, body = pcall(function()
            if httpRequest then
                local response = httpRequest({ Url = url, Method = "GET" })
                if response and response.StatusCode == 200 then
                    return response.Body
                end
                return nil
            end
            return game:HttpGet(url)
        end)
        if ok and isFontData(body) then
            return body
        end
        return nil
    end

    local function loadInter()
        if not (writefile and isfile and readfile and getAsset) then
            return nil, "executor nie ma writefile/getcustomasset"
        end
        if makefolder and isfolder and not isfolder(FOLDER) then
            makefolder(FOLDER)
        end
        local faces = {}
        for _, w in ipairs(WEIGHTS) do
            local path = FOLDER .. "/" .. w.file
            if isfile(path) then
                local okRead, data = pcall(readfile, path)
                if not (okRead and isFontData(data)) then
                    if delfile then pcall(delfile, path) end
                end
            end
            if not isfile(path) then
                local body
                for _, base in ipairs(SOURCES) do
                    body = download(base .. w.file)
                    if body then break end
                end
                if not body then
                    return nil, "nie udalo sie pobrac " .. w.file
                end
                writefile(path, body)
            end
            faces[#faces + 1] = {
                name = w.name,
                weight = w.weight,
                style = "normal",
                assetId = getAsset(path),
            }
        end
        local familyPath = FOLDER .. "/Inter.json"
        writefile(familyPath, HttpService:JSONEncode({ name = "Inter", faces = faces }))
        return getAsset(familyPath)
    end

    local okLoad, family = pcall(loadInter)
    FontKit.isInter = okLoad and family ~= nil
    if not FontKit.isInter then
        family = "rbxasset://fonts/families/BuilderSans.json"
    end
    FontKit.Regular = Font.new(family, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
    FontKit.Medium = Font.new(family, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
    FontKit.SemiBold = Font.new(family, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
    FontKit.Bold = Font.new(family, Enum.FontWeight.Bold, Enum.FontStyle.Normal)

    function FontKit.measure(text, size, face, bounds)
        local ok, result = pcall(function()
            local params = Instance.new("GetTextBoundsParams")
            params.Text = text
            params.Font = face
            params.Size = size
            params.Width = bounds.X
            return TextService:GetTextBoundsAsync(params)
        end)
        if ok and result then
            return result
        end
        return TextService:GetTextSize(text, size, Enum.Font.BuilderSansMedium, bounds)
    end
end

--=========================================================================
-- THEMY
--=========================================================================
UI.ThemeOrder = {
    "Graphite", "Violet", "Indigo", "Ocean", "Aqua", "Emerald",
    "Lime", "Amber", "Sunset", "Crimson", "Rose", "Mono",
    "Midnight", "Forest", "Ember", "Orchid", "Glacier",
    "Mocha", "Teal", "Wine", "Gold", "Twilight", "Blurple",
    "Mauve", "Custom",
}

UI.ThemeRoles = { "toggle", "slider", "section", "glow", "pill", "bg1", "bg2" }

local THEMES = {
    Graphite = {
        panel = Color3.fromRGB(20, 20, 22), row = Color3.fromRGB(30, 30, 33),
        rowHover = Color3.fromRGB(40, 40, 44), border = Color3.fromRGB(38, 38, 42),
        accent = Color3.fromRGB(128, 130, 138), switchOff = Color3.fromRGB(52, 52, 57),
        text = Color3.fromRGB(236, 236, 239), muted = Color3.fromRGB(124, 124, 132),
        selected = Color3.fromRGB(78, 78, 86), option = Color3.fromRGB(32, 32, 36),
    },
    Violet = {
        panel = Color3.fromRGB(18, 16, 26), row = Color3.fromRGB(30, 27, 42),
        rowHover = Color3.fromRGB(43, 38, 60), border = Color3.fromRGB(54, 47, 76),
        accent = Color3.fromRGB(160, 110, 255), switchOff = Color3.fromRGB(58, 52, 82),
        text = Color3.fromRGB(241, 237, 251), muted = Color3.fromRGB(144, 135, 172),
        selected = Color3.fromRGB(78, 62, 122), option = Color3.fromRGB(34, 31, 48),
    },
    Ocean = {
        panel = Color3.fromRGB(14, 18, 26), row = Color3.fromRGB(24, 31, 44),
        rowHover = Color3.fromRGB(34, 44, 63), border = Color3.fromRGB(40, 52, 74),
        accent = Color3.fromRGB(70, 150, 255), switchOff = Color3.fromRGB(48, 60, 84),
        text = Color3.fromRGB(234, 241, 252), muted = Color3.fromRGB(118, 134, 160),
        selected = Color3.fromRGB(52, 84, 138), option = Color3.fromRGB(27, 35, 50),
    },
    Emerald = {
        panel = Color3.fromRGB(14, 22, 20), row = Color3.fromRGB(24, 35, 32),
        rowHover = Color3.fromRGB(33, 50, 45), border = Color3.fromRGB(38, 58, 52),
        accent = Color3.fromRGB(36, 184, 128), switchOff = Color3.fromRGB(46, 66, 60),
        text = Color3.fromRGB(234, 250, 244), muted = Color3.fromRGB(116, 150, 138),
        selected = Color3.fromRGB(44, 100, 80), option = Color3.fromRGB(27, 40, 36),
    },
    Crimson = {
        panel = Color3.fromRGB(24, 15, 17), row = Color3.fromRGB(38, 25, 28),
        rowHover = Color3.fromRGB(54, 35, 39), border = Color3.fromRGB(70, 44, 50),
        accent = Color3.fromRGB(255, 85, 100), switchOff = Color3.fromRGB(76, 50, 56),
        text = Color3.fromRGB(252, 238, 240), muted = Color3.fromRGB(160, 125, 131),
        selected = Color3.fromRGB(120, 48, 58), option = Color3.fromRGB(43, 29, 32),
    },
    Amber = {
        panel = Color3.fromRGB(24, 18, 14), row = Color3.fromRGB(38, 30, 23),
        rowHover = Color3.fromRGB(54, 43, 33), border = Color3.fromRGB(70, 56, 42),
        accent = Color3.fromRGB(235, 128, 52), switchOff = Color3.fromRGB(76, 62, 46),
        text = Color3.fromRGB(252, 243, 234), muted = Color3.fromRGB(160, 142, 124),
        selected = Color3.fromRGB(120, 80, 42), option = Color3.fromRGB(43, 34, 26),
    },
    Indigo = {
        panel = Color3.fromRGB(15, 15, 30), row = Color3.fromRGB(25, 25, 48),
        rowHover = Color3.fromRGB(36, 36, 68), border = Color3.fromRGB(46, 46, 86),
        accent = Color3.fromRGB(110, 110, 255), switchOff = Color3.fromRGB(52, 52, 92),
        text = Color3.fromRGB(236, 236, 253), muted = Color3.fromRGB(128, 128, 170),
        selected = Color3.fromRGB(56, 56, 128), option = Color3.fromRGB(28, 28, 54),
    },
    Aqua = {
        panel = Color3.fromRGB(12, 21, 24), row = Color3.fromRGB(21, 35, 40),
        rowHover = Color3.fromRGB(30, 50, 57), border = Color3.fromRGB(36, 60, 68),
        accent = Color3.fromRGB(34, 194, 214), switchOff = Color3.fromRGB(44, 68, 76),
        text = Color3.fromRGB(232, 248, 251), muted = Color3.fromRGB(112, 148, 158),
        selected = Color3.fromRGB(36, 92, 106), option = Color3.fromRGB(25, 40, 46),
    },
    Lime = {
        panel = Color3.fromRGB(17, 22, 13), row = Color3.fromRGB(28, 37, 21),
        rowHover = Color3.fromRGB(40, 53, 30), border = Color3.fromRGB(50, 66, 37),
        accent = Color3.fromRGB(140, 210, 60), switchOff = Color3.fromRGB(58, 74, 43),
        text = Color3.fromRGB(243, 251, 234), muted = Color3.fromRGB(130, 152, 110),
        selected = Color3.fromRGB(70, 100, 36), option = Color3.fromRGB(31, 41, 24),
    },
    Sunset = {
        panel = Color3.fromRGB(26, 16, 16), row = Color3.fromRGB(42, 26, 25),
        rowHover = Color3.fromRGB(60, 37, 35), border = Color3.fromRGB(78, 48, 45),
        accent = Color3.fromRGB(255, 112, 80), switchOff = Color3.fromRGB(84, 54, 50),
        text = Color3.fromRGB(255, 240, 234), muted = Color3.fromRGB(170, 130, 122),
        selected = Color3.fromRGB(132, 62, 48), option = Color3.fromRGB(47, 30, 29),
    },
    Rose = {
        panel = Color3.fromRGB(25, 15, 22), row = Color3.fromRGB(39, 25, 34),
        rowHover = Color3.fromRGB(55, 35, 48), border = Color3.fromRGB(72, 45, 62),
        accent = Color3.fromRGB(240, 98, 172), switchOff = Color3.fromRGB(78, 50, 68),
        text = Color3.fromRGB(252, 238, 246), muted = Color3.fromRGB(162, 126, 148),
        selected = Color3.fromRGB(122, 52, 92), option = Color3.fromRGB(44, 29, 39),
    },
    Mono = {
        panel = Color3.fromRGB(12, 12, 12), row = Color3.fromRGB(22, 22, 22),
        rowHover = Color3.fromRGB(34, 34, 34), border = Color3.fromRGB(46, 46, 46),
        accent = Color3.fromRGB(150, 150, 158), switchOff = Color3.fromRGB(58, 58, 60),
        text = Color3.fromRGB(245, 245, 247), muted = Color3.fromRGB(130, 130, 134),
        selected = Color3.fromRGB(88, 88, 92), option = Color3.fromRGB(26, 26, 26),
    },
    Midnight = {
        panel = Color3.fromRGB(15, 18, 26), row = Color3.fromRGB(25, 30, 42),
        rowHover = Color3.fromRGB(36, 43, 60), border = Color3.fromRGB(46, 55, 76),
        switchOff = Color3.fromRGB(52, 62, 84), text = Color3.fromRGB(233, 237, 245),
        muted = Color3.fromRGB(140, 149, 168), selected = Color3.fromRGB(47, 69, 122),
        option = Color3.fromRGB(30, 36, 48), accent = Color3.fromRGB(95, 162, 250),
        toggle = Color3.fromRGB(70, 135, 220), slider = Color3.fromRGB(128, 153, 255),
        section = Color3.fromRGB(178, 222, 255), glow = Color3.fromRGB(95, 162, 250),
        pill = Color3.fromRGB(66, 124, 200), bg1 = Color3.fromRGB(75, 151, 250),
        bg2 = Color3.fromRGB(75, 81, 250),
    },
    Forest = {
        panel = Color3.fromRGB(17, 26, 21), row = Color3.fromRGB(28, 42, 35),
        rowHover = Color3.fromRGB(40, 60, 50), border = Color3.fromRGB(50, 76, 64),
        switchOff = Color3.fromRGB(57, 84, 71), text = Color3.fromRGB(235, 245, 240),
        muted = Color3.fromRGB(144, 168, 157), selected = Color3.fromRGB(54, 122, 90),
        option = Color3.fromRGB(33, 48, 41), accent = Color3.fromRGB(91, 217, 150),
        toggle = Color3.fromRGB(69, 191, 126), slider = Color3.fromRGB(120, 222, 195),
        section = Color3.fromRGB(164, 222, 197), glow = Color3.fromRGB(91, 217, 150),
        pill = Color3.fromRGB(64, 173, 115), bg1 = Color3.fromRGB(65, 217, 136),
        bg2 = Color3.fromRGB(65, 217, 207),
    },
    Ember = {
        panel = Color3.fromRGB(26, 19, 15), row = Color3.fromRGB(42, 32, 25),
        rowHover = Color3.fromRGB(60, 46, 36), border = Color3.fromRGB(76, 58, 46),
        switchOff = Color3.fromRGB(84, 65, 52), text = Color3.fromRGB(245, 238, 233),
        muted = Color3.fromRGB(168, 151, 140), selected = Color3.fromRGB(122, 77, 47),
        option = Color3.fromRGB(48, 37, 30), accent = Color3.fromRGB(250, 145, 65),
        toggle = Color3.fromRGB(220, 120, 44), slider = Color3.fromRGB(255, 202, 97),
        section = Color3.fromRGB(255, 212, 148), glow = Color3.fromRGB(250, 145, 65),
        pill = Color3.fromRGB(200, 110, 42), bg1 = Color3.fromRGB(250, 145, 65),
        bg2 = Color3.fromRGB(250, 213, 65),
    },
    Orchid = {
        panel = Color3.fromRGB(22, 16, 26), row = Color3.fromRGB(37, 26, 42),
        rowHover = Color3.fromRGB(52, 37, 60), border = Color3.fromRGB(67, 47, 76),
        switchOff = Color3.fromRGB(74, 54, 84), text = Color3.fromRGB(241, 234, 245),
        muted = Color3.fromRGB(159, 141, 168), selected = Color3.fromRGB(98, 49, 122),
        option = Color3.fromRGB(43, 31, 48), accent = Color3.fromRGB(213, 112, 250),
        toggle = Color3.fromRGB(184, 86, 220), slider = Color3.fromRGB(255, 145, 229),
        section = Color3.fromRGB(232, 191, 255), glow = Color3.fromRGB(213, 112, 250),
        pill = Color3.fromRGB(168, 80, 200), bg1 = Color3.fromRGB(203, 75, 250),
        bg2 = Color3.fromRGB(250, 75, 197),
    },
    Glacier = {
        panel = Color3.fromRGB(17, 23, 26), row = Color3.fromRGB(28, 37, 42),
        rowHover = Color3.fromRGB(40, 53, 60), border = Color3.fromRGB(50, 68, 76),
        switchOff = Color3.fromRGB(57, 75, 84), text = Color3.fromRGB(235, 241, 245),
        muted = Color3.fromRGB(144, 160, 168), selected = Color3.fromRGB(54, 100, 122),
        option = Color3.fromRGB(33, 43, 48), accent = Color3.fromRGB(120, 211, 250),
        toggle = Color3.fromRGB(92, 182, 220), slider = Color3.fromRGB(153, 184, 255),
        section = Color3.fromRGB(191, 242, 255), glow = Color3.fromRGB(120, 211, 250),
        pill = Color3.fromRGB(86, 166, 200), bg1 = Color3.fromRGB(75, 197, 250),
        bg2 = Color3.fromRGB(75, 110, 250),
    },
    Mocha = {
        panel = Color3.fromRGB(26, 22, 19), row = Color3.fromRGB(42, 36, 31),
        rowHover = Color3.fromRGB(60, 52, 44), border = Color3.fromRGB(76, 66, 57),
        switchOff = Color3.fromRGB(84, 73, 63), text = Color3.fromRGB(245, 241, 237),
        muted = Color3.fromRGB(168, 158, 150), selected = Color3.fromRGB(122, 91, 64),
        option = Color3.fromRGB(48, 42, 36), accent = Color3.fromRGB(214, 172, 124),
        toggle = Color3.fromRGB(188, 146, 98), slider = Color3.fromRGB(219, 200, 154),
        section = Color3.fromRGB(219, 199, 164), glow = Color3.fromRGB(214, 172, 124),
        pill = Color3.fromRGB(171, 134, 91), bg1 = Color3.fromRGB(214, 144, 64),
        bg2 = Color3.fromRGB(214, 184, 64),
    },
    Teal = {
        panel = Color3.fromRGB(16, 26, 25), row = Color3.fromRGB(26, 42, 42),
        rowHover = Color3.fromRGB(37, 60, 59), border = Color3.fromRGB(47, 76, 76),
        switchOff = Color3.fromRGB(54, 84, 83), text = Color3.fromRGB(234, 245, 244),
        muted = Color3.fromRGB(141, 168, 167), selected = Color3.fromRGB(49, 122, 120),
        option = Color3.fromRGB(31, 48, 48), accent = Color3.fromRGB(46, 209, 193),
        toggle = Color3.fromRGB(29, 184, 169), slider = Color3.fromRGB(73, 191, 214),
        section = Color3.fromRGB(116, 214, 214), glow = Color3.fromRGB(46, 209, 193),
        pill = Color3.fromRGB(28, 167, 153), bg1 = Color3.fromRGB(46, 209, 193),
        bg2 = Color3.fromRGB(46, 155, 209),
    },
    Wine = {
        panel = Color3.fromRGB(26, 15, 18), row = Color3.fromRGB(42, 25, 29),
        rowHover = Color3.fromRGB(60, 36, 42), border = Color3.fromRGB(76, 46, 53),
        switchOff = Color3.fromRGB(84, 52, 60), text = Color3.fromRGB(245, 233, 236),
        muted = Color3.fromRGB(168, 140, 147), selected = Color3.fromRGB(122, 47, 64),
        option = Color3.fromRGB(48, 30, 34), accent = Color3.fromRGB(245, 103, 131),
        toggle = Color3.fromRGB(215, 78, 105), slider = Color3.fromRGB(250, 139, 135),
        section = Color3.fromRGB(250, 185, 202), glow = Color3.fromRGB(245, 103, 131),
        pill = Color3.fromRGB(196, 72, 97), bg1 = Color3.fromRGB(245, 73, 108),
        bg2 = Color3.fromRGB(245, 96, 73),
    },
    Gold = {
        panel = Color3.fromRGB(26, 23, 18), row = Color3.fromRGB(42, 38, 30),
        rowHover = Color3.fromRGB(60, 54, 43), border = Color3.fromRGB(76, 69, 55),
        switchOff = Color3.fromRGB(84, 77, 62), text = Color3.fromRGB(245, 242, 237),
        muted = Color3.fromRGB(168, 162, 149), selected = Color3.fromRGB(122, 102, 61),
        option = Color3.fromRGB(48, 44, 36), accent = Color3.fromRGB(240, 195, 91),
        toggle = Color3.fromRGB(211, 168, 67), slider = Color3.fromRGB(245, 228, 122),
        section = Color3.fromRGB(245, 228, 171), glow = Color3.fromRGB(240, 195, 91),
        pill = Color3.fromRGB(192, 153, 63), bg1 = Color3.fromRGB(240, 189, 72),
        bg2 = Color3.fromRGB(240, 240, 72),
    },
    Twilight = {
        panel = Color3.fromRGB(17, 16, 26), row = Color3.fromRGB(28, 26, 42),
        rowHover = Color3.fromRGB(39, 37, 60), border = Color3.fromRGB(50, 47, 76),
        switchOff = Color3.fromRGB(57, 54, 84), text = Color3.fromRGB(235, 234, 245),
        muted = Color3.fromRGB(144, 141, 168), selected = Color3.fromRGB(56, 49, 122),
        option = Color3.fromRGB(33, 31, 48), accent = Color3.fromRGB(119, 119, 247),
        toggle = Color3.fromRGB(91, 91, 218), slider = Color3.fromRGB(202, 151, 252),
        section = Color3.fromRGB(189, 196, 252), glow = Color3.fromRGB(119, 119, 247),
        pill = Color3.fromRGB(85, 85, 198), bg1 = Color3.fromRGB(74, 74, 247),
        bg2 = Color3.fromRGB(161, 74, 247),
    },
    Blurple = {
        panel = Color3.fromRGB(30, 31, 34), row = Color3.fromRGB(40, 42, 46),
        rowHover = Color3.fromRGB(51, 53, 58), border = Color3.fromRGB(58, 60, 67),
        switchOff = Color3.fromRGB(76, 79, 87), text = Color3.fromRGB(242, 243, 245),
        muted = Color3.fromRGB(148, 155, 164), selected = Color3.fromRGB(76, 80, 138),
        option = Color3.fromRGB(36, 37, 41), accent = Color3.fromRGB(88, 101, 242),
        bg1 = Color3.fromRGB(62, 64, 71), bg2 = Color3.fromRGB(62, 64, 71),
    },
}

local function fillThemeRoles(palette)
    for _, role in ipairs(UI.ThemeRoles) do
        palette[role] = palette[role] or palette.accent
    end
    return palette
end

local function buildCustomTheme(accent)
    local h, s, v = accent:ToHSV()
    s = math.clamp(s, 0, 1)
    if v < 0.30 then
        v = 0.30
        accent = Color3.fromHSV(h, s, v)
    end
    local bgS = 0.38 * s
    local function tone(sat, val)
        return Color3.fromHSV(h, math.clamp(sat, 0, 1), val)
    end
    return fillThemeRoles({
        panel = tone(bgS, 0.10),
        row = tone(bgS, 0.165),
        rowHover = tone(bgS, 0.235),
        border = tone(bgS, 0.30),
        accent = accent,
        switchOff = tone(bgS, 0.33),
        text = tone(0.10 * s, 0.84),
        muted = tone(0.40 * s, 0.62),
        selected = tone(0.45 + 0.35 * s, 0.48),
        option = tone(bgS * 0.95, 0.19),
    })
end

THEMES.Mauve = buildCustomTheme(Color3.fromRGB(193, 134, 186))
THEMES.Custom = buildCustomTheme(Color3.fromRGB(160, 110, 255))
for _, palette in pairs(THEMES) do
    fillThemeRoles(palette)
end

UI.Themes = THEMES
UI.BuildCustomTheme = buildCustomTheme

-- COLORS to zywy stol; wszystkie komponenty czytaja z niego na biezaco.
local COLORS = {}
for key, color in pairs(THEMES.Graphite) do
    COLORS[key] = color
end
UI.Colors = COLORS
UI.ActiveTheme = "Graphite"

local REPAINTS = {}
local function onRepaint(fn)
    REPAINTS[#REPAINTS + 1] = fn
end

local knownGuis = {}
local activeCaptures = 0

local function applyTheme(name, force)
    local palette = THEMES[name]
    if not palette then
        return false
    end
    if name == UI.ActiveTheme and not force then
        return true
    end
    local map = {}
    for key, newColor in pairs(palette) do
        local oldColor = COLORS[key]
        if table.find(UI.ThemeRoles, key) then
            oldColor = nil
        end
        if oldColor and oldColor ~= newColor then
            map[#map + 1] = { oldColor, newColor }
        end
    end
    for key, newColor in pairs(palette) do
        COLORS[key] = newColor
    end
    UI.ActiveTheme = name

    local function remap(color)
        for i = 1, #map do
            local old = map[i][1]
            if math.abs(color.R - old.R) < 0.004
                and math.abs(color.G - old.G) < 0.004
                and math.abs(color.B - old.B) < 0.004
            then
                return map[i][2]
            end
        end
        return nil
    end
    local function fix(inst, prop)
        local ok, color = pcall(function()
            return inst[prop]
        end)
        if ok and typeof(color) == "Color3" then
            local replacement = remap(color)
            if replacement then
                inst[prop] = replacement
            end
        end
    end
    for _, gui in ipairs(knownGuis) do
        if gui.Parent then
            for _, inst in ipairs(gui:GetDescendants()) do
                if inst:IsA("GuiObject") then
                    if not inst:GetAttribute("NoTheme") then
                        fix(inst, "BackgroundColor3")
                        if inst:IsA("TextLabel") or inst:IsA("TextButton")
                            or inst:IsA("TextBox")
                        then
                            fix(inst, "TextColor3")
                        end
                        if inst:IsA("TextBox") then
                            fix(inst, "PlaceholderColor3")
                        end
                        if inst:IsA("ScrollingFrame") then
                            fix(inst, "ScrollBarImageColor3")
                        end
                        if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                            fix(inst, "ImageColor3")
                        end
                    end
                elseif inst:IsA("UIStroke") then
                    if not (inst.Parent and inst.Parent:GetAttribute("NoTheme")) then
                        fix(inst, "Color")
                    end
                end
            end
        end
    end
    for _, fn in ipairs(REPAINTS) do
        pcall(fn)
    end
    return true
end

UI.ApplyTheme = applyTheme

--=========================================================================
-- DZWIEKI UI
--=========================================================================
UI.SoundsEnabled = true
local SOUNDS = {
    hover = { ids = {
        "rbxasset://sounds/clickfast.wav",
        "rbxasset://sounds/switch.wav",
        "rbxasset://sounds/snap.mp3",
    }, volume = 0.12, speed = 1 },
    click = { ids = {
        "rbxasset://sounds/switch.wav",
        "rbxasset://sounds/button.wav",
        "rbxasset://sounds/snap.mp3",
    }, volume = 0.30, speed = 1 },
    on = { ids = {
        "rbxasset://sounds/electronicpingshort.wav",
        "rbxasset://sounds/switch.wav",
        "rbxasset://sounds/snap.mp3",
    }, volume = 0.30, speed = 1.2 },
    off = { ids = {
        "rbxasset://sounds/electronicpingshort.wav",
        "rbxasset://sounds/switch.wav",
        "rbxasset://sounds/snap.mp3",
    }, volume = 0.28, speed = 0.8 },
    notify = { ids = {
        "rbxasset://sounds/switch.wav",
        "rbxasset://sounds/button.wav",
        "rbxasset://sounds/clickfast.wav",
    }, volume = 0.22, speed = 0.7 },
}
local soundObjects = {}
local lastHover = 0

local function playUiSound(kind)
    if not UI.SoundsEnabled then
        return
    end
    local config = SOUNDS[kind]
    if not config then
        return
    end
    if kind == "hover" then
        local now = os.clock()
        if now - lastHover < 0.04 then
            return
        end
        lastHover = now
    end
    local sound = soundObjects[kind]
    if not sound or not sound.Parent then
        sound = Instance.new("Sound")
        sound.Name = "AtropineUI_" .. kind
        sound.SoundId = config.ids[1]
        sound.Volume = config.volume
        sound.PlaybackSpeed = config.speed
        sound.Parent = SoundService
        soundObjects[kind] = sound
    end
    sound.TimePosition = 0
    sound:Play()
end
UI.PlaySound = playUiSound

local function bindButtonSounds(inst)
    if not (inst:IsA("TextButton") or inst:IsA("ImageButton")) then
        return
    end
    if inst:GetAttribute("NoSound") then
        return
    end
    inst.MouseEnter:Connect(function()
        playUiSound("hover")
    end)
    inst.Activated:Connect(function()
        if not inst:GetAttribute("UiToggle") then
            playUiSound("click")
        end
    end)
end

--=========================================================================
-- POMOCNIKI WIZUALNE
--=========================================================================
UI.CornerScale = 0.8
UI.DepthStrength = 0.2

local function addCorner(parent, radius, exact)
    if not exact and radius >= 5 then
        radius = math.floor(radius * UI.CornerScale + 0.5)
    end
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = parent
    return corner
end

local function addDepth(parent, strength)
    local k = strength or UI.DepthStrength
    if k <= 0 then
        return
    end
    local function shade(loss, blue)
        local v = 255 - loss * k
        return Color3.fromRGB(v, v, v - (blue or 0) * k)
    end
    local gradient = Instance.new("UIGradient")
    gradient.Rotation = 90
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, shade(0)),
        ColorSequenceKeypoint.new(0.45, shade(23, -6)),
        ColorSequenceKeypoint.new(1, shade(79, -14)),
    })
    gradient.Parent = parent
    return gradient
end

local function addStroke(parent, transparency)
    local stroke = Instance.new("UIStroke")
    stroke.Color = COLORS.border
    stroke.Thickness = 1
    stroke.Transparency = transparency or 0
    stroke.Parent = parent
    onRepaint(function()
        stroke.Color = COLORS.border
    end)
    return stroke
end

local function addHover(button)
    button.MouseEnter:Connect(function()
        TweenService:Create(button, TWEEN_FAST, {
            BackgroundColor3 = COLORS.rowHover,
        }):Play()
    end)
    button.MouseLeave:Connect(function()
        TweenService:Create(button, TWEEN_FAST, {
            BackgroundColor3 = COLORS.row,
        }):Play()
    end)
end

local function addPressEffect(button)
    local scale = Instance.new("UIScale")
    scale.Parent = button
    button.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            TweenService:Create(scale, TWEEN_FAST, { Scale = 0.97 }):Play()
        end
    end)
    button.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            TweenService:Create(scale, TWEEN_FAST, { Scale = 1 }):Play()
        end
    end)
end

-- Tooltip
local tooltipFrame, tooltipLabel
local function ensureTooltip(gui)
    if tooltipFrame and tooltipFrame.Parent then
        if tooltipFrame.Parent ~= gui then
            tooltipFrame.Parent = gui
        end
        return tooltipFrame
    end
    tooltipFrame = Instance.new("Frame")
    tooltipFrame.Name = "AtropineUITooltip"
    tooltipFrame.AutomaticSize = Enum.AutomaticSize.Y
    tooltipFrame.Size = UDim2.fromOffset(220, 0)
    tooltipFrame.BackgroundColor3 = COLORS.panel
    tooltipFrame.BorderSizePixel = 0
    tooltipFrame.ZIndex = 1000
    tooltipFrame.Visible = false
    tooltipFrame:SetAttribute("NoTheme", true)
    tooltipFrame.Parent = gui
    addCorner(tooltipFrame, 6)
    local stroke = Instance.new("UIStroke")
    stroke.Color = COLORS.border
    stroke.Transparency = 0.15
    stroke.Parent = tooltipFrame
    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 6)
    pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8)
    pad.Parent = tooltipFrame
    tooltipLabel = Instance.new("TextLabel")
    tooltipLabel.Size = UDim2.new(1, 0, 0, 0)
    tooltipLabel.AutomaticSize = Enum.AutomaticSize.Y
    tooltipLabel.BackgroundTransparency = 1
    tooltipLabel.FontFace = FontKit.Medium
    tooltipLabel.TextSize = 12
    tooltipLabel.TextWrapped = true
    tooltipLabel.TextXAlignment = Enum.TextXAlignment.Left
    tooltipLabel.TextYAlignment = Enum.TextYAlignment.Top
    tooltipLabel.TextColor3 = COLORS.text
    tooltipLabel.ZIndex = 1001
    tooltipLabel:SetAttribute("NoTheme", true)
    tooltipLabel.Parent = tooltipFrame
    return tooltipFrame
end

local function attachTooltip(inst, text)
    if not text or text == "" then
        return
    end
    inst.MouseEnter:Connect(function()
        local gui = inst:FindFirstAncestorWhichIsA("ScreenGui")
        if not gui then
            return
        end
        local frame = ensureTooltip(gui)
        tooltipLabel.Text = text
        frame.Visible = true
        task.defer(function()
            if not frame.Visible then
                return
            end
            local viewport = workspace.CurrentCamera
                and workspace.CurrentCamera.ViewportSize
                or Vector2.new(1920, 1080)
            local pos = inst.AbsolutePosition
            local size = inst.AbsoluteSize
            local x = math.clamp(pos.X + 10, 4, viewport.X - 230)
            local y = pos.Y + size.Y + 6
            if y + frame.AbsoluteSize.Y > viewport.Y - 4 then
                y = math.max(4, pos.Y - frame.AbsoluteSize.Y - 6)
            end
            frame.Position = UDim2.fromOffset(x, y)
        end)
    end)
    inst.MouseLeave:Connect(function()
        if tooltipFrame then
            tooltipFrame.Visible = false
        end
    end)
end

local function resolveParent(parent)
    if type(parent) == "table" then
        return parent.Content or parent.Page or parent.Row or parent
    end
    return parent
end

-- Kolejka LayoutOrder per rodzic
local nextOrder = setmetatable({}, { __mode = "k" })
local function autoOrder(parent, explicit)
    if explicit then
        return explicit
    end
    local value = (nextOrder[parent] or 0) + 1
    nextOrder[parent] = value
    return value
end

--=========================================================================
-- OKNO
--=========================================================================
local function makeIconButton(parent, xOffset, text, danger)
    local button = Instance.new("TextButton")
    button.Name = "IconButton"
    button.AnchorPoint = Vector2.new(0.5, 0.5)
    button.Position = UDim2.new(1, xOffset, 0.5, 0)
    button.Size = UDim2.fromOffset(24, 24)
    button.BackgroundColor3 = COLORS.rowHover
    button.BackgroundTransparency = 1
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Text = text
    button.FontFace = FontKit.Bold
    button.TextSize = 14
    button.TextColor3 = COLORS.muted
    button.ZIndex = 6
    button:SetAttribute("NoTheme", false)
    button.Parent = parent
    addCorner(button, 12, true)
    addPressEffect(button)
    local hoverColor = danger and Color3.fromRGB(255, 110, 120) or COLORS.text
    button.MouseEnter:Connect(function()
        TweenService:Create(button, TWEEN_FAST, {
            BackgroundTransparency = 0.35,
            TextColor3 = hoverColor,
        }):Play()
    end)
    button.MouseLeave:Connect(function()
        TweenService:Create(button, TWEEN_FAST, {
            BackgroundTransparency = 1,
            TextColor3 = COLORS.muted,
        }):Play()
    end)
    onRepaint(function()
        button.BackgroundColor3 = COLORS.rowHover
        button.TextColor3 = COLORS.muted
    end)
    return button
end

function UI.new(options)
    options = options or {}
    local self = setmetatable({}, UI)

    self.Options = options
    self.Title = options.Title or "AtropineUI"
    self.Subtitle = options.Subtitle
    self.Width = options.Width or 400
    local viewportHeight = workspace.CurrentCamera
        and workspace.CurrentCamera.ViewportSize.Y or 1080
    self.Height = math.clamp(options.Height or math.floor(viewportHeight - 250), 120, viewportHeight - 20)
    self.SidebarWidth = 210
    self.SidebarCollapsedWidth = 56
    self.SidebarCollapsed = false
    self.Minimized = false
    self.Visible = true
    self.ToggleKey = options.ToggleKey or Enum.KeyCode.RightShift
    self.ShowKey = options.ShowKey
    self.ThemeName = options.Theme or "Graphite"
    self._pages = {}
    self._tabs = {}
    self._flags = {}
    self._openDropdown = nil
    self._notifyCount = 0
    self._connections = {}

    if THEMES[self.ThemeName] then
        applyTheme(self.ThemeName, true)
    else
        self.ThemeName = "Graphite"
        applyTheme(self.ThemeName, true)
    end

    -- ScreenGui: gethui -> CoreGui -> PlayerGui
    local gui = Instance.new("ScreenGui")
    gui.Name = "AtropineUI_" .. self.Title
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 999999999
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
    local container = nil
    if type(gethui) == "function" then
        local ok, value = pcall(gethui)
        if ok and value then
            container = value
        end
    end
    if not container then
        local ok, coreGui = pcall(function()
            return game:GetService("CoreGui")
        end)
        if ok and coreGui then
            container = coreGui
        end
    end
    local parented = false
    if container then
        local ok = pcall(function()
            gui.Parent = container
        end)
        parented = ok and gui.Parent == container
    end
    if not parented then
        gui.Parent = PLAYER_GUI
    end
    self.Gui = gui
    knownGuis[#knownGuis + 1] = gui
    UI._lastGui = gui

    -- tapeta / cien / poswiata
    local panelWidth = self.Width + self.SidebarWidth
    local panelHeight = self.Height
    local root = Instance.new("Frame")
    root.Name = "Panel"
    root.Size = UDim2.fromOffset(panelWidth, panelHeight)
    if options.X and options.Y then
        root.Position = UDim2.fromOffset(options.X, options.Y)
    else
        local viewport = workspace.CurrentCamera
            and workspace.CurrentCamera.ViewportSize
            or Vector2.new(1920, 1080)
        local y = math.max(0, math.floor((viewport.Y - panelHeight) / 2))
        root.Position = UDim2.fromOffset(12, y)
    end
    root.BackgroundColor3 = COLORS.panel
    root.BorderSizePixel = 0
    root.ClipsDescendants = true
    root.ZIndex = 2
    root.Parent = gui
    addCorner(root, 12)
    self.Root = root

    local shadowLayers = {}
    for i = 1, 3 do
        local layer = Instance.new("Frame")
        layer.Name = "Shadow" .. i
        layer.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        layer.BackgroundTransparency = 0.5 + i * 0.12
        layer.BorderSizePixel = 0
        layer.ZIndex = 1
        layer:SetAttribute("NoTheme", true)
        layer.Parent = gui
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, math.floor(12 * UI.CornerScale + 0.5) + i * 2)
        corner.Parent = layer
        shadowLayers[i] = layer
    end
    local function syncShadow()
        for i, layer in ipairs(shadowLayers) do
            local grow = i * 2
            layer.Visible = root.Visible
            layer.Size = UDim2.new(
                root.Size.X.Scale, root.Size.X.Offset + grow * 2,
                root.Size.Y.Scale, root.Size.Y.Offset + grow * 2
            )
            layer.Position = UDim2.new(
                root.Position.X.Scale, root.Position.X.Offset - grow,
                root.Position.Y.Scale, root.Position.Y.Offset - grow + 3
            )
        end
    end
    root:GetPropertyChangedSignal("Position"):Connect(syncShadow)
    root:GetPropertyChangedSignal("Size"):Connect(syncShadow)
    root:GetPropertyChangedSignal("Visible"):Connect(syncShadow)
    syncShadow()

    local glowLayers = {}
    self.GlowEnabled = true
    for i = 1, 4 do
        local layer = Instance.new("Frame")
        layer.Name = "Glow" .. i
        layer.BackgroundColor3 = COLORS.glow
        layer.BackgroundTransparency = 0.93 + i * 0.015
        layer.BorderSizePixel = 0
        layer.Active = false
        layer.ZIndex = 1
        layer:SetAttribute("NoTheme", true)
        layer.Parent = gui
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, math.floor(12 * UI.CornerScale + 0.5) + i * 2)
        corner.Parent = layer
        glowLayers[i] = layer
    end
    local function syncGlow()
        for i, layer in ipairs(glowLayers) do
            local grow = i * 2
            layer.Visible = root.Visible and self.GlowEnabled
            layer.Size = UDim2.new(
                root.Size.X.Scale, root.Size.X.Offset + grow * 2,
                root.Size.Y.Scale, root.Size.Y.Offset + grow * 2
            )
            layer.Position = UDim2.new(
                root.Position.X.Scale, root.Position.X.Offset - grow,
                root.Position.Y.Scale, root.Position.Y.Offset - grow
            )
        end
    end
    root:GetPropertyChangedSignal("Position"):Connect(syncGlow)
    root:GetPropertyChangedSignal("Size"):Connect(syncGlow)
    root:GetPropertyChangedSignal("Visible"):Connect(syncGlow)
    onRepaint(function()
        for _, layer in ipairs(glowLayers) do
            layer.BackgroundColor3 = COLORS.glow
        end
    end)
    syncGlow()
    function self:SetGlow(state)
        self.GlowEnabled = state and true or false
        syncGlow()
    end

    -- animowane tlo (gradient)
    local background = Instance.new("Frame")
    background.Name = "AnimatedBackground"
    background.Size = UDim2.fromScale(1, 1)
    background.BackgroundColor3 = Color3.new(1, 1, 1)
    background.BorderSizePixel = 0
    background.Active = false
    background.ZIndex = 2
    background:SetAttribute("NoTheme", true)
    background.Parent = root
    local bgCorner = Instance.new("UICorner")
    bgCorner.CornerRadius = UDim.new(0, math.floor(12 * UI.CornerScale + 0.5))
    bgCorner.Parent = background
    local gradient = Instance.new("UIGradient")
    gradient.Rotation = 135
    gradient.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.72),
        NumberSequenceKeypoint.new(1, 0.90),
    })
    gradient.Parent = background

    local function capLuminance(color, cap)
        local lum = 0.2126 * color.R + 0.7152 * color.G + 0.0722 * color.B
        if lum <= cap then
            return color
        end
        local k = cap / lum
        return Color3.new(color.R * k, color.G * k, color.B * k)
    end
    local function paintGradient()
        local h, s = COLORS.bg1:ToHSV()
        local colorful = s > 0.15
        local h2, sat2 = (h + (colorful and 0.07 or 0)) % 1, colorful and math.clamp(s * 1.15, 0.65, 1) or 0
        if COLORS.bg2 ~= COLORS.bg1 then
            local otherH, otherS = COLORS.bg2:ToHSV()
            h2 = otherH
            sat2 = colorful and math.clamp(otherS * 1.15, 0.65, 1) or 0
        end
        gradient.Color = ColorSequence.new(
            capLuminance(Color3.fromHSV(h, colorful and math.clamp(s * 1.15, 0.65, 1) or 0, colorful and 0.58 or 0.30), 0.29),
            capLuminance(Color3.fromHSV(h2, sat2, colorful and 0.40 or 0.22), 0.22)
        )
    end
    paintGradient()
    onRepaint(paintGradient)
    self.AnimatedBackground = background
    function self:SetAnimatedBg(state)
        background.Visible = state and true or false
    end

    -- opacity / blur
    local function near(a, b)
        return math.abs(a.R - b.R) < 0.004
            and math.abs(a.G - b.G) < 0.004
            and math.abs(a.B - b.B) < 0.004
    end
    local function isSurface(inst)
        if not inst:IsA("GuiObject") then
            return false
        end
        if inst == root or inst.Name == "AnimatedBackground" then
            return true
        end
        local color = inst.BackgroundColor3
        return near(color, COLORS.panel) or near(color, COLORS.row)
            or near(color, COLORS.rowHover) or near(color, COLORS.option)
    end
    local function processOpacity(inst, opacity)
        local current = inst.BackgroundTransparency
        local base = inst:GetAttribute("OpBase")
        local applied = inst:GetAttribute("OpApplied")
        if base == nil or applied == nil or math.abs(current - applied) > 0.001 then
            base = current
        end
        local newValue = base >= 1 and 1 or (1 - (1 - base) * opacity)
        inst:SetAttribute("OpBase", base)
        inst:SetAttribute("OpApplied", newValue)
        inst.BackgroundTransparency = newValue
    end
    local function handleOpacity(inst, opacity)
        if inst:IsA("GuiObject")
            and (inst:GetAttribute("OpBase") ~= nil or isSurface(inst))
        then
            pcall(processOpacity, inst, opacity)
        end
    end
    self.Opacity = 1
    function self:SetOpacity(value)
        self.Opacity = math.clamp(value or 1, 0.2, 1)
        local opacity = self.Opacity
        handleOpacity(root, opacity)
        for _, inst in ipairs(root:GetDescendants()) do
            handleOpacity(inst, opacity)
        end
        for _, child in ipairs(gui:GetChildren()) do
            if child.Name:match("^Shadow[123]$") then
                handleOpacity(child, opacity)
            end
        end
    end
    root.DescendantAdded:Connect(function(inst)
        if self.Opacity < 1 then
            task.defer(function()
                if inst.Parent then
                    handleOpacity(inst, self.Opacity)
                end
            end)
        end
    end)

    local blurEffect, blurTween
    self.Blur = 0
    local function updateBlur(instant)
        local want = (root.Visible and not self.Minimized) and self.Blur or 0
        if want <= 0 and not (blurEffect and blurEffect.Parent) then
            return
        end
        if not blurEffect or not blurEffect.Parent then
            blurEffect = Instance.new("BlurEffect")
            blurEffect.Name = "AtropineUIBlur"
            blurEffect.Size = 0
            blurEffect.Enabled = false
            blurEffect.Parent = Lighting
        end
        if blurTween then
            blurTween:Cancel()
            blurTween = nil
        end
        if want > 0 then
            blurEffect.Enabled = true
        end
        if instant then
            blurEffect.Size = want
            blurEffect.Enabled = want > 0
            return
        end
        local tween = TweenService:Create(
            blurEffect, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = want }
        )
        blurTween = tween
        tween.Completed:Connect(function(state)
            if state == Enum.PlaybackState.Completed and want <= 0 then
                blurEffect.Enabled = false
            end
        end)
        tween:Play()
    end
    function self:SetBlur(value)
        self.Blur = math.clamp(value or 0, 0, 24)
        updateBlur(false)
    end
    root:GetPropertyChangedSignal("Visible"):Connect(function()
        updateBlur(false)
    end)

    -- title bar
    local titleBar = Instance.new("Frame")
    titleBar.Name = "TitleBar"
    titleBar.Size = UDim2.new(1, 0, 0, 36)
    titleBar.BackgroundTransparency = 1
    titleBar.Active = true
    titleBar.ZIndex = 4
    titleBar.Parent = root
    self.TitleBar = titleBar

    local titleDot = Instance.new("Frame")
    titleDot.AnchorPoint = Vector2.new(0.5, 0.5)
    titleDot.Position = UDim2.new(0, 20, 0.5, 0)
    titleDot.Size = UDim2.fromOffset(10, 10)
    titleDot.BackgroundColor3 = COLORS.accent
    titleDot.BorderSizePixel = 0
    titleDot.ZIndex = 5
    titleDot.Parent = titleBar
    addCorner(titleDot, 5, true)
    onRepaint(function()
        titleDot.BackgroundColor3 = COLORS.accent
    end)

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -90, 1, 0)
    titleLabel.Position = UDim2.fromOffset(32, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Text = self.Title
    titleLabel.FontFace = FontKit.Bold
    titleLabel.TextSize = 14
    titleLabel.TextColor3 = COLORS.text
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.ZIndex = 5
    titleLabel.Parent = titleBar
    onRepaint(function()
        titleLabel.TextColor3 = COLORS.text
    end)

    if self.Subtitle then
        local subtitle = Instance.new("TextLabel")
        subtitle.AnchorPoint = Vector2.new(0, 0.5)
        subtitle.Position = UDim2.new(0, titleLabel.Position.X.Offset + FontKit.measure(
            self.Title, 14, FontKit.Bold, Vector2.new(400, 20)
        ).X + 8, 0.5, 0)
        subtitle.Size = UDim2.fromOffset(160, 16)
        subtitle.BackgroundTransparency = 1
        subtitle.Text = self.Subtitle
        subtitle.FontFace = FontKit.Medium
        subtitle.TextSize = 11
        subtitle.TextColor3 = COLORS.muted
        subtitle.TextXAlignment = Enum.TextXAlignment.Left
        subtitle.ZIndex = 5
        subtitle.Parent = titleBar
        onRepaint(function()
            subtitle.TextColor3 = COLORS.muted
        end)
    end

    local divider = Instance.new("Frame")
    divider.Size = UDim2.new(1, -24, 0, 1)
    divider.Position = UDim2.fromOffset(12, 36)
    divider.BackgroundColor3 = COLORS.border
    divider.BorderSizePixel = 0
    divider.ZIndex = 4
    divider.Parent = root
    onRepaint(function()
        divider.BackgroundColor3 = COLORS.border
    end)

    local closeButton = makeIconButton(titleBar, -22, "✕", true)
    local minimizeButton = makeIconButton(titleBar, -50, "−", false)
    attachTooltip(closeButton, "Zamknij UI.")
    attachTooltip(minimizeButton, "Zwin / rozwin panel.")

    -- content + sidebar
    local content = Instance.new("Frame")
    content.Name = "Content"
    content.AnchorPoint = Vector2.new(1, 0)
    content.Position = UDim2.new(1, 0, 0, 37)
    content.Size = UDim2.new(0, self.Width, 1, -37)
    content.BackgroundTransparency = 1
    content.ZIndex = 3
    content.Parent = root
    self.Content = content

    local sidebar = Instance.new("Frame")
    sidebar.Name = "Sidebar"
    sidebar.Position = UDim2.fromOffset(0, 37)
    sidebar.Size = UDim2.new(0, self.SidebarWidth, 1, -37)
    sidebar.BackgroundTransparency = 1
    sidebar.ClipsDescendants = true
    sidebar.ZIndex = 3
    sidebar.Parent = root
    self.Sidebar = sidebar

    local tabPill = Instance.new("Frame")
    tabPill.Name = "TabPill"
    tabPill.Position = UDim2.new(0, 6, 0, 8)
    tabPill.Size = UDim2.new(1, -12, 0, 38)
    tabPill.BackgroundColor3 = COLORS.pill
    tabPill.BackgroundTransparency = 0.15
    tabPill.BorderSizePixel = 0
    tabPill.Active = false
    tabPill.ZIndex = 3
    tabPill:SetAttribute("NoTheme", true)
    tabPill.Parent = sidebar
    addCorner(tabPill, 8)
    local pillGradient = Instance.new("UIGradient")
    pillGradient.Rotation = 135
    pillGradient.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.15),
        NumberSequenceKeypoint.new(1, 0.22),
    })
    pillGradient.Color = ColorSequence.new(
        COLORS.pill:Lerp(Color3.new(0, 0, 0), 0.55),
        COLORS.pill
    )
    pillGradient.Parent = tabPill
    self.TabPill = tabPill
    onRepaint(function()
        pillGradient.Color = ColorSequence.new(
            COLORS.pill:Lerp(Color3.new(0, 0, 0), 0.55),
            COLORS.pill
        )
    end)

    local tabList = Instance.new("Frame")
    tabList.Name = "TabList"
    tabList.Position = UDim2.fromOffset(6, 8)
    tabList.Size = UDim2.new(1, -12, 0, 380)
    tabList.BackgroundTransparency = 1
    tabList.ZIndex = 3
    tabList.Parent = sidebar
    local tabLayout = Instance.new("UIListLayout")
    tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabLayout.Padding = UDim.new(0, 4)
    tabLayout.Parent = tabList
    self.TabList = tabList

    -- przycisk zwijania sidebaru
    local collapseButton = Instance.new("TextButton")
    collapseButton.Name = "SidebarToggle"
    collapseButton.AnchorPoint = Vector2.new(0, 1)
    collapseButton.Position = UDim2.new(0, 6, 1, -6)
    collapseButton.Size = UDim2.fromOffset(30, 30)
    collapseButton.BackgroundColor3 = COLORS.row
    collapseButton.BorderSizePixel = 0
    collapseButton.AutoButtonColor = false
    collapseButton.Text = "‹"
    collapseButton.FontFace = FontKit.Bold
    collapseButton.TextSize = 18
    collapseButton.TextColor3 = COLORS.muted
    collapseButton.ZIndex = 5
    collapseButton.Parent = sidebar
    addCorner(collapseButton, 6)
    addPressEffect(collapseButton)
    self.CollapseButton = collapseButton
    onRepaint(function()
        collapseButton.BackgroundColor3 = COLORS.row
        collapseButton.TextColor3 = COLORS.muted
    end)
    collapseButton.MouseEnter:Connect(function()
        TweenService:Create(collapseButton, TWEEN_FAST, {
            BackgroundColor3 = COLORS.rowHover,
            TextColor3 = COLORS.text,
        }):Play()
    end)
    collapseButton.MouseLeave:Connect(function()
        TweenService:Create(collapseButton, TWEEN_FAST, {
            BackgroundColor3 = COLORS.row,
            TextColor3 = COLORS.muted,
        }):Play()
    end)

    --=========================================================
    -- ZAKLADKI
    --=========================================================
    function self:Tab(name, opts)
        opts = opts or {}
        local page = Instance.new("ScrollingFrame")
        page.Name = name .. "Page"
        page.Position = UDim2.fromOffset(0, 0)
        page.Size = UDim2.new(1, 0, 1, -6)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.Visible = false
        page.ZIndex = 3
        page.ScrollingDirection = Enum.ScrollingDirection.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.ScrollBarThickness = 3
        page.ScrollBarImageColor3 = COLORS.accent
        page.ScrollBarImageTransparency = 0.3
        page.ClipsDescendants = true
        page.Parent = content
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Padding = UDim.new(0, 4)
        layout.Parent = page
        local padding = Instance.new("UIPadding")
        padding.PaddingTop = UDim.new(0, 8)
        padding.PaddingLeft = UDim.new(0, 12)
        padding.PaddingRight = UDim.new(0, 12)
        padding.PaddingBottom = UDim.new(0, 8)
        padding.Parent = page
        onRepaint(function()
            page.ScrollBarImageColor3 = COLORS.accent
        end)

        local index = #self._tabs + 1
        local button = Instance.new("TextButton")
        button.Name = name .. "Tab"
        button.LayoutOrder = index
        button.Size = UDim2.new(1, 0, 0, 38)
        button.BackgroundColor3 = COLORS.accent
        button.BackgroundTransparency = 1
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.Text = ""
        button.ZIndex = 4
        button.Parent = tabList
        addCorner(button, 6)
        addPressEffect(button)

        local icon
        if opts.Icon then
            icon = Instance.new("ImageLabel")
            icon.Name = "Icon"
            icon.AnchorPoint = Vector2.new(0, 0.5)
            icon.Position = UDim2.new(0, 14, 0.5, 0)
            icon.Size = UDim2.fromOffset(18, 18)
            icon.BackgroundTransparency = 1
            icon.Image = opts.Icon
            icon.ImageColor3 = COLORS.muted
            icon.ZIndex = 5
            icon.Parent = button
        end

        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.Position = UDim2.fromOffset(icon and 42 or 16, 0)
        label.Size = UDim2.new(1, -(icon and 52 or 26), 1, 0)
        label.BackgroundTransparency = 1
        label.Text = opts.Label or name
        label.FontFace = FontKit.SemiBold
        label.TextSize = 13
        label.TextColor3 = COLORS.muted
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.ZIndex = 5
        label.Parent = button

        local tab = {
            Name = name,
            Text = opts.Label or name,
            Page = page,
            Button = button,
            Index = index,
            Icon = icon,
        }
        self._tabs[index] = tab
        self._pages[name] = page

        local function paint(active)
            label.TextColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted
            if icon then
                icon.ImageColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted
            end
            button.BackgroundTransparency = 1
        end
        onRepaint(function()
            paint(self.ActiveTab == tab)
        end)

        button.MouseEnter:Connect(function()
            if self.ActiveTab ~= tab then
                TweenService:Create(label, TWEEN_FAST, {
                    TextColor3 = COLORS.text,
                }):Play()
                if icon then
                    TweenService:Create(icon, TWEEN_FAST, {
                        ImageColor3 = COLORS.text,
                    }):Play()
                end
                TweenService:Create(button, TWEEN_FAST, {
                    BackgroundTransparency = 0.94,
                }):Play()
            end
        end)
        button.MouseLeave:Connect(function()
            if self.ActiveTab ~= tab then
                paint(false)
                TweenService:Create(button, TWEEN_FAST, {
                    BackgroundTransparency = 1,
                }):Play()
            end
        end)
        button.Activated:Connect(function()
            self:SelectTab(name)
        end)

        if index == 1 then
            self:SelectTab(name, true)
        end
        return tab
    end

    function self:SelectTab(name, instant)
        local tab = (type(name) == "table") and name or nil
        if not tab then
            for _, candidate in ipairs(self._tabs) do
                if candidate.Name == name or candidate.Text == name then
                    tab = candidate
                    break
                end
            end
        end
        if not tab or self.ActiveTab == tab then
            if instant and tab then
                self.ActiveTab = tab
            end
            return
        end
        self.ActiveTab = tab
        if self._openDropdown then
            self._openDropdown:Close()
        end
        for _, candidate in ipairs(self._tabs) do
            local active = candidate == tab
            candidate.Page.Visible = active
            candidate.Button.TextColor3 = active
                and Color3.fromRGB(255, 255, 255) or COLORS.muted
            local tabLabel = candidate.Button:FindFirstChild("Label")
            local tabIcon = candidate.Button:FindFirstChild("Icon")
            if tabLabel then
                TweenService:Create(tabLabel, TWEEN_FAST, {
                    TextColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted,
                }):Play()
            end
            if tabIcon then
                TweenService:Create(tabIcon, TWEEN_FAST, {
                    ImageColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted,
                }):Play()
            end
        end
        local target = UDim2.new(0, 6, 0, 8 + (tab.Index - 1) * 42)
        if instant then
            tabPill.Position = target
        else
            TweenService:Create(tabPill, TweenInfo.new(0.3, Enum.EasingStyle.Quint,
                Enum.EasingDirection.Out), { Position = target }):Play()
        end
        if not instant then
            tab.Page.Position = UDim2.fromOffset(8, 0)
            TweenService:Create(tab.Page, TweenInfo.new(0.18, Enum.EasingStyle.Quad,
                Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
        end
    end

    --=========================================================
    -- ZWIJANIE SIDEBARU
    --=========================================================
    local collapseInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    function self:SetSidebarCollapsed(collapsed, instant)
        collapsed = collapsed and true or false
        self.SidebarCollapsed = collapsed
        local width = collapsed and self.SidebarCollapsedWidth or self.SidebarWidth
        local sidebarSize = UDim2.new(0, width, 1, -37)
        local panelSize = UDim2.fromOffset(self.Width + width, root.Size.Y.Offset)
        local rotation = collapsed and 180 or 0
        local function applyLabels()
            for _, tab in ipairs(self._tabs) do
                local label = tab.Button:FindFirstChild("Label")
                local icon = tab.Button:FindFirstChild("Icon")
                if icon then
                    -- jest ikona: w trybie zwinietym tylko ikona
                    if label then
                        label.Visible = not collapsed
                    end
                    icon.Position = collapsed
                        and UDim2.new(0.5, 0, 0.5, 0)
                        or UDim2.new(0, 14, 0.5, 0)
                    icon.AnchorPoint = collapsed and Vector2.new(0.5, 0.5)
                        or Vector2.new(0, 0.5)
                elseif label then
                    -- brak ikony: w trybie zwinietym pokaz pierwsza litere
                    label.Visible = true
                    label.Text = collapsed and string.sub(tab.Text, 1, 1) or tab.Text
                    label.Position = collapsed and UDim2.new(0, 0, 0, 0)
                        or UDim2.fromOffset(16, 0)
                    label.Size = collapsed and UDim2.new(1, 0, 1, 0)
                        or UDim2.new(1, -26, 1, 0)
                    label.TextXAlignment = collapsed
                        and Enum.TextXAlignment.Center
                        or Enum.TextXAlignment.Left
                end
            end
        end
        if instant then
            sidebar.Size = sidebarSize
            root.Size = panelSize
            collapseButton.Rotation = rotation
            applyLabels()
            return
        end
        TweenService:Create(sidebar, collapseInfo, { Size = sidebarSize }):Play()
        TweenService:Create(root, collapseInfo, { Size = panelSize }):Play()
        TweenService:Create(collapseButton, collapseInfo, { Rotation = rotation }):Play()
        applyLabels()
    end
    collapseButton.Activated:Connect(function()
        self:SetSidebarCollapsed(not self.SidebarCollapsed)
    end)

    --=========================================================
    -- MINIMIZE / WIDOCZNOSC / DRAG
    --=========================================================
    local function setMinimized(state, instant)
        state = state and true or false
        if self.Minimized == state then
            return
        end
        self.Minimized = state
        if state then
            if self._openDropdown then
                self._openDropdown:Close()
            end
            if self._colorPopup then
                self._colorPopup:Close()
            end
        end
        local target = UDim2.fromOffset(root.Size.X.Offset, state and 37 or self.Height)
        if state then
            sidebar.Visible = false
            content.Visible = false
            divider.Visible = false
        end
        local function done()
            updateBlur(true)
        end
        if instant then
            root.Size = target
            if not state then
                sidebar.Visible = true
                content.Visible = true
                divider.Visible = true
                self:SelectTab(self.ActiveTab, true)
            end
            done()
            return
        end
        local tween = TweenService:Create(root,
            TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
            { Size = target })
        tween.Completed:Connect(function()
            if not state then
                sidebar.Visible = true
                content.Visible = true
                divider.Visible = true
                self:SelectTab(self.ActiveTab, true)
            end
            done()
        end)
        tween:Play()
        updateBlur(false)
    end
    function self:SetMinimized(state, instant)
        setMinimized(state, instant)
    end
    minimizeButton.Activated:Connect(function()
        setMinimized(not self.Minimized)
    end)

    local dragging = false
    local dragStart, startPos
    local lastClickTime, lastClickPos = 0, nil
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            local now = os.clock()
            local pos = Vector2.new(input.Position.X, input.Position.Y)
            if lastClickPos
                and now - lastClickTime <= 0.35
                and (pos - lastClickPos).Magnitude <= 8
            then
                lastClickTime, lastClickPos = 0, nil
                dragging = false
                setMinimized(not self.Minimized)
                return
            end
            lastClickTime, lastClickPos = now, pos
            dragging = true
            if self._openDropdown then
                self._openDropdown:Close()
            end
            dragStart = input.Position
            startPos = root.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    local viewport = workspace.CurrentCamera
                        and workspace.CurrentCamera.ViewportSize
                        or Vector2.new(1920, 1080)
                    local x = math.clamp(root.Position.X.Offset, 0,
                        math.max(0, viewport.X - root.Size.X.Offset))
                    local y = math.clamp(root.Position.Y.Offset, 0,
                        math.max(0, viewport.Y - root.Size.Y.Offset))
                    root.Position = UDim2.fromOffset(x, y)
                    self.Options.X, self.Options.Y = x, y
                end
            end)
        end
    end)
    local dragConnection = UserInputService.InputChanged:Connect(function(input)
        if dragging
            and (input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch)
        then
            local delta = input.Position - dragStart
            root.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
    self._connections[#self._connections + 1] = dragConnection

    function self:SetVisible(state)
        self.Visible = state and true or false
        root.Visible = self.Visible
        if self._notifyContainer then
            self._notifyContainer.Visible = self.Visible
        end
        if not self.Visible then
            if self._openDropdown then
                self._openDropdown:Close()
            end
            if self._colorPopup then
                self._colorPopup:Close()
            end
            if tooltipFrame then
                tooltipFrame.Visible = false
            end
        end
        updateBlur(false)
    end
    function self:ToggleVisibility()
        self:SetVisible(not self.Visible)
    end
    closeButton.Activated:Connect(function()
        self:SetVisible(false)
        if self.Options.OnClose then
            task.defer(self.Options.OnClose)
        end
    end)

    local keyConnection = UserInputService.InputBegan:Connect(function(input, processed)
        if processed or activeCaptures > 0 then
            return
        end
        if self.ToggleKey and input.KeyCode == self.ToggleKey then
            self:ToggleVisibility()
        elseif self.ShowKey and input.KeyCode == self.ShowKey then
            self:SetVisible(true)
        end
    end)
    self._connections[#self._connections + 1] = keyConnection

    function self:Destroy()
        for _, connection in ipairs(self._connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        if blurEffect then
            blurEffect:Destroy()
            blurEffect = nil
        end
        for index, candidate in ipairs(knownGuis) do
            if candidate == gui then
                table.remove(knownGuis, index)
                break
            end
        end
        gui:Destroy()
        self.Destroyed = true
    end

    --=========================================================
    -- API POMOCNICZE OKNA
    --=========================================================
    function self:SetTheme(name)
        if not THEMES[name] then
            return false
        end
        self.ThemeName = name
        return applyTheme(name, true)
    end

    function self:SetAccent(color)
        THEMES.Custom = buildCustomTheme(color)
        self.ThemeName = "Custom"
        applyTheme("Custom", true)
    end

    function self:GetTheme()
        return self.ThemeName
    end

    -- dzwieki na przyciskach (nowe i istniejace)
    gui.DescendantAdded:Connect(bindButtonSounds)
    for _, inst in ipairs(gui:GetDescendants()) do
        bindButtonSounds(inst)
    end

    -- powiadomienia (funkcja dopisana w czesci 2)
    self:_InitNotify()

    return self
end

UI.attachTooltip = attachTooltip
UI.addCorner = addCorner

--=========================================================================
-- KOMPONENTY
--=========================================================================
local function registerFlag(window, handle, flag, kind)
    if type(flag) == "string" and flag ~= "" and window and window._flags then
        window._flags[flag] = { handle = handle, kind = kind }
    end
end

-- ---------------------------------------------------------------- SECTION
function UI:Section(parent, text, order)
    local frame = resolveParent(parent)
    order = autoOrder(frame, order)

    -- wrapper: trzyma naglowek + kontener na kontrolki razem, zeby nic nie nachodzilo
    local container = Instance.new("Frame")
    container.Name = "Section_" .. text
    container.LayoutOrder = order
    container.Size = UDim2.new(1, 0, 0, 0)
    container.AutomaticSize = Enum.AutomaticSize.Y
    container.BackgroundTransparency = 1
    container.BorderSizePixel = 0
    container.ZIndex = 3
    container.Parent = frame

    local containerLayout = Instance.new("UIListLayout")
    containerLayout.SortOrder = Enum.SortOrder.LayoutOrder
    containerLayout.Padding = UDim.new(0, 4)
    containerLayout.Parent = container

    local holder = Instance.new("Frame")
    holder.Name = "Header"
    holder.LayoutOrder = 0
    holder.Size = UDim2.new(1, 0, 0, 24)
    holder.BackgroundTransparency = 1
    holder.BorderSizePixel = 0
    holder.ZIndex = 3
    holder.Parent = container

    local dot = Instance.new("Frame")
    dot.AnchorPoint = Vector2.new(0, 0.5)
    dot.Position = UDim2.new(0, 4, 0.5, 2)
    dot.Size = UDim2.fromOffset(3, 10)
    dot.BackgroundColor3 = COLORS.section
    dot.BorderSizePixel = 0
    dot.ZIndex = 4
    dot.Parent = holder
    addCorner(dot, 2)

    local upper = string.upper(text)
    local textWidth = FontKit.measure(upper, 11, FontKit.Bold, Vector2.new(300, 20)).X

    local label = Instance.new("TextLabel")
    label.AnchorPoint = Vector2.new(0, 0.5)
    label.Position = UDim2.new(0, 14, 0.5, 2)
    label.Size = UDim2.fromOffset(textWidth + 4, 16)
    label.BackgroundTransparency = 1
    label.FontFace = FontKit.Bold
    label.TextSize = 11
    label.Text = upper
    label.TextColor3 = COLORS.section
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 4
    label.Parent = holder

    local line = Instance.new("Frame")
    line.AnchorPoint = Vector2.new(0, 0.5)
    line.Position = UDim2.new(0, 14 + textWidth + 10, 0.5, 2)
    line.Size = UDim2.new(1, -(14 + textWidth + 10), 0, 1)
    line.BackgroundColor3 = COLORS.border
    line.BorderSizePixel = 0
    line.ZIndex = 4
    line.Parent = holder

    -- tutaj lądują kontrolki
    local content = Instance.new("Frame")
    content.Name = "Content"
    content.LayoutOrder = 1
    content.Size = UDim2.new(1, 0, 0, 0)
    content.AutomaticSize = Enum.AutomaticSize.Y
    content.BackgroundTransparency = 1
    content.BorderSizePixel = 0
    content.ZIndex = 3
    content.Parent = container

    local contentLayout = Instance.new("UIListLayout")
    contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
    contentLayout.Padding = UDim.new(0, 4)
    contentLayout.Parent = content

    onRepaint(function()
        dot.BackgroundColor3 = COLORS.section
        label.TextColor3 = COLORS.section
        line.BackgroundColor3 = COLORS.border
    end)
    return { Header = holder, Content = content, Frame = container }
end

-- ------------------------------------------------------------------ GROUP
function UI:Group(parent, text, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local initiallyOpen = options.Open ~= false

    local container = Instance.new("Frame")
    container.Name = text .. "Group"
    container.LayoutOrder = order
    container.Size = UDim2.new(1, 0, 0, 0)
    container.AutomaticSize = Enum.AutomaticSize.Y
    container.BackgroundColor3 = COLORS.row
    container.BorderSizePixel = 0
    container.ZIndex = 3
    container.Parent = frame
    addCorner(container, 6)
    addDepth(container)

    local containerPad = Instance.new("UIPadding")
    containerPad.PaddingTop = UDim.new(0, 4)
    containerPad.PaddingBottom = UDim.new(0, 4)
    containerPad.PaddingLeft = UDim.new(0, 4)
    containerPad.PaddingRight = UDim.new(0, 4)
    containerPad.Parent = container

    local containerLayout = Instance.new("UIListLayout")
    containerLayout.SortOrder = Enum.SortOrder.LayoutOrder
    containerLayout.Padding = UDim.new(0, 4)
    containerLayout.Parent = container

    local header = Instance.new("TextButton")
    header.Name = "GroupHeader"
    header.LayoutOrder = 0
    header.Size = UDim2.new(1, 0, 0, 30)
    header.BackgroundColor3 = COLORS.row
    header.BackgroundTransparency = 1
    header.BorderSizePixel = 0
    header.AutoButtonColor = false
    header.Text = ""
    header.ZIndex = 4
    header.Parent = container
    addCorner(header, 6)
    addPressEffect(header)

    local accentBar = Instance.new("Frame")
    accentBar.Name = "Accent"
    accentBar.AnchorPoint = Vector2.new(0, 0.5)
    accentBar.Position = UDim2.new(0, 7, 0.5, 0)
    accentBar.Size = UDim2.fromOffset(3, 14)
    accentBar.BackgroundColor3 = COLORS.section
    accentBar.BorderSizePixel = 0
    accentBar.ZIndex = 5
    accentBar.Parent = header
    addCorner(accentBar, 2)

    local headerLabel = Instance.new("TextLabel")
    headerLabel.Size = UDim2.new(1, -40, 1, 0)
    headerLabel.Position = UDim2.fromOffset(16, 0)
    headerLabel.BackgroundTransparency = 1
    headerLabel.FontFace = FontKit.Bold
    headerLabel.TextSize = 14
    headerLabel.Text = text
    headerLabel.TextColor3 = COLORS.text
    headerLabel.TextXAlignment = Enum.TextXAlignment.Left
    headerLabel.ZIndex = 5
    headerLabel.Parent = header

    local chevron = Instance.new("TextLabel")
    chevron.AnchorPoint = Vector2.new(1, 0.5)
    chevron.Position = UDim2.new(1, -12, 0.5, 0)
    chevron.Size = UDim2.fromOffset(18, 18)
    chevron.BackgroundTransparency = 1
    chevron.FontFace = FontKit.Bold
    chevron.TextSize = 13
    chevron.Text = "▾"
    chevron.TextColor3 = COLORS.muted
    chevron.ZIndex = 5
    chevron.Parent = header

    local content = Instance.new("Frame")
    content.Name = "GroupContent"
    content.LayoutOrder = 1
    content.Size = UDim2.new(1, 0, 0, 0)
    content.AutomaticSize = Enum.AutomaticSize.Y
    content.BackgroundTransparency = 1
    content.Visible = initiallyOpen
    content.ZIndex = 3
    content.Parent = container

    local contentLayout = Instance.new("UIListLayout")
    contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
    contentLayout.Padding = UDim.new(0, 4)
    contentLayout.Parent = content

    local function applyPad(open)
        local pad = UDim.new(0, open and 4 or 0)
        containerPad.PaddingTop = pad
        containerPad.PaddingBottom = pad
        containerPad.PaddingLeft = pad
        containerPad.PaddingRight = pad
    end

    local function setIndicator(open)
        accentBar.Size = UDim2.fromOffset(3, open and 20 or 8)
        accentBar.BackgroundColor3 = open and COLORS.section or COLORS.muted
        headerLabel.Position = UDim2.fromOffset(open and 20 or 16, 0)
        chevron.Rotation = open and 0 or -90
    end
    setIndicator(initiallyOpen)
    applyPad(initiallyOpen)

    local group = {
        Frame = container,
        Content = content,
    }
    local function setOpen(open, instant)
        open = open and true or false
        content.Visible = open
        setIndicator(open)
        applyPad(open)
        if not instant then
            chevron.Rotation = open and 0 or -90
        end
    end
    function group:SetOpen(open, instant)
        setOpen(open, instant)
    end
    function group:IsOpen()
        return content.Visible
    end
    header.Activated:Connect(function()
        setOpen(not content.Visible)
    end)
    header.MouseEnter:Connect(function()
        TweenService:Create(container, TWEEN_FAST, {
            BackgroundColor3 = COLORS.rowHover,
        }):Play()
    end)
    header.MouseLeave:Connect(function()
        TweenService:Create(container, TWEEN_FAST, {
            BackgroundColor3 = COLORS.row,
        }):Play()
    end)

    onRepaint(function()
        container.BackgroundColor3 = COLORS.row
        headerLabel.TextColor3 = COLORS.text
        accentBar.BackgroundColor3 = content.Visible and COLORS.section or COLORS.muted
        chevron.TextColor3 = COLORS.muted
        header.BackgroundColor3 = COLORS.row
    end)
    return group
end

-- ----------------------------------------------------------------- TOGGLE
function UI:Toggle(parent, text, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local compact = options.Compact
    local trackW, trackH = compact and 28 or 34, compact and 14 or 18
    local knobSize, knobPad = compact and 10 or 12, compact and 2 or 3
    local knobOnPos = UDim2.new(1, -(knobSize + knobPad), 0.5, 0)
    local knobOffPos = UDim2.new(0, knobPad, 0.5, 0)

    local button = Instance.new("TextButton")
    button.Name = text .. "Toggle"
    button:SetAttribute("UiToggle", true)
    button.LayoutOrder = order
    button.Size = UDim2.new(1, 0, 0, compact and 24 or 30)
    button.BackgroundColor3 = COLORS.row
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Text = ""
    button.ZIndex = 3
    button.Parent = frame
    addCorner(button, 6)
    addDepth(button)
    addHover(button)
    addPressEffect(button)
    if options.Tooltip then
        attachTooltip(button, options.Tooltip)
    end

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, compact and -48 or -60, 1, 0)
    label.Position = UDim2.fromOffset(compact and 9 or 12, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.FontFace = FontKit.Medium
    label.TextSize = compact and 12 or 14
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 4
    label.Parent = button

    local checkbox = Instance.new("Frame")
    checkbox.Name = "Checkbox"
    checkbox.AnchorPoint = Vector2.new(1, 0.5)
    checkbox.Position = UDim2.new(1, compact and -7 or -9, 0.5, 0)
    checkbox.Size = UDim2.fromOffset(trackW, trackH)
    checkbox.BackgroundColor3 = COLORS.switchOff
    checkbox.BorderSizePixel = 0
    checkbox.ZIndex = 4
    checkbox.Parent = button
    addCorner(checkbox, math.floor(trackH / 2), true)

    local checkboxStroke = Instance.new("UIStroke")
    checkboxStroke.Color = COLORS.border
    checkboxStroke.Thickness = 1
    checkboxStroke.Transparency = 0.5
    checkboxStroke.Parent = checkbox

    local knob = Instance.new("Frame")
    knob.Name = "Knob"
    knob.AnchorPoint = Vector2.new(0, 0.5)
    knob.Position = knobOffPos
    knob.Size = UDim2.fromOffset(knobSize, knobSize)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.ZIndex = 5
    knob.Parent = checkbox
    addCorner(knob, math.floor(knobSize / 2), true)

    local state = options.Default and true or false
    local function set(value, instant, silent)
        state = value and true or false
        local knobPos = state and knobOnPos or knobOffPos
        local trackColor = state and COLORS.toggle or COLORS.switchOff
        if instant then
            checkbox.BackgroundColor3 = trackColor
            knob.Position = knobPos
            label.TextColor3 = state and COLORS.text or COLORS.muted
        else
            local slide = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
            TweenService:Create(checkbox, TWEEN_FAST, { BackgroundColor3 = trackColor }):Play()
            TweenService:Create(knob, slide, { Position = knobPos }):Play()
            label.TextColor3 = state and COLORS.text or COLORS.muted
        end
        if not silent and options.OnChanged then
            task.defer(function()
                options.OnChanged(state)
            end)
        end
    end

    button.Activated:Connect(function()
        playUiSound(state and "off" or "on")
        set(not state)
    end)

    onRepaint(function()
        button.BackgroundColor3 = COLORS.row
        checkbox.BackgroundColor3 = state and COLORS.toggle or COLORS.switchOff
        checkboxStroke.Color = COLORS.border
        knob.Position = state and knobOnPos or knobOffPos
        label.TextColor3 = state and COLORS.text or COLORS.muted
    end)
    set(options.Default, true, true)

    local handle = {
        Button = button,
        Row = button,
        Label = label,
    }
    function handle:Set(value, instant)
        set(value, instant)
    end
    function handle:Get()
        return state
    end
    function handle:Toggle()
        set(not state)
    end
    function handle:SetText(value)
        label.Text = value
    end
    registerFlag(self, handle, options.Flag, "toggle")
    return handle
end

-- ----------------------------------------------------------------- SLIDER
function UI:Slider(parent, text, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local min = options.Min or 0
    local max = options.Max or 100
    local step = options.Step or 1
    local value = math.clamp(options.Default or min, min, max)
    local format = options.Format or function(v)
        return tostring(v)
    end
    local KNOB_IDLE = UDim2.fromOffset(10, 14)
    local KNOB_HELD = UDim2.fromOffset(14, 20)

    local row = Instance.new("Frame")
    row.Name = text:gsub("%s", "") .. "Row"
    row.LayoutOrder = order
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundColor3 = COLORS.row
    row.BorderSizePixel = 0
    row.ZIndex = 3
    row.Parent = frame
    addCorner(row, 6)
    addHover(row)
    if options.Tooltip then
        attachTooltip(row, options.Tooltip)
    end

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, 112, 1, 0)
    label.Position = UDim2.fromOffset(10, 0)
    label.BackgroundTransparency = 1
    label.FontFace = FontKit.Medium
    label.TextSize = 12
    label.TextColor3 = COLORS.text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Text = text
    label.ZIndex = 4
    label.Parent = row

    local track = Instance.new("Frame")
    track.Name = "Track"
    track.AnchorPoint = Vector2.new(0, 0.5)
    track.Position = UDim2.new(0, 126, 0.5, 0)
    track.Size = UDim2.new(1, -184, 0, 6)
    track.BackgroundColor3 = COLORS.panel
    track.BorderSizePixel = 0
    track.ZIndex = 4
    track.Parent = row
    addCorner(track, 3)

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = COLORS.slider
    fill.BorderSizePixel = 0
    fill.ZIndex = 5
    fill.Parent = track
    addCorner(fill, 3)

    local knob = Instance.new("Frame")
    knob.Name = "Knob"
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.fromScale(0, 0.5)
    knob.Size = KNOB_IDLE
    knob.BackgroundColor3 = COLORS.text
    knob.BorderSizePixel = 0
    knob.ZIndex = 6
    knob.Parent = track
    addCorner(knob, 3)

    local valueLabel = Instance.new("TextLabel")
    valueLabel.Name = "Value"
    valueLabel.AnchorPoint = Vector2.new(1, 0.5)
    valueLabel.Position = UDim2.new(1, -8, 0.5, 0)
    valueLabel.Size = UDim2.fromOffset(44, 22)
    valueLabel.BackgroundTransparency = 1
    valueLabel.FontFace = FontKit.SemiBold
    valueLabel.TextSize = 12
    valueLabel.TextColor3 = COLORS.text
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.ZIndex = 4
    valueLabel.Parent = row

    local function show()
        local rel = (max > min) and (value - min) / (max - min) or 0
        fill.Size = UDim2.new(rel, 0, 1, 0)
        knob.Position = UDim2.new(rel, 0, 0.5, 0)
        valueLabel.Text = format(value)
    end

    local function apply(newValue, silent)
        newValue = math.clamp(math.floor(newValue / step + 0.5) * step, min, max)
        newValue = math.floor(newValue * 1000 + 0.5) / 1000
        local changed = newValue ~= value
        value = newValue
        show()
        if not silent and options.OnChanged then
            options.OnChanged(value, false)
        end
        return changed
    end

    local function fromInput(x)
        local rel = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
        apply(min + math.clamp(rel, 0, 1) * (max - min), true)
    end

    local dragging, dragInput, moveConn, endConn = false, nil, nil, nil
    local function stopDrag()
        if not dragging then
            return
        end
        dragging, dragInput = false, nil
        if moveConn then
            moveConn:Disconnect()
            moveConn = nil
        end
        if endConn then
            endConn:Disconnect()
            endConn = nil
        end
        TweenService:Create(knob, TWEEN_FAST, { Size = KNOB_IDLE }):Play()
        if options.OnChanged then
            options.OnChanged(value, true)
        end
    end

    local hit = Instance.new("Frame")
    hit.Name = "Hit"
    hit.Position = UDim2.new(0, 122, 0, 0)
    hit.Size = UDim2.new(1, -178, 1, 0)
    hit.BackgroundTransparency = 1
    hit.BorderSizePixel = 0
    hit.Active = true
    hit.ZIndex = 8
    hit.Parent = row

    hit.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch
        then
            return
        end
        fromInput(input.Position.X)
        if dragging then
            return
        end
        dragging, dragInput = true, input
        TweenService:Create(knob, TWEEN_FAST, { Size = KNOB_HELD }):Play()
        moveConn = UserInputService.InputChanged:Connect(function(changed)
            if not dragging then
                return
            end
            if dragInput.UserInputType == Enum.UserInputType.MouseButton1
                and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
            then
                stopDrag()
                return
            end
            if changed.UserInputType == Enum.UserInputType.MouseMovement
                or changed == dragInput
            then
                fromInput(changed.Position.X)
            end
        end)
        endConn = UserInputService.InputEnded:Connect(function(ended)
            if ended == dragInput
                or (dragInput.UserInputType == Enum.UserInputType.MouseButton1
                    and ended.UserInputType == Enum.UserInputType.MouseButton1)
            then
                stopDrag()
            end
        end)
    end)

    onRepaint(function()
        row.BackgroundColor3 = COLORS.row
        label.TextColor3 = COLORS.text
        valueLabel.TextColor3 = COLORS.text
        track.BackgroundColor3 = COLORS.panel
        fill.BackgroundColor3 = COLORS.slider
        knob.BackgroundColor3 = COLORS.text
    end)
    show()

    local handle = {
        Row = row,
        Fill = fill,
        Knob = knob,
        ValueLabel = valueLabel,
    }
    function handle:Set(newValue, silent)
        return apply(newValue, silent)
    end
    function handle:Get()
        return value
    end
    registerFlag(self, handle, options.Flag, "slider")
    return handle
end

-- ----------------------------------------------------------------- BUTTON
function UI:Button(parent, text, callback, options)
    if type(callback) == "table" and options == nil then
        options = callback
        callback = options.OnClick
    end
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)

    local button = Instance.new("TextButton")
    button.Name = text .. "Button"
    button.LayoutOrder = order
    button.Size = UDim2.new(1, 0, 0, 30)
    button.BackgroundColor3 = COLORS.row
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Text = ""
    button.ZIndex = 3
    button.Parent = frame
    addCorner(button, 6)
    addDepth(button)
    addHover(button)
    addPressEffect(button)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -32, 1, 0)
    label.Position = UDim2.fromOffset(12, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.FontFace = FontKit.Medium
    label.TextSize = 14
    label.TextColor3 = COLORS.text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 4
    label.Parent = button

    local arrow = Instance.new("TextLabel")
    arrow.AnchorPoint = Vector2.new(1, 0.5)
    arrow.Position = UDim2.new(1, -12, 0.5, 0)
    arrow.Size = UDim2.fromOffset(14, 14)
    arrow.BackgroundTransparency = 1
    arrow.Text = options.Arrow or "›"
    arrow.FontFace = FontKit.Bold
    arrow.TextSize = 14
    arrow.TextColor3 = COLORS.muted
    arrow.ZIndex = 4
    arrow.Parent = button

    if options.Tooltip then
        attachTooltip(button, options.Tooltip)
    end

    button.Activated:Connect(function()
        if options.OnClick then
            task.defer(options.OnClick)
        elseif callback then
            task.defer(callback)
        end
    end)

    onRepaint(function()
        button.BackgroundColor3 = COLORS.row
        label.TextColor3 = options.AccentText and COLORS.accent or COLORS.text
        arrow.TextColor3 = COLORS.muted
    end)

    local handle = {
        Button = button,
        Row = button,
        Label = label,
    }
    function handle:SetText(value)
        label.Text = value
    end
    return handle
end

-- ------------------------------------------------------------------ LABEL
function UI:Label(parent, text, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local wrapped = options.Wrapped

    local label = Instance.new("TextLabel")
    label.Name = "Label"
    label.LayoutOrder = order
    label.Size = UDim2.new(1, 0, 0, wrapped and 0 or 20)
    if wrapped then
        label.AutomaticSize = Enum.AutomaticSize.Y
    end
    label.BackgroundTransparency = 1
    label.FontFace = options.Bold and FontKit.Bold or FontKit.Medium
    label.TextSize = options.Size or 13
    label.Text = text
    label.TextColor3 = options.Color or COLORS.muted
    label.TextXAlignment = options.Center and Enum.TextXAlignment.Center
        or Enum.TextXAlignment.Left
    label.TextWrapped = wrapped and true or false
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.ZIndex = 4
    label.Parent = frame

    local baseColor = options.Color
    onRepaint(function()
        label.TextColor3 = baseColor or COLORS.muted
    end)

    local handle = { Row = label, Label = label }
    function handle:SetText(value)
        label.Text = value
    end
    return handle
end

-- --------------------------------------------------------------- DROPDOWN
function UI:Dropdown(parent, text, items, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local entries = {}
    for index, item in ipairs(items or {}) do
        if type(item) == "table" then
            entries[index] = {
                Text = tostring(item.Text or item.Value),
                Value = item.Value ~= nil and item.Value or item.Text,
            }
        else
            entries[index] = { Text = tostring(item), Value = item }
        end
    end
    local current = options.Default
        or (entries[1] and entries[1].Value) or nil
    local isOpen = false
    local rowHeight = 24

    local button = Instance.new("TextButton")
    button.Name = text .. "Dropdown"
    button.LayoutOrder = order
    button.Size = UDim2.new(1, 0, 0, 30)
    button.BackgroundColor3 = COLORS.row
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Text = ""
    button.ZIndex = 3
    button.Parent = frame
    addCorner(button, 6)
    addDepth(button)
    addHover(button)
    addPressEffect(button)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0.5, -18, 1, 0)
    label.Position = UDim2.fromOffset(12, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.FontFace = FontKit.Medium
    label.TextSize = 14
    label.TextColor3 = COLORS.text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 4
    label.Parent = button

    local valueLabel = Instance.new("TextLabel")
    valueLabel.AnchorPoint = Vector2.new(1, 0.5)
    valueLabel.Position = UDim2.new(1, -32, 0.5, 0)
    valueLabel.Size = UDim2.new(0.5, -20, 1, 0)
    valueLabel.BackgroundTransparency = 1
    valueLabel.FontFace = FontKit.SemiBold
    valueLabel.TextSize = 13
    valueLabel.TextColor3 = COLORS.accent
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.TextTruncate = Enum.TextTruncate.AtEnd
    valueLabel.ZIndex = 4
    valueLabel.Parent = button

    local arrow = Instance.new("TextLabel")
    arrow.AnchorPoint = Vector2.new(1, 0.5)
    arrow.Position = UDim2.new(1, -12, 0.5, 0)
    arrow.Size = UDim2.fromOffset(14, 14)
    arrow.BackgroundTransparency = 1
    arrow.Text = "▾"
    arrow.FontFace = FontKit.Bold
    arrow.TextSize = 13
    arrow.TextColor3 = COLORS.muted
    arrow.ZIndex = 4
    arrow.Parent = button

    if options.Tooltip then
        attachTooltip(button, options.Tooltip)
    end

    local function findEntry(value)
        for _, entry in ipairs(entries) do
            if entry.Value == value then
                return entry
            end
        end
        return nil
    end

    local function paintValue()
        local entry = findEntry(current)
        valueLabel.Text = entry and entry.Text or options.Placeholder or "None"
    end

    -- panel listy (nad panelem glownym)
    local listFrame = Instance.new("Frame")
    listFrame.Name = "DropdownList"
    listFrame.Size = UDim2.fromOffset(200, 120)
    listFrame.BackgroundColor3 = COLORS.panel
    listFrame.BorderSizePixel = 0
    listFrame.ZIndex = 60
    listFrame.Visible = false
    listFrame.Parent = self.Gui
    addCorner(listFrame, 8)
    addStroke(listFrame, 0.15)

    local searchBox = Instance.new("TextBox")
    searchBox.Name = "Search"
    searchBox.Size = UDim2.new(1, -12, 0, 24)
    searchBox.Position = UDim2.fromOffset(6, 6)
    searchBox.BackgroundColor3 = COLORS.option
    searchBox.BorderSizePixel = 0
    searchBox.ClearTextOnFocus = false
    searchBox.PlaceholderText = options.Placeholder or "Search..."
    searchBox.PlaceholderColor3 = COLORS.muted
    searchBox.FontFace = FontKit.Medium
    searchBox.TextSize = 12
    searchBox.Text = ""
    searchBox.TextColor3 = COLORS.text
    searchBox.TextXAlignment = Enum.TextXAlignment.Left
    searchBox.ZIndex = 61
    searchBox.Parent = listFrame
    addCorner(searchBox, 5)
    local searchPad = Instance.new("UIPadding")
    searchPad.PaddingLeft = UDim.new(0, 6)
    searchPad.PaddingRight = UDim.new(0, 6)
    searchPad.Parent = searchBox

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Options"
    scroll.Position = UDim2.fromOffset(6, 34)
    scroll.Size = UDim2.new(1, -12, 1, -40)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollBarThickness = 2
    scroll.ScrollBarImageColor3 = COLORS.accent
    scroll.ZIndex = 61
    scroll.Parent = listFrame
    local listLayout = Instance.new("UIListLayout")
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Padding = UDim.new(0, 2)
    listLayout.Parent = scroll

    local handle

    local function close()
        isOpen = false
        listFrame.Visible = false
        searchBox:ReleaseFocus()
        TweenService:Create(arrow, TWEEN_FAST, { Rotation = 0 }):Play()
        if self._openDropdown == handle then
            self._openDropdown = nil
        end
    end

    local function setValue(value, silent)
        current = value
        paintValue()
        if not silent and options.OnChanged then
            task.defer(function()
                options.OnChanged(value)
            end)
        end
    end

    local function rebuild()
        for _, child in ipairs(scroll:GetChildren()) do
            if child:IsA("TextButton") then
                child:Destroy()
            end
        end
        local query = string.lower(searchBox.Text:gsub("^%s*(.-)%s*$", "%1"))
        local shown = 0
        for _, entry in ipairs(entries) do
            if query == "" or string.find(string.lower(entry.Text), query, 1, true) then
                shown += 1
                local option = Instance.new("TextButton")
                option.Name = "Option"
                option.LayoutOrder = shown
                option.Size = UDim2.new(1, 0, 0, rowHeight)
                option.BackgroundColor3 = (entry.Value == current)
                    and COLORS.selected or COLORS.option
                option.BorderSizePixel = 0
                option.AutoButtonColor = false
                option.Text = entry.Text
                option.FontFace = FontKit.Medium
                option.TextSize = 12
                option.TextColor3 = COLORS.text
                option.TextXAlignment = Enum.TextXAlignment.Left
                option.ZIndex = 62
                option.Parent = scroll
                addCorner(option, 5)
                local pad = Instance.new("UIPadding")
                pad.PaddingLeft = UDim.new(0, 8)
                pad.PaddingRight = UDim.new(0, 8)
                pad.Parent = option

                option.MouseEnter:Connect(function()
                    if entry.Value ~= current then
                        TweenService:Create(option, TWEEN_FAST, {
                            BackgroundColor3 = COLORS.rowHover,
                        }):Play()
                    end
                end)
                option.MouseLeave:Connect(function()
                    option.BackgroundColor3 = (entry.Value == current)
                        and COLORS.selected or COLORS.option
                end)
                option.Activated:Connect(function()
                    setValue(entry.Value)
                    close()
                end)
            end
        end
        local height = math.min(34 + math.max(shown, 1) * (rowHeight + 2) + 6, 220)
        listFrame.Size = UDim2.fromOffset(button.AbsoluteSize.X, height)
    end

    local function open()
        if isOpen then
            return
        end
        if self._openDropdown then
            self._openDropdown:Close()
        end
        isOpen = true
        self._openDropdown = handle
        searchBox.Text = ""
        rebuild()
        local viewport = workspace.CurrentCamera
            and workspace.CurrentCamera.ViewportSize
            or Vector2.new(1920, 1080)
        local origin = Vector2.zero
        local position = button.AbsolutePosition - origin
        local width = button.AbsoluteSize.X
        local listH = listFrame.Size.Y.Offset
        local x = math.clamp(position.X, 4,
            math.max(4, viewport.X - width - 4))
        local y = position.Y + button.AbsoluteSize.Y + 4
        if y + listH > viewport.Y - 4 then
            y = math.max(4, position.Y - listH - 4)
        end
        listFrame.Position = UDim2.fromOffset(x, y)
        listFrame.Visible = true
        TweenService:Create(arrow, TWEEN_FAST, { Rotation = 180 }):Play()
        task.delay(0.05, function()
            if isOpen and listFrame.Visible then
                searchBox:CaptureFocus()
            end
        end)
    end

    button.Activated:Connect(function()
        if isOpen then
            close()
        else
            open()
        end
    end)
    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        if isOpen then
            rebuild()
        end
    end)

    local function pointIn(instance, position)
        local topLeft = instance.AbsolutePosition
        local size = instance.AbsoluteSize
        return position.X >= topLeft.X and position.X <= topLeft.X + size.X
            and position.Y >= topLeft.Y and position.Y <= topLeft.Y + size.Y
    end
    UserInputService.InputBegan:Connect(function(input)
        if not isOpen then
            return
        end
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            local position = input.Position
            if not pointIn(listFrame, position) and not pointIn(button, position) then
                close()
            end
        end
    end)

    onRepaint(function()
        button.BackgroundColor3 = COLORS.row
        label.TextColor3 = COLORS.text
        valueLabel.TextColor3 = COLORS.accent
        arrow.TextColor3 = COLORS.muted
        listFrame.BackgroundColor3 = COLORS.panel
        searchBox.BackgroundColor3 = COLORS.option
        searchBox.TextColor3 = COLORS.text
        searchBox.PlaceholderColor3 = COLORS.muted
        scroll.ScrollBarImageColor3 = COLORS.accent
        if isOpen then
            rebuild()
        end
    end)
    paintValue()

    handle = {
        Button = button,
        Row = button,
        List = listFrame,
    }
    function handle:Set(value, silent)
        setValue(value, silent)
    end
    function handle:Get()
        return current
    end
    function handle:Open()
        open()
    end
    function handle:Close()
        close()
    end
    function handle:SetItems(newItems)
        entries = {}
        for index, item in ipairs(newItems or {}) do
            if type(item) == "table" then
                entries[index] = {
                    Text = tostring(item.Text or item.Value),
                    Value = item.Value ~= nil and item.Value or item.Text,
                }
            else
                entries[index] = { Text = tostring(item), Value = item }
            end
        end
        paintValue()
        if isOpen then
            rebuild()
        end
    end
    registerFlag(self, handle, options.Flag, "dropdown")
    return handle
end

-- ---------------------------------------------------------------- KEYBIND
local KEY_SHORT = {
    LeftShift = "LShift", RightShift = "RShift",
    LeftControl = "LCtrl", RightControl = "RCtrl",
    LeftAlt = "LAlt", RightAlt = "RAlt",
    Backquote = "`", Return = "Enter", Backspace = "Bksp",
    Escape = "Esc", Delete = "Del", Insert = "Ins",
    PageUp = "PgUp", PageDown = "PgDn", CapsLock = "Caps",
    Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]",
    BackSlash = "\\", Semicolon = ";", Quote = "'",
    Comma = ",", Period = ".", Slash = "/",
    Zero = "0", One = "1", Two = "2", Three = "3", Four = "4",
    Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
}

local function keyLabel(bind)
    if not bind then
        return "None"
    end
    local name = bind.Name
    if name == "MouseButton2" then
        return "RMB"
    elseif name == "MouseButton3" then
        return "MMB"
    end
    return KEY_SHORT[name] or name
end
UI.KeyLabel = keyLabel

function UI:Keybind(parent, text, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local bind = options.Default
    local capturing = false
    local captureConnection = nil

    local row = Instance.new("Frame")
    row.Name = text .. "Keybind"
    row.LayoutOrder = order
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundColor3 = COLORS.row
    row.BorderSizePixel = 0
    row.ZIndex = 3
    row.Parent = frame
    addCorner(row, 6)
    addHover(row)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -90, 1, 0)
    label.Position = UDim2.fromOffset(12, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.FontFace = FontKit.Medium
    label.TextSize = 14
    label.TextColor3 = COLORS.text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 4
    label.Parent = row

    local box = Instance.new("TextButton")
    box.Name = "KeyBox"
    box.AnchorPoint = Vector2.new(1, 0.5)
    box.Position = UDim2.new(1, -9, 0.5, 0)
    box.Size = UDim2.fromOffset(30, 20)
    box.BackgroundColor3 = COLORS.panel
    box.BorderSizePixel = 0
    box.AutoButtonColor = false
    box.FontFace = FontKit.SemiBold
    box.TextSize = 12
    box.TextColor3 = COLORS.muted
    box.ZIndex = 5
    box.Parent = row
    addCorner(box, 5)
    addStroke(box, 0.4)
    addPressEffect(box)

    if options.Tooltip then
        attachTooltip(row, options.Tooltip)
    end

    local function refresh()
        local textValue = capturing and "..." or keyLabel(bind)
        local width = FontKit.measure(textValue, 11, box.FontFace, Vector2.new(200, 20)).X
        box.Text = textValue
        box.Size = UDim2.fromOffset(math.max(22, width + 12), 20)
        box.TextColor3 = capturing and COLORS.accent or COLORS.muted
    end

    local function stopCapture()
        local wasCapturing = capturing
        capturing = false
        if captureConnection then
            captureConnection:Disconnect()
            captureConnection = nil
        end
        if wasCapturing then
            activeCaptures = math.max(0, activeCaptures - 1)
        end
    end

    local function set(newBind, silent)
        bind = newBind
        refresh()
        if not silent and options.OnChanged then
            task.defer(function()
                options.OnChanged(bind)
            end)
        end
    end

    local function startCapture()
        capturing = true
        activeCaptures += 1
        refresh()
        captureConnection = UserInputService.InputBegan:Connect(function(input)
            if input.KeyCode == Enum.KeyCode.Escape then
                stopCapture()
                refresh()
                return
            end
            if input.KeyCode == Enum.KeyCode.Backspace
                or input.KeyCode == Enum.KeyCode.Delete
            then
                if options.Clearable ~= false then
                    stopCapture()
                    set(nil)
                else
                    stopCapture()
                    refresh()
                end
                return
            end
            if input.KeyCode ~= Enum.KeyCode.Unknown then
                stopCapture()
                set(input.KeyCode)
            elseif options.AllowMouse ~= false
                and (input.UserInputType == Enum.UserInputType.MouseButton2
                    or input.UserInputType == Enum.UserInputType.MouseButton3)
            then
                stopCapture()
                set(input.UserInputType)
            end
        end)
        if self._connections then
            self._connections[#self._connections + 1] = captureConnection
        end
    end

    box.Activated:Connect(function()
        if capturing then
            stopCapture()
            refresh()
            return
        end
        startCapture()
    end)

    box.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton2
            and options.Clearable ~= false
            and not capturing
            and bind ~= nil
        then
            set(nil)
        end
    end)

    onRepaint(function()
        row.BackgroundColor3 = COLORS.row
        label.TextColor3 = COLORS.text
        box.BackgroundColor3 = COLORS.panel
        refresh()
    end)
    refresh()

    local handle = {
        Row = row,
        Button = box,
    }
    function handle:Set(value)
        set(value)
    end
    function handle:Get()
        return bind
    end
    registerFlag(self, handle, options.Flag, "keybind")
    return handle
end

-- ------------------------------------------------------------ COLOR PICKER
local PALETTE = {
    Color3.fromRGB(255, 60, 60),
    Color3.fromRGB(255, 150, 0),
    Color3.fromRGB(255, 230, 80),
    Color3.fromRGB(90, 230, 90),
    Color3.fromRGB(60, 200, 180),
    Color3.fromRGB(80, 160, 255),
    Color3.fromRGB(130, 90, 255),
    Color3.fromRGB(255, 80, 200),
    Color3.fromRGB(255, 255, 255),
    Color3.fromRGB(200, 200, 210),
    Color3.fromRGB(130, 130, 140),
    Color3.fromRGB(70, 70, 80),
    Color3.fromRGB(20, 20, 25),
    Color3.fromRGB(160, 120, 60),
    Color3.fromRGB(0, 255, 80),
    Color3.fromRGB(235, 60, 60),
    Color3.fromRGB(60, 130, 255),
    Color3.fromRGB(235, 235, 255),
}

local function colorToHex(color)
    return string.format("#%02X%02X%02X",
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5))
end

-- Popup z paleta + polem hex. Zwraca obiekt z :Close().
function UI:ColorPopup(anchor, startColor, callback)
    if self._colorPopup then
        self._colorPopup:Close()
    end
    local popup = {}
    local frame = Instance.new("Frame")
    frame.Name = "ColorPopup"
    frame.Size = UDim2.fromOffset(212, 158)
    frame.BackgroundColor3 = COLORS.panel
    frame.BorderSizePixel = 0
    frame.ZIndex = 70
    frame:SetAttribute("NoTheme", true)
    frame.Parent = self.Gui
    addCorner(frame, 8)
    local stroke = Instance.new("UIStroke")
    stroke.Color = COLORS.border
    stroke.Transparency = 0.15
    stroke.Parent = frame

    local preview = Instance.new("Frame")
    preview.Position = UDim2.fromOffset(8, 8)
    preview.Size = UDim2.fromOffset(34, 24)
    preview.BackgroundColor3 = startColor
    preview.BorderSizePixel = 0
    preview.ZIndex = 71
    preview:SetAttribute("NoTheme", true)
    preview.Parent = frame
    addCorner(preview, 5)

    local hexBox = Instance.new("TextBox")
    hexBox.Position = UDim2.fromOffset(48, 8)
    hexBox.Size = UDim2.fromOffset(100, 24)
    hexBox.BackgroundColor3 = COLORS.option
    hexBox.BorderSizePixel = 0
    hexBox.ClearTextOnFocus = false
    hexBox.Text = colorToHex(startColor)
    hexBox.FontFace = FontKit.SemiBold
    hexBox.TextSize = 12
    hexBox.TextColor3 = COLORS.text
    hexBox.ZIndex = 71
    hexBox:SetAttribute("NoTheme", true)
    hexBox.Parent = frame
    addCorner(hexBox, 5)

    local done = Instance.new("TextButton")
    done.Position = UDim2.fromOffset(154, 8)
    done.Size = UDim2.fromOffset(50, 24)
    done.BackgroundColor3 = COLORS.accent
    done.BorderSizePixel = 0
    done.AutoButtonColor = false
    done.Text = "OK"
    done.FontFace = FontKit.Bold
    done.TextSize = 12
    done.TextColor3 = Color3.new(1, 1, 1)
    done.ZIndex = 71
    done.Parent = frame
    addCorner(done, 5)
    addPressEffect(done)

    local grid = Instance.new("Frame")
    grid.Position = UDim2.fromOffset(8, 40)
    grid.Size = UDim2.fromOffset(196, 100)
    grid.BackgroundTransparency = 1
    grid.ZIndex = 71
    grid.Parent = frame
    local gridLayout = Instance.new("UIGridLayout")
    gridLayout.CellSize = UDim2.fromOffset(26, 26)
    gridLayout.CellPadding = UDim2.fromOffset(6, 6)
    gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
    gridLayout.Parent = grid

    local current = startColor
    local function apply(color, final)
        current = color
        preview.BackgroundColor3 = color
        hexBox.Text = colorToHex(color)
        if callback then
            callback(color, final and true or false)
        end
    end

    for index, color in ipairs(PALETTE) do
        local swatch = Instance.new("TextButton")
        swatch.Name = "Color" .. index
        swatch.LayoutOrder = index
        swatch.BackgroundColor3 = color
        swatch.BorderSizePixel = 0
        swatch.Text = ""
        swatch.AutoButtonColor = false
        swatch.ZIndex = 72
        swatch:SetAttribute("NoTheme", true)
        swatch.Parent = grid
        addCorner(swatch, 13, true)
        local ring = Instance.new("UIStroke")
        ring.Color = COLORS.border
        ring.Transparency = 0.35
        ring.Parent = swatch
        swatch.Activated:Connect(function()
            apply(color, true)
            popup:Close()
        end)
    end

    hexBox.FocusLost:Connect(function()
        local text = hexBox.Text:gsub("#", ""):gsub("%s", "")
        local r, g, b = text:match("^(%x%x)(%x%x)(%x%x)$")
        if r then
            apply(Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)), true)
        else
            hexBox.Text = colorToHex(current)
        end
    end)
    done.Activated:Connect(function()
        apply(current, true)
        popup:Close()
    end)

    local origin = Vector2.zero
    local pos = anchor.AbsolutePosition - origin
    local viewport = workspace.CurrentCamera
        and workspace.CurrentCamera.ViewportSize
        or Vector2.new(1920, 1080)
    frame.Position = UDim2.fromOffset(
        math.clamp(pos.X - 150, 4, math.max(4, viewport.X - 220)),
        math.clamp(pos.Y + 4, 4, math.max(4, viewport.Y - 170))
    )

    function popup:Close()
        frame:Destroy()
        if self._colorPopup == popup then
            self._colorPopup = nil
        end
    end
    self._colorPopup = popup
    return popup
end

function UI:ColorPicker(parent, text, defaultColor, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local color = defaultColor or Color3.fromRGB(255, 255, 255)

    local row = Instance.new("Frame")
    row.Name = text .. "ColorRow"
    row.LayoutOrder = order
    row.Size = UDim2.new(1, 0, 0, 26)
    row.BackgroundColor3 = COLORS.row
    row.BorderSizePixel = 0
    row.ZIndex = 3
    row.Parent = frame
    addCorner(row, 6)
    addHover(row)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -66, 1, 0)
    label.Position = UDim2.fromOffset(10, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.FontFace = FontKit.Medium
    label.TextSize = 13
    label.TextColor3 = COLORS.text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 4
    label.Parent = row

    local swatch = Instance.new("TextButton")
    swatch.Name = "Swatch"
    swatch.AnchorPoint = Vector2.new(1, 0.5)
    swatch.Position = UDim2.new(1, -6, 0.5, 0)
    swatch.Size = UDim2.fromOffset(40, 20)
    swatch.BackgroundColor3 = color
    swatch.BorderSizePixel = 0
    swatch.Text = ""
    swatch.AutoButtonColor = false
    swatch.ZIndex = 4
    swatch:SetAttribute("NoTheme", true)
    swatch.Parent = row
    addCorner(swatch, 10, true)
    local swatchStroke = Instance.new("UIStroke")
    swatchStroke.Color = COLORS.border
    swatchStroke.Transparency = 0.2
    swatchStroke.Parent = swatch

    local function set(newColor, final, silent)
        color = newColor
        swatch.BackgroundColor3 = newColor
        if not silent and options.OnChanged then
            task.defer(function()
                options.OnChanged(newColor, final and true or false)
            end)
        end
    end

    swatch.Activated:Connect(function()
        self:ColorPopup(swatch, color, function(newColor, final)
            set(newColor, final)
        end)
    end)

    onRepaint(function()
        row.BackgroundColor3 = COLORS.row
        label.TextColor3 = COLORS.text
        swatchStroke.Color = COLORS.border
    end)

    local handle = {
        Row = row,
        Button = swatch,
    }
    function handle:Set(newColor)
        set(newColor, true, true)
    end
    function handle:Get()
        return color
    end
    registerFlag(self, handle, options.Flag, "color")
    return handle
end

-- ------------------------------------------------------------ THEME PICKER
function UI:ThemePicker(parent, options)
    options = options or {}
    local frame = resolveParent(parent)
    local order = autoOrder(frame, options.Order)
    local columns = 6
    local rowCount = math.ceil(#UI.ThemeOrder / columns)

    local row = Instance.new("Frame")
    row.Name = "ThemePicker"
    row.LayoutOrder = order
    row.Size = UDim2.new(1, 0, 0, 36 + rowCount * 38)
    row.BackgroundColor3 = COLORS.row
    row.BorderSizePixel = 0
    row.ZIndex = 3
    row.Parent = frame
    addCorner(row, 6)
    addDepth(row)
    addStroke(row, 0.3)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(0.5, -10, 0, 22)
    title.Position = UDim2.fromOffset(12, 6)
    title.BackgroundTransparency = 1
    title.FontFace = FontKit.Medium
    title.TextSize = 14
    title.TextColor3 = COLORS.text
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = options.Title or "UI theme"
    title.ZIndex = 4
    title.Parent = row

    local currentLabel = Instance.new("TextLabel")
    currentLabel.AnchorPoint = Vector2.new(1, 0)
    currentLabel.Size = UDim2.new(0.5, -10, 0, 22)
    currentLabel.Position = UDim2.new(1, -12, 0, 6)
    currentLabel.BackgroundTransparency = 1
    currentLabel.FontFace = FontKit.SemiBold
    currentLabel.TextSize = 13
    currentLabel.TextColor3 = COLORS.muted
    currentLabel.TextXAlignment = Enum.TextXAlignment.Right
    currentLabel.Text = self.ThemeName
    currentLabel.ZIndex = 4
    currentLabel.Parent = row

    local swatches = {}
    local function refresh()
        currentLabel.Text = self.ThemeName
        for name, swatch in pairs(swatches) do
            local ring = swatch:FindFirstChildOfClass("UIStroke")
            if ring then
                ring.Color = COLORS.text
                ring.Transparency = (name == self.ThemeName) and 0 or 1
            end
        end
    end

    for index, name in ipairs(UI.ThemeOrder) do
        local palette = THEMES[name]
        if palette then
            local swatch = Instance.new("TextButton")
            swatch.Name = "Theme_" .. name
            swatch.AutoButtonColor = false
            swatch.Text = ""
            local column = (index - 1) % columns
            local line = math.floor((index - 1) / columns)
            swatch.Size = UDim2.fromOffset(28, 28)
            swatch.Position = UDim2.fromOffset(12 + column * 42, 34 + line * 38)
            swatch.BackgroundColor3 = palette.accent
            swatch.BorderSizePixel = 0
            swatch.ZIndex = 4
            swatch:SetAttribute("NoTheme", true)
            swatch.Parent = row
            addCorner(swatch, 14, true)
            addPressEffect(swatch)

            local ring = Instance.new("UIStroke")
            ring.Thickness = 2
            ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            ring.Transparency = 1
            ring.Parent = swatch

            if name == "Custom" then
                swatch.BackgroundColor3 = Color3.new(1, 1, 1)
                local rainbow = Instance.new("UIGradient")
                rainbow.Rotation = 45
                rainbow.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 60, 60)),
                    ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255, 200, 60)),
                    ColorSequenceKeypoint.new(0.40, Color3.fromRGB(90, 230, 90)),
                    ColorSequenceKeypoint.new(0.60, Color3.fromRGB(60, 200, 220)),
                    ColorSequenceKeypoint.new(0.80, Color3.fromRGB(110, 110, 255)),
                    ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 80, 200)),
                })
                rainbow.Parent = swatch
            elseif palette.toggle ~= palette.accent then
                swatch.BackgroundColor3 = Color3.new(1, 1, 1)
                local stripes = Instance.new("UIGradient")
                stripes.Rotation = 45
                stripes.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0.00, palette.accent),
                    ColorSequenceKeypoint.new(0.36, palette.accent),
                    ColorSequenceKeypoint.new(0.37, palette.toggle),
                    ColorSequenceKeypoint.new(0.63, palette.toggle),
                    ColorSequenceKeypoint.new(0.64, palette.slider),
                    ColorSequenceKeypoint.new(1.00, palette.slider),
                })
                stripes.Parent = swatch
            end

            swatch.Activated:Connect(function()
                if name == "Custom" then
                    self:ColorPopup(swatch, THEMES.Custom.accent, function(color)
                        self:SetAccent(color)
                        refresh()
                        if options.OnChanged then
                            options.OnChanged(self.ThemeName)
                        end
                    end)
                    return
                end
                self:SetTheme(name)
                refresh()
                if options.OnChanged then
                    options.OnChanged(self.ThemeName)
                end
            end)
            attachTooltip(swatch, name)
            swatches[name] = swatch
        end
    end

    onRepaint(function()
        row.BackgroundColor3 = COLORS.row
        title.TextColor3 = COLORS.text
        currentLabel.TextColor3 = COLORS.muted
        refresh()
    end)
    refresh()

    local handle = { Row = row }
    function handle:Refresh()
        refresh()
    end
    return handle
end

-- ---------------------------------------------------------- POWIADOMIENIA
function UI:_InitNotify()
    local container = Instance.new("Frame")
    container.Name = "Notifications"
    container.AnchorPoint = Vector2.new(1, 0)
    container.Position = UDim2.new(1, -12, 0, 12)
    container.Size = UDim2.fromOffset(260, 0)
    container.AutomaticSize = Enum.AutomaticSize.Y
    container.BackgroundTransparency = 1
    container.ZIndex = 200
    container.Parent = self.Gui
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 8)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    layout.Parent = container
    self._notifyContainer = container
end

function UI:Notify(text, options)
    options = type(options) == "table" and options or {}
    if not self._notifyContainer or not self._notifyContainer.Parent then
        return
    end
    local duration = options.Duration or 3
    local accent = options.Color or COLORS.accent
    local toast = Instance.new("CanvasGroup")
    toast.Name = "Toast"
    toast.Size = UDim2.new(1, 0, 0, 0)
    toast.AutomaticSize = Enum.AutomaticSize.Y
    toast.BackgroundColor3 = COLORS.panel
    toast.BorderSizePixel = 0
    toast.GroupTransparency = 1
    toast.ZIndex = 201
    toast:SetAttribute("NoTheme", true)
    toast.Parent = self._notifyContainer
    addCorner(toast, 8)
    local stroke = Instance.new("UIStroke")
    stroke.Color = accent
    stroke.Transparency = 0.55
    stroke.Parent = toast

    local bar = Instance.new("Frame")
    bar.AnchorPoint = Vector2.new(0, 0.5)
    bar.Position = UDim2.new(0, 8, 0.5, 0)
    bar.Size = UDim2.fromOffset(3, 22)
    bar.BackgroundColor3 = accent
    bar.BorderSizePixel = 0
    bar.ZIndex = 202
    bar.Parent = toast
    addCorner(bar, 2)

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 8)
    pad.PaddingLeft = UDim.new(0, 20)
    pad.PaddingRight = UDim.new(0, 10)
    pad.Parent = toast

    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Size = UDim2.new(1, 0, 0, 16)
    title.BackgroundTransparency = 1
    title.FontFace = FontKit.Bold
    title.TextSize = 12
    title.Text = options.Title or "Notification"
    title.TextColor3 = accent
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = 202
    title.Parent = toast

    local body = Instance.new("TextLabel")
    body.Name = "Body"
    body.Position = UDim2.fromOffset(0, 18)
    body.Size = UDim2.new(1, 0, 0, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.BackgroundTransparency = 1
    body.FontFace = FontKit.Medium
    body.TextSize = 12
    body.Text = text
    body.TextWrapped = true
    body.TextColor3 = COLORS.text
    body.TextXAlignment = Enum.TextXAlignment.Left
    body.TextYAlignment = Enum.TextYAlignment.Top
    body.ZIndex = 202
    body.Parent = toast
    onRepaint(function()
        toast.BackgroundColor3 = COLORS.panel
        body.TextColor3 = COLORS.text
    end)

    if options.Sound ~= false then
        playUiSound("notify")
    end

    TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Quad),
        { GroupTransparency = 0 }):Play()
    task.delay(duration, function()
        if not toast.Parent then
            return
        end
        local tween = TweenService:Create(toast, TweenInfo.new(0.2, Enum.EasingStyle.Quad),
            { GroupTransparency = 1 })
        tween:Play()
        tween.Completed:Connect(function()
            toast:Destroy()
        end)
    end)
    return toast
end

-- ------------------------------------------------------------------ CONFIG
function UI:_Serialize(value)
    local kind = typeof(value)
    if kind == "EnumItem" then
        return { __type = "Enum", enum = tostring(value.EnumType), name = value.Name }
    elseif kind == "Color3" then
        return { __type = "Color", r = value.R, g = value.G, b = value.B }
    elseif kind == "table" then
        local out = {}
        for key, item in pairs(value) do
            out[key] = self:_Serialize(item)
        end
        return out
    end
    return value
end

function UI:_Deserialize(value)
    if type(value) == "table" then
        if value.__type == "Enum" then
            local enumName = tostring(value.enum):gsub("^Enum%.", "")
            local enum = Enum[enumName]
            if enum and enum[value.name] then
                return enum[value.name]
            end
            return nil
        elseif value.__type == "Color" then
            return Color3.new(value.r, value.g, value.b)
        end
        local out = {}
        for key, item in pairs(value) do
            out[key] = self:_Deserialize(item)
        end
        return out
    end
    return value
end

function UI:GetConfig()
    local config = {}
    for flag, entry in pairs(self._flags) do
        config[flag] = entry.handle:Get()
    end
    return config
end

function UI:SetConfig(config)
    if type(config) ~= "table" then
        return
    end
    for flag, entry in pairs(self._flags) do
        if config[flag] ~= nil then
            entry.handle:Set(config[flag])
        end
    end
end

function UI:SaveConfig(name)
    if type(writefile) ~= "function" then
        return false
    end
    local folder = "AtropineUI_Configs"
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function"
            and not isfolder(folder)
        then
            makefolder(folder)
        end
    end)
    local ok, encoded = pcall(function()
        return HttpService:JSONEncode(self:_Serialize(self:GetConfig()))
    end)
    if not ok then
        return false
    end
    local okWrite = pcall(writefile, folder .. "/" .. tostring(name) .. ".json", encoded)
    return okWrite
end

function UI:LoadConfig(name)
    if type(readfile) ~= "function" then
        return false
    end
    local path = "AtropineUI_Configs/" .. tostring(name) .. ".json"
    local okRead, content = pcall(readfile, path)
    if not okRead or type(content) ~= "string" then
        return false
    end
    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(content)
    end)
    if not ok then
        return false
    end
    self:SetConfig(self:_Deserialize(decoded))
    return true
end

return UI
