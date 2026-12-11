--[[
    RevUI - dark Roblox UI library (inspired by "Revolution Macro" style)
    Features: top tabs, sidebar icon pages, sections, toggles, dropdowns (single/multi),
              sliders, inputs, buttons, notifications, save system (JSON configs + autoload).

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
        Background = Color3.fromRGB(22, 24, 28),
        Topbar     = Color3.fromRGB(28, 30, 36),
        Panel      = Color3.fromRGB(32, 35, 42),
        Element    = Color3.fromRGB(40, 44, 52),
        ElementHi  = Color3.fromRGB(50, 55, 66),
        Stroke     = Color3.fromRGB(55, 60, 72),
        Accent     = Color3.fromRGB(47, 111, 228),
        Text       = Color3.fromRGB(235, 237, 242),
        SubText    = Color3.fromRGB(145, 152, 168),
        Off        = Color3.fromRGB(65, 70, 82),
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

local function Corner(r)
    return New("UICorner", { CornerRadius = UDim.new(0, r or 6) })
end

local function Stroke(c, t)
    return New("UIStroke", {
        Color = c or Theme.Stroke,
        Thickness = t or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function Pad(l, t, r, b)
    return New("UIPadding", {
        PaddingLeft = UDim.new(0, l),
        PaddingTop = UDim.new(0, t),
        PaddingRight = UDim.new(0, r or l),
        PaddingBottom = UDim.new(0, b or t),
    })
end

local function List(pad, dir)
    return New("UIListLayout", {
        Padding = UDim.new(0, pad or 0),
        SortOrder = Enum.SortOrder.LayoutOrder,
        FillDirection = dir or Enum.FillDirection.Vertical,
    })
end

local TweenInfoFast = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TweenInfoMed  = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TweenInfoSoft = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local function Tween(o, info, props)
    local ti = typeof(info) == "number" and TweenInfo.new(info, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) or info
    local tw = TweenService:Create(o, ti, props)
    tw:Play()
    return tw
end

local function IsPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch
end

------------------------------------------------------------------ icons (Lucide)
local Lucide
task.spawn(function()
    local ok, res = pcall(function()
        return loadstring(game:HttpGet(Library.LucideSource))()
    end)
    if ok then
        Lucide = res
    else
        warn("[RevUI] Lucide module failed to load; icons disabled:", res)
    end
end)

function Library:ApplyIcon(img, icon)
    img.Image = ""
    if icon == nil then return end
    icon = self.IconOverrides[icon] or icon
    if type(icon) == "number" then
        img.Image = "rbxassetid://" .. icon
        return
    end
    if type(icon) ~= "string" then return end
    if icon:find("rbxasset") then
        img.Image = icon
        return
    end

    local tries = 0
    local function try()
        if not Lucide then
            tries += 1
            if tries > 40 then return end
            task.delay(0.25, try)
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
        Parent = parent,
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(size, size),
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
    local ok, data = pcall(function()
        return HttpService:JSONDecode(readfile(path))
    end)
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
    if isfile(path) then
        delfile(path)
        return true
    end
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
    local row = New("Frame", {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height or 34),
        BackgroundColor3 = Theme.Element,
    }, { Corner(8) })

    -- subtle hover
    row.MouseEnter:Connect(function()
        Tween(row, TweenInfoFast, { BackgroundColor3 = Theme.ElementHi })
    end)
    row.MouseLeave:Connect(function()
        Tween(row, TweenInfoFast, { BackgroundColor3 = Theme.Element })
    end)

    return row
end

local function RowLabel(row, text)
    return New("TextLabel", {
        Parent = row,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(0.55, 0, 1, 0),
        Text = text or "",
        TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = Theme.Text,
    })
end

local function BuildElements(holder, window)
    local S = {}

    function S:AddLabel(text)
        local l = New("TextLabel", {
            Parent = holder,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 18),
            Text = text,
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            TextColor3 = Theme.SubText,
            TextWrapped = true,
            AutomaticSize = Enum.AutomaticSize.Y,
        })
        return {
            SetText = function(_, t)
                l.Text = t
            end,
        }
    end

    function S:AddButton(o)
        local b = New("TextButton", {
            Parent = holder,
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = Theme.Accent,
            Text = o.Name or "Button",
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextColor3 = Color3.new(1, 1, 1),
            AutoButtonColor = false,
        }, { Corner(8) })

        b.MouseEnter:Connect(function()
            Tween(b, TweenInfoFast, {
                BackgroundColor3 = Theme.Accent:Lerp(Color3.new(1, 1, 1), 0.15),
            })
        end)
        b.MouseLeave:Connect(function()
            Tween(b, TweenInfoFast, { BackgroundColor3 = Theme.Accent })
        end)
        b.MouseButton1Down:Connect(function()
            Tween(b, 0.08, {
                BackgroundColor3 = Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.12),
            })
        end)
        b.MouseButton1Up:Connect(function()
            Tween(b, TweenInfoFast, {
                BackgroundColor3 = Theme.Accent:Lerp(Color3.new(1, 1, 1), 0.15),
            })
        end)
        b.MouseButton1Click:Connect(function()
            if o.Callback then task.spawn(o.Callback) end
        end)
        return b
    end

    function S:AddToggle(o)
        local row = RowBase(holder, 34)
        RowLabel(row, o.Name)

        local sw = New("TextButton", {
            Parent = row,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(40, 20),
            BackgroundColor3 = Theme.Off,
            Text = "",
            AutoButtonColor = false,
        }, { Corner(10) })

        local knob = New("Frame", {
            Parent = sw,
            Size = UDim2.fromOffset(14, 14),
            Position = UDim2.fromOffset(3, 3),
            BackgroundColor3 = Color3.new(1, 1, 1),
        }, { Corner(7) })

        local obj = { Type = "Toggle", Value = o.Default or false }

        local function render(animate)
            local on = obj.Value
            local ti = animate and TweenInfoMed or TweenInfo.new(0)
            Tween(sw, ti, { BackgroundColor3 = on and Theme.Accent or Theme.Off })
            Tween(knob, ti, {
                Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3),
            })
        end

        function obj:Set(v)
            self.Value = v and true or false
            render(true)
            Fire(self, o.Callback)
        end

        sw.MouseButton1Click:Connect(function()
            obj:Set(not obj.Value)
        end)

        render(false)
        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    function S:AddSlider(o)
        local min, max, inc = o.Min or 0, o.Max or 100, o.Increment or 1
        local row = RowBase(holder, 48)
        RowLabel(row, o.Name)

        local valLabel = New("TextLabel", {
            Parent = row,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -12, 0, 2),
            Size = UDim2.fromOffset(80, 22),
            TextXAlignment = Enum.TextXAlignment.Right,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextColor3 = Theme.SubText,
            Text = "",
        })

        local track = New("Frame", {
            Parent = row,
            Position = UDim2.new(0, 12, 0, 30),
            Size = UDim2.new(1, -24, 0, 6),
            BackgroundColor3 = Theme.Off,
        }, { Corner(3) })

        local fill = New("Frame", {
            Parent = track,
            Size = UDim2.fromScale(0, 1),
            BackgroundColor3 = Theme.Accent,
        }, { Corner(3) })

        local knob = New("Frame", {
            Parent = track,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0, 0.5),
            Size = UDim2.fromOffset(12, 12),
            BackgroundColor3 = Color3.new(1, 1, 1),
            ZIndex = 2,
        }, { Corner(6) })

        local obj = { Type = "Slider", Value = o.Default or min }

        function obj:Set(v, animate)
            v = math.clamp(tonumber(v) or min, min, max)
            v = math.floor(v / inc + 0.5) * inc
            v = tonumber(string.format("%.6f", v))
            self.Value = v
            local scale = (max - min) == 0 and 0 or (v - min) / (max - min)
            local ti = animate == false and TweenInfo.new(0) or TweenInfoFast
            Tween(fill, ti, { Size = UDim2.fromScale(scale, 1) })
            Tween(knob, ti, { Position = UDim2.fromScale(scale, 0.5) })
            valLabel.Text = tostring(v) .. (o.Suffix or "")
            Fire(self, o.Callback)
        end

        local dragging = false
        local function update(x)
            local rel = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            obj:Set(min + (max - min) * rel, false)
        end

        track.InputBegan:Connect(function(i)
            if IsPress(i) then
                dragging = true
                update(i.Position.X)
            end
        end)
        knob.InputBegan:Connect(function(i)
            if IsPress(i) then
                dragging = true
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                update(i.Position.X)
            end
        end)
        UIS.InputEnded:Connect(function(i)
            if IsPress(i) then dragging = false end
        end)

        obj:Set(obj.Value, false)
        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    function S:AddInput(o)
        local row = RowBase(holder, 34)
        RowLabel(row, o.Name)

        local box = New("TextBox", {
            Parent = row,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(130, 24),
            BackgroundColor3 = Theme.Background,
            Text = o.Default or "",
            PlaceholderText = o.Placeholder or "",
            PlaceholderColor3 = Theme.SubText,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            ClearTextOnFocus = false,
        }, { Corner(6), Stroke() })

        local obj = { Type = "Input", Value = o.Default or "" }

        function obj:Set(v)
            v = tostring(v)
            if o.Numeric then v = tostring(tonumber(v) or 0) end
            self.Value = v
            box.Text = v
            Fire(self, o.Callback)
        end

        box.Focused:Connect(function()
            Tween(box, TweenInfoFast, { BackgroundColor3 = Theme.ElementHi })
        end)
        box.FocusLost:Connect(function()
            Tween(box, TweenInfoFast, { BackgroundColor3 = Theme.Background })
            obj:Set(box.Text)
        end)

        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    function S:AddDropdown(o)
        local multi = o.Multi
        local obj = {
            Type = "Dropdown",
            Values = o.Values or {},
            Value = multi and (o.Default or {}) or o.Default,
        }

        local container = New("Frame", {
            Parent = holder,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = Theme.Element,
            ClipsDescendants = true,
        }, { Corner(8), List(0) })

        local list
        -- hover on container
        container.MouseEnter:Connect(function()
            if not list or not list.Visible then
                Tween(container, TweenInfoFast, { BackgroundColor3 = Theme.ElementHi })
            end
        end)
        container.MouseLeave:Connect(function()
            if not list or not list.Visible then
                Tween(container, TweenInfoFast, { BackgroundColor3 = Theme.Element })
            end
        end)

        local header = New("TextButton", {
            Parent = container,
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundTransparency = 1,
            Text = "",
            LayoutOrder = 1,
        })
        RowLabel(header, o.Name)

        local valLabel = New("TextLabel", {
            Parent = header,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -28, 0, 0),
            Size = UDim2.new(0.4, 0, 1, 0),
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            TextColor3 = Theme.SubText,
            Text = "",
        })

        local arrow = New("TextLabel", {
            Parent = header,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -10, 0, 0),
            Size = UDim2.fromOffset(16, 34),
            Text = "▾",
            Font = Enum.Font.GothamBold,
            TextSize = 14,
            TextColor3 = Theme.SubText,
        })

        list = New("Frame", {
            Parent = container,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Visible = false,
            LayoutOrder = 2,
        }, { List(3), Pad(8, 0, 8, 8) })

        local function isSelected(v)
            if multi then return table.find(obj.Value, v) ~= nil end
            return obj.Value == v
        end

        local function renderText()
            if multi then
                valLabel.Text = #obj.Value > 0 and table.concat(obj.Value, ", ") or "None"
            else
                valLabel.Text = obj.Value and tostring(obj.Value) or "None"
            end
        end

        local function rebuild()
            for _, c in ipairs(list:GetChildren()) do
                if c:IsA("TextButton") then c:Destroy() end
            end
            for _, v in ipairs(obj.Values) do
                local selected = isSelected(v)
                local b = New("TextButton", {
                    Parent = list,
                    Size = UDim2.new(1, 0, 0, 28),
                    AutoButtonColor = false,
                    Text = tostring(v),
                    BackgroundColor3 = selected and Theme.Accent or Theme.ElementHi,
                    TextColor3 = Theme.Text,
                    Font = Enum.Font.Gotham,
                    TextSize = 12,
                }, { Corner(6) })

                b.MouseEnter:Connect(function()
                    if not isSelected(v) then
                        Tween(b, TweenInfoFast, {
                            BackgroundColor3 = Theme.ElementHi:Lerp(Theme.Accent, 0.25),
                        })
                    end
                end)
                b.MouseLeave:Connect(function()
                    Tween(b, TweenInfoFast, {
                        BackgroundColor3 = isSelected(v) and Theme.Accent or Theme.ElementHi,
                    })
                end)

                b.MouseButton1Click:Connect(function()
                    if multi then
                        local i = table.find(obj.Value, v)
                        if i then
                            table.remove(obj.Value, i)
                        else
                            table.insert(obj.Value, v)
                        end
                        obj:Set(obj.Value)
                    else
                        obj:Set(v)
                        list.Visible = false
                        arrow.Text = "▾"
                        Tween(container, TweenInfoFast, { BackgroundColor3 = Theme.Element })
                    end
                end)
            end
        end

        function obj:Set(v)
            if multi then
                self.Value = type(v) == "table" and v or {}
            else
                self.Value = v
            end
            renderText()
            rebuild()
            Fire(self, o.Callback)
        end

        function obj:Refresh(values, keep)
            self.Values = values
            if not keep then
                self.Value = multi and {} or nil
            end
            renderText()
            rebuild()
        end

        header.MouseButton1Click:Connect(function()
            list.Visible = not list.Visible
            arrow.Text = list.Visible and "▴" or "▾"
            if list.Visible then
                Tween(container, TweenInfoFast, { BackgroundColor3 = Theme.ElementHi })
            else
                Tween(container, TweenInfoFast, { BackgroundColor3 = Theme.Element })
            end
        end)

        renderText()
        rebuild()
        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    return S
end

------------------------------------------------------------------ window
function Library:CreateWindow(cfg)
    cfg = cfg or {}
    if cfg.Folder then Library.Folder = cfg.Folder end

    local Window = {
        Tabs = {},
        ActiveTab = nil,
    }

    local gui = New("ScreenGui", {
        Name = "RevUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
    })
    local ok = pcall(function()
        gui.Parent = (gethui and gethui()) or CoreGui
    end)
    if not ok or not gui.Parent then
        gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    end
    Window.Gui = gui

    local size = cfg.Size or Vector2.new(580, 380)

    -- entrance animation container
    local main = New("Frame", {
        Parent = gui,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(size.X, size.Y),
        BackgroundColor3 = Theme.Background,
        ClipsDescendants = true,
        BackgroundTransparency = 1,
    }, { Corner(10), Stroke() })
    Window.Main = main

    -- fade + scale in
    main.Size = UDim2.fromOffset(size.X * 0.94, size.Y * 0.94)
    Tween(main, TweenInfoSoft, {
        Size = UDim2.fromOffset(size.X, size.Y),
        BackgroundTransparency = 0,
    })

    -- title bar
    local titlebar = New("Frame", {
        Parent = main,
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = Theme.Topbar,
    }, { Corner(10) })

    -- cover bottom corners of titlebar so only top is rounded
    New("Frame", {
        Parent = titlebar,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 12),
        BackgroundColor3 = Theme.Topbar,
        BorderSizePixel = 0,
    })

    Icon(titlebar, cfg.Icon or "zap", 16, Theme.Accent).Position = UDim2.fromOffset(12, 9)

    New("TextLabel", {
        Parent = titlebar,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(34, 0),
        Size = UDim2.new(1, -100, 1, 0),
        Text = cfg.Title or "RevUI",
        TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = Theme.Text,
    })

    local function TitleBtn(txt, x, cb)
        local b = New("TextButton", {
            Parent = titlebar,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, x, 0, 0),
            Size = UDim2.fromOffset(30, 34),
            BackgroundTransparency = 1,
            Text = txt,
            Font = Enum.Font.GothamBold,
            TextSize = 15,
            TextColor3 = Theme.SubText,
        })
        b.MouseEnter:Connect(function()
            Tween(b, TweenInfoFast, { TextColor3 = Theme.Text })
        end)
        b.MouseLeave:Connect(function()
            Tween(b, TweenInfoFast, { TextColor3 = Theme.SubText })
        end)
        b.MouseButton1Click:Connect(cb)
        return b
    end

    TitleBtn("✕", -4, function()
        Tween(main, TweenInfoMed, {
            Size = UDim2.fromOffset(size.X * 0.94, size.Y * 0.94),
            BackgroundTransparency = 1,
        })
        task.delay(0.28, function()
            gui:Destroy()
        end)
    end)

    local minimized = false
    TitleBtn("–", -34, function()
        minimized = not minimized
        if minimized then
            Tween(main, TweenInfoMed, { Size = UDim2.fromOffset(size.X, 34) })
        else
            Tween(main, TweenInfoMed, { Size = UDim2.fromOffset(size.X, size.Y) })
        end
    end)

    -- dragging
    do
        local dragging, startPos, dragStart
        titlebar.InputBegan:Connect(function(i)
            if IsPress(i) then
                dragging, dragStart, startPos = true, i.Position, main.Position
                i.Changed:Connect(function()
                    if i.UserInputState == Enum.UserInputState.End then
                        dragging = false
                    end
                end)
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - dragStart
                main.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + d.X,
                    startPos.Y.Scale, startPos.Y.Offset + d.Y
                )
            end
        end)
    end

    -- tab bar
    local tabbar = New("ScrollingFrame", {
        Parent = main,
        Position = UDim2.fromOffset(0, 34),
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = Theme.Topbar,
        BorderSizePixel = 0,
        ScrollBarThickness = 0,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
    }, {
        List(4, Enum.FillDirection.Horizontal),
        Pad(8, 4, 8, 0),
    })
    tabbar:FindFirstChildOfClass("UIListLayout").VerticalAlignment = Enum.VerticalAlignment.Center

    New("Frame", {
        Parent = main,
        Position = UDim2.fromOffset(0, 72),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
    })

    -- body (no bottom bar anymore)
    local body = New("Frame", {
        Parent = main,
        Position = UDim2.fromOffset(0, 73),
        Size = UDim2.new(1, 0, 1, -73),
        BackgroundTransparency = 1,
    })

    -- notifications
    local toasts = New("Frame", {
        Parent = gui,
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -16, 1, -16),
        Size = UDim2.fromOffset(260, 420),
        BackgroundTransparency = 1,
    }, {
        New("UIListLayout", {
            Padding = UDim.new(0, 8),
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    function Window:Notify(title, text, duration)
        local t = New("Frame", {
            Parent = toasts,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = Theme.Panel,
            BackgroundTransparency = 1,
        }, {
            Corner(8),
            Stroke(),
            Pad(12, 10),
            List(3),
        })

        New("TextLabel", {
            Parent = t,
            Size = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1,
            Text = title,
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextColor3 = Theme.Text,
        })
        New("TextLabel", {
            Parent = t,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Text = text or "",
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            TextColor3 = Theme.SubText,
        })

        -- slide + fade in
        t.Position = UDim2.fromOffset(40, 0)
        Tween(t, TweenInfoSoft, {
            BackgroundTransparency = 0,
            Position = UDim2.fromOffset(0, 0),
        })

        task.delay(duration or 3.2, function()
            local tw = Tween(t, TweenInfoMed, {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 0),
            })
            tw.Completed:Connect(function()
                t:Destroy()
            end)
        end)
    end

    ------------------------------------------------------------ tabs
    function Window:SelectTab(tab)
        for _, t in ipairs(self.Tabs) do
            local on = t == tab
            t.Frame.Visible = on
            t.Underline.Visible = on
            Tween(t.Label, TweenInfoFast, {
                TextColor3 = on and Theme.Text or Theme.SubText,
            })
            Tween(t.IconImg, TweenInfoFast, {
                ImageColor3 = on and Theme.Accent or Theme.SubText,
            })
        end
        self.ActiveTab = tab
    end

    function Window:AddTab(o)
        local Tab = { Pages = {}, HasSidebar = false }

        local btn = New("TextButton", {
            Parent = tabbar,
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.new(0, 0, 1, -4),
            BackgroundTransparency = 1,
            Text = "",
        }, {
            Pad(10, 0),
            New("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                Padding = UDim.new(0, 6),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        Tab.IconImg = Icon(btn, o.Icon, 15, Theme.SubText)
        Tab.Label = New("TextLabel", {
            Parent = btn,
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromOffset(0, 20),
            BackgroundTransparency = 1,
            Text = o.Name,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = Theme.SubText,
            LayoutOrder = 2,
        })
        Tab.Underline = New("Frame", {
            Parent = btn,
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 2),
            BackgroundColor3 = Theme.Accent,
            Visible = false,
            BorderSizePixel = 0,
        }, { Corner(1) })

        Tab.Frame = New("Frame", {
            Parent = body,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Visible = false,
        })

        Tab.Sidebar = New("Frame", {
            Parent = Tab.Frame,
            Size = UDim2.new(0, 48, 1, 0),
            BackgroundColor3 = Theme.Topbar,
            Visible = false,
        }, {
            List(6),
            Pad(9, 10),
        })

        Tab.Holder = New("Frame", {
            Parent = Tab.Frame,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
        })

        function Tab:SelectPage(page)
            for _, p in ipairs(self.Pages) do
                p.Scroll.Visible = p == page
                if p.SideBtn then
                    Tween(p.SideBtn, TweenInfoFast, {
                        BackgroundColor3 = p == page and Theme.Accent or Theme.Element,
                    })
                end
            end
        end

        function Tab:AddPage(po)
            local page = {}
            page.Scroll = New("ScrollingFrame", {
                Parent = self.Holder,
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ScrollBarThickness = 3,
                ScrollBarImageColor3 = Theme.Stroke,
                CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                Visible = false,
            }, { List(10), Pad(12, 12) })

            if po and po.Name ~= "__default" then
                self.HasSidebar = true
                self.Sidebar.Visible = true
                self.Holder.Position = UDim2.fromOffset(48, 0)
                self.Holder.Size = UDim2.new(1, -48, 1, 0)

                page.SideBtn = New("TextButton", {
                    Parent = self.Sidebar,
                    Size = UDim2.fromOffset(30, 30),
                    BackgroundColor3 = Theme.Element,
                    Text = "",
                    AutoButtonColor = false,
                }, { Corner(8) })

                local ic = Icon(page.SideBtn, po.Icon, 15)
                ic.AnchorPoint = Vector2.new(0.5, 0.5)
                ic.Position = UDim2.fromScale(0.5, 0.5)

                page.SideBtn.MouseEnter:Connect(function()
                    if self.Pages[1] and page.Scroll.Visible == false then
                        Tween(page.SideBtn, TweenInfoFast, {
                            BackgroundColor3 = Theme.ElementHi,
                        })
                    end
                end)
                page.SideBtn.MouseLeave:Connect(function()
                    if page.Scroll.Visible == false then
                        Tween(page.SideBtn, TweenInfoFast, {
                            BackgroundColor3 = Theme.Element,
                        })
                    end
                end)
                page.SideBtn.MouseButton1Click:Connect(function()
                    self:SelectPage(page)
                end)
            end

            function page:AddSection(so)
                local card = New("Frame", {
                    Parent = page.Scroll,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundColor3 = Theme.Panel,
                }, {
                    Corner(10),
                    Stroke(),
                    Pad(12, 12),
                    List(8),
                })

                if so and so.Name then
                    New("TextLabel", {
                        Parent = card,
                        Size = UDim2.new(1, 0, 0, 16),
                        BackgroundTransparency = 1,
                        Text = so.Name,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        Font = Enum.Font.GothamBold,
                        TextSize = 13,
                        TextColor3 = Theme.Text,
                    })
                end

                return BuildElements(card, Window)
            end

            table.insert(self.Pages, page)
            if #self.Pages == 1 then self:SelectPage(page) end
            return page
        end

        function Tab:AddSection(so)
            if not self.Default then
                self.Default = (#self.Pages > 0 and self.Pages[1])
                    or self:AddPage({ Name = "__default" })
            end
            return self.Default:AddSection(so)
        end

        btn.MouseButton1Click:Connect(function()
            Window:SelectTab(Tab)
        end)

        table.insert(self.Tabs, Tab)
        if #self.Tabs == 1 then self:SelectTab(Tab) end
        return Tab
    end

    ------------------------------------------------------------ built-in config tab
    function Window:AddConfigTab(o)
        o = o or {}
        local tab = self:AddTab({ Name = o.Name or "Config", Icon = o.Icon or "save" })
        local sec = tab:AddSection({ Name = "Save System" })

        local nameBox = sec:AddInput({
            Name = "Config name",
            Flag = "__cfg_name",
            Ignore = true,
            Placeholder = "my config",
        })
        local dd = sec:AddDropdown({
            Name = "Saved configs",
            Flag = "__cfg_pick",
            Ignore = true,
            Values = Library:GetConfigs(),
        })

        local function refresh()
            dd:Refresh(Library:GetConfigs())
        end

        local function result(ok, err, msg)
            Window:Notify(ok and "Success" or "Error", ok and msg or err)
        end

        sec:AddButton({
            Name = "Save / Create",
            Callback = function()
                local name = nameBox.Value ~= "" and nameBox.Value or dd.Value
                local ok, err = Library:SaveConfig(name)
                result(ok, err, "Saved '" .. tostring(name) .. "'")
                refresh()
            end,
        })
        sec:AddButton({
            Name = "Load",
            Callback = function()
                local ok, err = Library:LoadConfig(dd.Value)
                result(ok, err, "Loaded '" .. tostring(dd.Value) .. "'")
            end,
        })
        sec:AddButton({
            Name = "Delete",
            Callback = function()
                local ok, err = Library:DeleteConfig(dd.Value)
                result(ok, err, "Deleted '" .. tostring(dd.Value) .. "'")
                refresh()
            end,
        })
        sec:AddButton({
            Name = "Set as autoload",
            Callback = function()
                if dd.Value then
                    Library:SetAutoload(dd.Value)
                    result(true, nil, "'" .. dd.Value .. "' will autoload")
                end
            end,
        })
        sec:AddButton({
            Name = "Refresh list",
            Callback = refresh,
        })

        if not fs then
            sec:AddLabel("Your executor doesn't expose file functions, so saving is unavailable.")
        end

        return tab
    end

    return Window
end

return Library
