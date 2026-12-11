--[[
    RevUI - dark Roblox UI library (inspired by "Revolution Macro" style)
    Features: top tabs, sidebar icon pages, sections, toggles, dropdowns (single/multi),
              sliders, inputs, buttons, bottom Start/Pause/Stop bar, notifications,
              save system (JSON configs + autoload).

    Icons: Lucide (lucide.dev). Roblox can't render SVG, so this uses the
    latte-soft/lucide-roblox spritesheet module to turn Lucide names into Roblox images.
    You can also pass an rbxassetid number or add your own in Library.IconOverrides.
]]

local Players          = game:GetService("Players")
local UIS              = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local HttpService      = game:GetService("HttpService")
local CoreGui          = game:GetService("CoreGui")

local Library = {
    Options = {},          -- [flag] = element object (used by the save system)
    Flags = {},            -- [flag] = current value
    Folder = "RevUI",      -- save folder (executor workspace)
    IconOverrides = {},    -- ["name"] = rbxassetid number / string
    LucideSource = "https://github.com/latte-soft/lucide-roblox/releases/latest/download/lucide-roblox.luau",
    Theme = {
        Background = Color3.fromRGB(24, 26, 31),
        Topbar     = Color3.fromRGB(30, 33, 39),
        Panel      = Color3.fromRGB(35, 38, 46),
        Element    = Color3.fromRGB(43, 47, 56),
        ElementHi  = Color3.fromRGB(54, 59, 70),
        Stroke     = Color3.fromRGB(58, 63, 75),
        Accent     = Color3.fromRGB(47, 111, 228),
        Text       = Color3.fromRGB(235, 237, 242),
        SubText    = Color3.fromRGB(150, 156, 170),
        Off        = Color3.fromRGB(70, 75, 88),
        Good       = Color3.fromRGB(80, 200, 120),
    },
}
local Theme = Library.Theme

------------------------------------------------------------------ helpers
local function New(class, props, children)
    local o = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else o[k] = v end
    end
    for _, c in ipairs(children or {}) do c.Parent = o end
    o.Parent = parent
    return o
end

local function Corner(r) return New("UICorner", { CornerRadius = UDim.new(0, r) }) end
local function Stroke(c, t) return New("UIStroke", { Color = c or Theme.Stroke, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
local function Pad(l, t, r, b)
    return New("UIPadding", { PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t), PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t) })
end
local function List(pad, dir)
    return New("UIListLayout", { Padding = UDim.new(0, pad or 0), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = dir or Enum.FillDirection.Vertical })
end
local function Tween(o, t, props)
    TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end
local function IsPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

------------------------------------------------------------------ icons (Lucide)
local Lucide
task.spawn(function()
    local ok, res = pcall(function() return loadstring(game:HttpGet(Library.LucideSource))() end)
    if ok then Lucide = res else warn("[RevUI] Lucide module failed to load; icons disabled:", res) end
end)

function Library:ApplyIcon(img, icon)
    img.Image = ""
    if icon == nil then return end
    icon = self.IconOverrides[icon] or icon
    if type(icon) == "number" then img.Image = "rbxassetid://" .. icon return end
    if type(icon) ~= "string" then return end
    if icon:find("rbxasset") then img.Image = icon return end

    local tries = 0
    local function try()
        if not Lucide then
            tries += 1
            if tries > 40 then return end
            task.delay(0.25, try) -- module still downloading
            return
        end
        local ok, a = pcall(Lucide.GetAsset, icon, 48)
        if ok and a then
            img.Image = a.Url or a.Image or a.Id or ""
            img.ImageRectSize = a.ImageRectSize or Vector2.zero
            img.ImageRectOffset = a.ImageRectPosition or a.ImageRectOffset or Vector2.zero
        else
            warn("[RevUI] unknown Lucide icon: " .. icon)
        end
    end
    try()
end

local function Icon(parent, icon, size, color)
    local img = New("ImageLabel", {
        Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size),
        ImageColor3 = color or Theme.Text,
    })
    Library:ApplyIcon(img, icon)
    return img
end

------------------------------------------------------------------ save system
local fs = writefile and readfile and isfile and isfolder and makefolder and listfiles and delfile

local function ensureFolders()
    if not fs then return false end
    if not isfolder(Library.Folder) then makefolder(Library.Folder) end
    if not isfolder(Library.Folder .. "/configs") then makefolder(Library.Folder .. "/configs") end
    return true
end

function Library:GetConfigs()
    local out = {}
    if not ensureFolders() then return out end
    for _, path in ipairs(listfiles(self.Folder .. "/configs")) do
        local name = path:match("([^/\\]+)%.json$")
        if name then table.insert(out, name) end
    end
    table.sort(out)
    return out
end

function Library:SaveConfig(name)
    if not name or name:gsub("%s", "") == "" then return false, "Enter a config name" end
    if not ensureFolders() then return false, "Executor has no file functions" end
    local data = {}
    for flag, obj in pairs(self.Options) do
        if not obj.Ignore then data[flag] = obj.Value end
    end
    writefile(self.Folder .. "/configs/" .. name .. ".json", HttpService:JSONEncode(data))
    return true
end

function Library:LoadConfig(name)
    if not ensureFolders() then return false, "Executor has no file functions" end
    local path = self.Folder .. "/configs/" .. tostring(name) .. ".json"
    if not name or not isfile(path) then return false, "Config not found" end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok then return false, "Config is corrupted" end
    for flag, value in pairs(data) do
        local obj = self.Options[flag]
        if obj and not obj.Ignore then pcall(obj.Set, obj, value) end
    end
    return true
end

function Library:DeleteConfig(name)
    if not ensureFolders() then return false end
    local path = self.Folder .. "/configs/" .. tostring(name) .. ".json"
    if isfile(path) then delfile(path) return true end
    return false, "Config not found"
end

function Library:SetAutoload(name)
    if not ensureFolders() then return false end
    writefile(self.Folder .. "/autoload.txt", name or "")
    return true
end

function Library:LoadAutoload()
    if not ensureFolders() then return false end
    local p = self.Folder .. "/autoload.txt"
    if isfile(p) then
        local name = readfile(p)
        if name ~= "" then return self:LoadConfig(name) end
    end
    return false
end

------------------------------------------------------------------ element builders
local function Register(flag, obj, ignore)
    obj.Ignore = ignore
    if flag then
        Library.Options[flag] = obj
        Library.Flags[flag] = obj.Value
    end
    obj._flag = flag
end

local function Fire(obj, cb)
    if obj._flag then Library.Flags[obj._flag] = obj.Value end
    if cb then task.spawn(cb, obj.Value) end
end

local function RowBase(parent, height)
    return New("Frame", {
        Parent = parent, Size = UDim2.new(1, 0, 0, height or 32),
        BackgroundColor3 = Theme.Element,
    }, { Corner(6) })
end

local function RowLabel(row, text)
    return New("TextLabel", {
        Parent = row, BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(0.6, 0, 0, 32), Text = text or "", TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Theme.Text,
    })
end

local function BuildElements(holder, window)
    local S = {}

    function S:AddLabel(text)
        local l = New("TextLabel", {
            Parent = holder, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18),
            Text = text, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham,
            TextSize = 12, TextColor3 = Theme.SubText, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y,
        })
        return { SetText = function(_, t) l.Text = t end }
    end

    function S:AddButton(o)
        local b = New("TextButton", {
            Parent = holder, Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Theme.Accent,
            Text = o.Name or "Button", Font = Enum.Font.GothamBold, TextSize = 13,
            TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false,
        }, { Corner(6) })
        b.MouseEnter:Connect(function() Tween(b, 0.12, { BackgroundColor3 = Theme.Accent:Lerp(Color3.new(1, 1, 1), 0.12) }) end)
        b.MouseLeave:Connect(function() Tween(b, 0.12, { BackgroundColor3 = Theme.Accent }) end)
        b.MouseButton1Click:Connect(function() if o.Callback then task.spawn(o.Callback) end end)
        return b
    end

    function S:AddToggle(o)
        local row = RowBase(holder, 32)
        RowLabel(row, o.Name)
        local sw = New("TextButton", {
            Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(36, 18), BackgroundColor3 = Theme.Off, Text = "", AutoButtonColor = false,
        }, { Corner(9) })
        local knob = New("Frame", { Parent = sw, Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1) }, { Corner(6) })

        local obj = { Type = "Toggle", Value = o.Default or false }
        local function render()
            Tween(sw, 0.15, { BackgroundColor3 = obj.Value and Theme.Accent or Theme.Off })
            Tween(knob, 0.15, { Position = obj.Value and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) })
        end
        function obj:Set(v) self.Value = v and true or false render() Fire(self, o.Callback) end
        sw.MouseButton1Click:Connect(function() obj:Set(not obj.Value) end)
        render()
        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    function S:AddSlider(o)
        local min, max, inc = o.Min or 0, o.Max or 100, o.Increment or 1
        local row = RowBase(holder, 46)
        RowLabel(row, o.Name)
        local valLabel = New("TextLabel", {
            Parent = row, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0),
            Size = UDim2.fromOffset(80, 28), TextXAlignment = Enum.TextXAlignment.Right,
            Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.SubText, Text = "",
        })
        local track = New("Frame", { Parent = row, Position = UDim2.new(0, 10, 0, 32), Size = UDim2.new(1, -20, 0, 6), BackgroundColor3 = Theme.Off }, { Corner(3) })
        local fill = New("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent }, { Corner(3) })

        local obj = { Type = "Slider", Value = o.Default or min }
        function obj:Set(v)
            v = math.clamp(tonumber(v) or min, min, max)
            v = math.floor(v / inc + 0.5) * inc
            v = tonumber(string.format("%.6f", v))
            self.Value = v
            fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
            valLabel.Text = tostring(v) .. (o.Suffix or "")
            Fire(self, o.Callback)
        end
        local dragging = false
        local function update(x)
            local rel = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            obj:Set(min + (max - min) * rel)
        end
        track.InputBegan:Connect(function(i) if IsPress(i) then dragging = true update(i.Position.X) end end)
        UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then update(i.Position.X) end
        end)
        UIS.InputEnded:Connect(function(i) if IsPress(i) then dragging = false end end)
        obj:Set(obj.Value)
        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    function S:AddInput(o)
        local row = RowBase(holder, 32)
        RowLabel(row, o.Name)
        local box = New("TextBox", {
            Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0),
            Size = UDim2.fromOffset(120, 22), BackgroundColor3 = Theme.Background, Text = o.Default or "",
            PlaceholderText = o.Placeholder or "", PlaceholderColor3 = Theme.SubText, TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false,
        }, { Corner(5), Stroke() })
        local obj = { Type = "Input", Value = o.Default or "" }
        function obj:Set(v)
            v = tostring(v)
            if o.Numeric then v = tostring(tonumber(v) or 0) end
            self.Value = v box.Text = v Fire(self, o.Callback)
        end
        box.FocusLost:Connect(function() obj:Set(box.Text) end)
        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    function S:AddDropdown(o)
        local multi = o.Multi
        local obj = { Type = "Dropdown", Values = o.Values or {}, Value = multi and (o.Default or {}) or o.Default }

        local container = New("Frame", {
            Parent = holder, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = Theme.Element, ClipsDescendants = true,
        }, { Corner(6), List(0) })
        local header = New("TextButton", { Parent = container, Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Text = "", LayoutOrder = 1 })
        RowLabel(header, o.Name)
        local valLabel = New("TextLabel", {
            Parent = header, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 0),
            Size = UDim2.new(0.4, 0, 0, 32), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
            Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Theme.SubText, Text = "",
        })
        local arrow = New("TextLabel", {
            Parent = header, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0),
            Size = UDim2.fromOffset(16, 32), Text = "▾", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Theme.SubText,
        })
        local list = New("Frame", {
            Parent = container, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1, Visible = false, LayoutOrder = 2,
        }, { List(2), Pad(6, 0, 6, 6) })

        local function isSelected(v)
            if multi then return table.find(obj.Value, v) ~= nil end
            return obj.Value == v
        end
        local function renderText()
            if multi then valLabel.Text = #obj.Value > 0 and table.concat(obj.Value, ", ") or "None"
            else valLabel.Text = obj.Value and tostring(obj.Value) or "None" end
        end
        local function rebuild()
            for _, c in ipairs(list:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
            for _, v in ipairs(obj.Values) do
                local b = New("TextButton", {
                    Parent = list, Size = UDim2.new(1, 0, 0, 26), AutoButtonColor = false, Text = tostring(v),
                    BackgroundColor3 = isSelected(v) and Theme.Accent or Theme.ElementHi,
                    TextColor3 = Theme.Text, Font = Enum.Font.Gotham, TextSize = 12,
                }, { Corner(5) })
                b.MouseButton1Click:Connect(function()
                    if multi then
                        local i = table.find(obj.Value, v)
                        if i then table.remove(obj.Value, i) else table.insert(obj.Value, v) end
                        obj:Set(obj.Value)
                    else
                        obj:Set(v)
                        list.Visible = false arrow.Text = "▾"
                    end
                end)
            end
        end
        function obj:Set(v)
            if multi then self.Value = type(v) == "table" and v or {}
            else self.Value = v end
            renderText() rebuild() Fire(self, o.Callback)
        end
        function obj:Refresh(values, keep)
            self.Values = values
            if not keep then self.Value = multi and {} or nil end
            renderText() rebuild()
        end
        header.MouseButton1Click:Connect(function()
            list.Visible = not list.Visible
            arrow.Text = list.Visible and "▴" or "▾"
        end)
        renderText() rebuild()
        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    return S
end

------------------------------------------------------------------ window
function Library:CreateWindow(cfg)
    cfg = cfg or {}
    if cfg.Folder then Library.Folder = cfg.Folder end
    local Window = { Tabs = {}, ActiveTab = nil, Running = false, Paused = false }

    local gui = New("ScreenGui", { Name = "RevUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true })
    local ok = pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end)
    if not ok or not gui.Parent then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
    Window.Gui = gui

    local size = cfg.Size or Vector2.new(600, 400)
    local main = New("Frame", {
        Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = Theme.Background, ClipsDescendants = true,
    }, { Corner(8), Stroke() })
    Window.Main = main

    -- title bar
    local titlebar = New("Frame", { Parent = main, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = Theme.Topbar })
    Icon(titlebar, cfg.Icon or "zap", 16, Theme.Accent).Position = UDim2.fromOffset(10, 7)
    New("TextLabel", {
        Parent = titlebar, BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -90, 1, 0),
        Text = cfg.Title or "RevUI", TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold,
        TextSize = 13, TextColor3 = Theme.Text,
    })
    local function TitleBtn(txt, x, cb)
        local b = New("TextButton", {
            Parent = titlebar, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, x, 0, 0), Size = UDim2.fromOffset(28, 30),
            BackgroundTransparency = 1, Text = txt, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Theme.SubText,
        })
        b.MouseButton1Click:Connect(cb)
        return b
    end
    TitleBtn("✕", -4, function() gui:Destroy() end)
    local minimized = false
    TitleBtn("–", -32, function()
        minimized = not minimized
        main.Size = minimized and UDim2.fromOffset(size.X, 30) or UDim2.fromOffset(size.X, size.Y)
    end)

    -- dragging
    do
        local dragging, startPos, dragStart
        titlebar.InputBegan:Connect(function(i)
            if IsPress(i) then
                dragging, dragStart, startPos = true, i.Position, main.Position
                i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false end end)
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - dragStart
                main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end)
    end

    -- tab bar
    local tabbar = New("ScrollingFrame", {
        Parent = main, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Theme.Topbar,
        BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
    }, { List(2, Enum.FillDirection.Horizontal), Pad(6, 3, 6, 0) })
    tabbar:FindFirstChildOfClass("UIListLayout").VerticalAlignment = Enum.VerticalAlignment.Center
    New("Frame", { Parent = main, Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0 })

    -- body + bottom bar
    local body = New("Frame", { Parent = main, Position = UDim2.fromOffset(0, 67), Size = UDim2.new(1, 0, 1, -67 - 44), BackgroundTransparency = 1 })
    local bottom = New("Frame", { Parent = main, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = Theme.Topbar })
    New("Frame", { Parent = bottom, Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0 })

    local btnHolder = New("Frame", { Parent = bottom, BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 260, 1, 0) },
        { List(6, Enum.FillDirection.Horizontal) })
    btnHolder:FindFirstChildOfClass("UIListLayout").VerticalAlignment = Enum.VerticalAlignment.Center

    local status = New("TextLabel", {
        Parent = bottom, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 4),
        Size = UDim2.fromOffset(200, 18), TextXAlignment = Enum.TextXAlignment.Right, RichText = true,
        Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.SubText, Text = "",
    })
    local info = New("TextLabel", {
        Parent = bottom, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 22),
        Size = UDim2.fromOffset(200, 18), TextXAlignment = Enum.TextXAlignment.Right, RichText = true,
        Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.SubText, Text = "",
    })
    function Window:SetStatus(text, color)
        status.Text = string.format('Status  <font color="#%s">%s</font>', (color or Theme.Good):ToHex(), text)
    end
    function Window:SetInfo(text)
        info.Text = string.format('Preset  <font color="#%s">%s</font>', Theme.Text:ToHex(), text)
    end
    Window:SetStatus("Ready") Window:SetInfo(cfg.Preset or "Default")

    local function BottomBtn(text, key, cb)
        local b = New("TextButton", {
            Parent = btnHolder, Size = UDim2.fromOffset(80, 28), BackgroundColor3 = Theme.Accent, AutoButtonColor = false,
            Text = text .. "  " .. key.Name, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.new(1, 1, 1),
        }, { Corner(5) })
        b.MouseButton1Click:Connect(cb)
        UIS.InputBegan:Connect(function(i, gp)
            if not gp and i.KeyCode == key then cb() end
        end)
        return b
    end
    BottomBtn("▶ Start", Enum.KeyCode.F1, function()
        Window.Running, Window.Paused = true, false
        Window:SetStatus("Running") if cfg.OnStart then task.spawn(cfg.OnStart) end
    end)
    BottomBtn("⏸ Pause", Enum.KeyCode.F2, function()
        if not Window.Running then return end
        Window.Paused = not Window.Paused
        Window:SetStatus(Window.Paused and "Paused" or "Running", Window.Paused and Color3.fromRGB(240, 190, 60) or nil)
        if cfg.OnPause then task.spawn(cfg.OnPause, Window.Paused) end
    end)
    BottomBtn("■ Stop", Enum.KeyCode.F3, function()
        Window.Running, Window.Paused = false, false
        Window:SetStatus("Ready") if cfg.OnStop then task.spawn(cfg.OnStop) end
    end)

    -- notifications
    local toasts = New("Frame", {
        Parent = gui, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14), Size = UDim2.fromOffset(240, 400), BackgroundTransparency = 1,
    }, { New("UIListLayout", { Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }) })
    function Window:Notify(title, text, duration)
        local t = New("Frame", { Parent = toasts, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel },
            { Corner(6), Stroke(), Pad(10, 8), List(2) })
        New("TextLabel", { Parent = t, Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = title, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Theme.Text })
        New("TextLabel", { Parent = t, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = text or "", TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Theme.SubText })
        task.delay(duration or 3, function() t:Destroy() end)
    end

    ------------------------------------------------------------ tabs
    function Window:SelectTab(tab)
        for _, t in ipairs(self.Tabs) do
            local on = t == tab
            t.Frame.Visible = on
            t.Underline.Visible = on
            t.Label.TextColor3 = on and Theme.Text or Theme.SubText
            t.IconImg.ImageColor3 = on and Theme.Accent or Theme.SubText
        end
        self.ActiveTab = tab
    end

    function Window:AddTab(o)
        local Tab = { Pages = {}, HasSidebar = false }

        local btn = New("TextButton", { Parent = tabbar, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, -3), BackgroundTransparency = 1, Text = "" },
            { Pad(10, 0), New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
        Tab.IconImg = Icon(btn, o.Icon, 16, Theme.SubText)
        Tab.Label = New("TextLabel", { Parent = btn, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), BackgroundTransparency = 1, Text = o.Name, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Theme.SubText, LayoutOrder = 2 })
        Tab.Underline = New("Frame", { Parent = btn, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.Accent, Visible = false, BorderSizePixel = 0 })
        btn.Parent = tabbar

        Tab.Frame = New("Frame", { Parent = body, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
        Tab.Sidebar = New("Frame", { Parent = Tab.Frame, Size = UDim2.new(0, 46, 1, 0), BackgroundColor3 = Theme.Topbar, Visible = false },
            { List(6), Pad(8, 8) })
        Tab.Holder = New("Frame", { Parent = Tab.Frame, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })

        function Tab:SelectPage(page)
            for _, p in ipairs(self.Pages) do
                p.Scroll.Visible = p == page
                if p.SideBtn then p.SideBtn.BackgroundColor3 = p == page and Theme.Accent or Theme.Element end
            end
        end

        function Tab:AddPage(po)
            local page = {}
            page.Scroll = New("ScrollingFrame", {
                Parent = self.Holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
                ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke, CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
            }, { List(8), Pad(10, 10) })
            if po and po.Name ~= "__default" then
                self.HasSidebar = true
                self.Sidebar.Visible = true
                self.Holder.Position = UDim2.fromOffset(46, 0)
                self.Holder.Size = UDim2.new(1, -46, 1, 0)
                page.SideBtn = New("TextButton", { Parent = self.Sidebar, Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Theme.Element, Text = "", AutoButtonColor = false }, { Corner(6) })
                local ic = Icon(page.SideBtn, po.Icon, 16)
                ic.AnchorPoint = Vector2.new(0.5, 0.5) ic.Position = UDim2.fromScale(0.5, 0.5)
                page.SideBtn.MouseButton1Click:Connect(function() self:SelectPage(page) end)
            end
            function page:AddSection(so)
                local card = New("Frame", { Parent = page.Scroll, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel },
                    { Corner(8), Stroke(), Pad(10, 10), List(6) })
                if so and so.Name then
                    New("TextLabel", { Parent = card, Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Text = so.Name, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Theme.Text })
                end
                return BuildElements(card, Window)
            end
            table.insert(self.Pages, page)
            if #self.Pages == 1 then self:SelectPage(page) end
            return page
        end

        function Tab:AddSection(so)
            if not self.Default then self.Default = (#self.Pages > 0 and self.Pages[1]) or self:AddPage({ Name = "__default" }) end
            return self.Default:AddSection(so)
        end

        btn.MouseButton1Click:Connect(function() Window:SelectTab(Tab) end)
        table.insert(self.Tabs, Tab)
        if #self.Tabs == 1 then self:SelectTab(Tab) end
        return Tab
    end

    ------------------------------------------------------------ built-in config tab
    function Window:AddConfigTab(o)
        o = o or {}
        local tab = self:AddTab({ Name = o.Name or "Config", Icon = o.Icon or "save" })
        local sec = tab:AddSection({ Name = "Save System" })
        local nameBox = sec:AddInput({ Name = "Config name", Flag = "__cfg_name", Ignore = true, Placeholder = "my config" })
        local dd = sec:AddDropdown({ Name = "Saved configs", Flag = "__cfg_pick", Ignore = true, Values = Library:GetConfigs() })

        local function refresh() dd:Refresh(Library:GetConfigs()) end
        local function result(ok, err, msg) Window:Notify(ok and "Success" or "Error", ok and msg or err) end

        sec:AddButton({ Name = "Save / Create", Callback = function()
            local name = nameBox.Value ~= "" and nameBox.Value or dd.Value
            local ok, err = Library:SaveConfig(name)
            result(ok, err, "Saved '" .. tostring(name) .. "'") refresh()
        end })
        sec:AddButton({ Name = "Load", Callback = function()
            local ok, err = Library:LoadConfig(dd.Value)
            result(ok, err, "Loaded '" .. tostring(dd.Value) .. "'")
        end })
        sec:AddButton({ Name = "Delete", Callback = function()
            local ok, err = Library:DeleteConfig(dd.Value)
            result(ok, err, "Deleted '" .. tostring(dd.Value) .. "'") refresh()
        end })
        sec:AddButton({ Name = "Set as autoload", Callback = function()
            if dd.Value then Library:SetAutoload(dd.Value) result(true, nil, "'" .. dd.Value .. "' will autoload") end
        end })
        sec:AddButton({ Name = "Refresh list", Callback = refresh })
        if not fs then sec:AddLabel("Your executor doesn't expose file functions, so saving is unavailable.") end
        return tab
    end

    return Window
end

return Library
