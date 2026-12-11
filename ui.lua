--[[
    RevUI - dark Roblox UI library
    Layout inspired by Atlas: left sidebar nav, clean cards, icon dropdowns.
    Red accent theme. Lucide icons + rbxassetid support.
]]

local Players      = game:GetService("Players")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService  = game:GetService("HttpService")
local CoreGui      = game:GetService("CoreGui")

local Library = {
    Options = {},
    Flags = {},
    Folder = "RevUI",
    IconOverrides = {},
    LucideSource = "https://github.com/latte-soft/lucide-roblox/releases/latest/download/lucide-roblox.luau",
    Theme = {
        Background = Color3.fromRGB(18, 18, 22),
        Sidebar    = Color3.fromRGB(22, 22, 28),
        Topbar     = Color3.fromRGB(26, 26, 32),
        Panel      = Color3.fromRGB(28, 28, 34),
        Element    = Color3.fromRGB(34, 34, 42),
        ElementHi  = Color3.fromRGB(44, 44, 54),
        Stroke     = Color3.fromRGB(48, 48, 58),
        Accent     = Color3.fromRGB(210, 45, 55),
        AccentDim  = Color3.fromRGB(160, 35, 42),
        Text       = Color3.fromRGB(235, 235, 240),
        SubText    = Color3.fromRGB(140, 140, 155),
        Off        = Color3.fromRGB(55, 55, 68),
        Good       = Color3.fromRGB(70, 190, 110),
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
    for _, c in ipairs(children or {}) do
        c.Parent = o
    end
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
        PaddingLeft   = UDim.new(0, l),
        PaddingTop    = UDim.new(0, t),
        PaddingRight  = UDim.new(0, r or l),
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

local TI = {
    Fast = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    Med  = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    Soft = TweenInfo.new(0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
}

local function Tween(obj, info, props)
    local ti = typeof(info) == "number"
        and TweenInfo.new(info, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        or info
    local tw = TweenService:Create(obj, ti, props)
    tw:Play()
    return tw
end

local function IsPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch
end

------------------------------------------------------------------ icons
local Lucide
task.spawn(function()
    local ok, res = pcall(function()
        return loadstring(game:HttpGet(Library.LucideSource))()
    end)
    if ok then
        Lucide = res
    else
        warn("[RevUI] Lucide failed to load:", res)
    end
end)

function Library:ApplyIcon(img, icon)
    if not img then return end
    img.Image = ""
    img.ImageRectSize = Vector2.zero
    img.ImageRectOffset = Vector2.zero
    if icon == nil or icon == "" then return end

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
            if tries > 50 then return end
            task.delay(0.2, try)
            return
        end
        local ok, a = pcall(Lucide.GetAsset, icon, 48)
        if ok and a then
            img.Image = a.Url or a.Image or a.Id or ""
            img.ImageRectSize = a.ImageRectSize or Vector2.zero
            img.ImageRectOffset = a.ImageRectPosition or a.ImageRectOffset or Vector2.zero
        end
    end
    try()
end

local function MakeIcon(parent, icon, size, color)
    local img = New("ImageLabel", {
        Parent = parent,
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(size, size),
        ImageColor3 = color or Theme.Text,
        ScaleType = Enum.ScaleType.Fit,
    })
    Library:ApplyIcon(img, icon)
    return img
end

-- normalize dropdown entry: string | {Name=, Icon=, Color=}
local function ParseEntry(entry)
    if type(entry) == "table" then
        return {
            Name  = tostring(entry.Name or entry[1] or ""),
            Icon  = entry.Icon or entry[2],
            Color = entry.Color or entry.IconColor,
        }
    end
    return { Name = tostring(entry), Icon = nil, Color = nil }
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

------------------------------------------------------------------ register / fire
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

------------------------------------------------------------------ elements
local function BuildElements(holder)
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
            SetText = function(_, t) l.Text = t end,
        }
    end

    function S:AddButton(o)
        local b = New("TextButton", {
            Parent = holder,
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = Theme.Accent,
            Text = o.Name or "Button",
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextColor3 = Color3.new(1, 1, 1),
            AutoButtonColor = false,
        }, { Corner(6) })

        b.MouseEnter:Connect(function()
            Tween(b, TI.Fast, { BackgroundColor3 = Theme.Accent:Lerp(Color3.new(1,1,1), 0.12) })
        end)
        b.MouseLeave:Connect(function()
            Tween(b, TI.Fast, { BackgroundColor3 = Theme.Accent })
        end)
        b.MouseButton1Down:Connect(function()
            Tween(b, 0.06, { BackgroundColor3 = Theme.AccentDim })
        end)
        b.MouseButton1Up:Connect(function()
            Tween(b, TI.Fast, { BackgroundColor3 = Theme.Accent:Lerp(Color3.new(1,1,1), 0.12) })
        end)
        b.MouseButton1Click:Connect(function()
            if o.Callback then task.spawn(o.Callback) end
        end)
        return b
    end

    function S:AddToggle(o)
        local row = New("Frame", {
            Parent = holder,
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = Theme.Element,
        }, { Corner(6) })

        New("TextLabel", {
            Parent = row,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -60, 1, 0),
            Text = o.Name or "",
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = Theme.Text,
        })

        local sw = New("TextButton", {
            Parent = row,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(38, 20),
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

        local obj = { Type = "Toggle", Value = o.Default == true }

        local function render(anim)
            local on = obj.Value
            local ti = anim and TI.Med or TweenInfo.new(0)
            Tween(sw, ti, { BackgroundColor3 = on and Theme.Accent or Theme.Off })
            Tween(knob, ti, { Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) })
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
        local min = o.Min or 0
        local max = o.Max or 100
        local inc = o.Increment or 1

        local row = New("Frame", {
            Parent = holder,
            Size = UDim2.new(1, 0, 0, 46),
            BackgroundColor3 = Theme.Element,
        }, { Corner(6) })

        New("TextLabel", {
            Parent = row,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 2),
            Size = UDim2.new(0.55, 0, 0, 20),
            Text = o.Name or "",
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = Theme.Text,
        })

        local valLabel = New("TextLabel", {
            Parent = row,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -12, 0, 2),
            Size = UDim2.fromOffset(70, 20),
            TextXAlignment = Enum.TextXAlignment.Right,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextColor3 = Theme.SubText,
            Text = "",
        })

        local track = New("Frame", {
            Parent = row,
            Position = UDim2.new(0, 12, 0, 28),
            Size = UDim2.new(1, -24, 0, 5),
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
            Size = UDim2.fromOffset(11, 11),
            BackgroundColor3 = Color3.new(1, 1, 1),
            ZIndex = 2,
        }, { Corner(6) })

        local obj = { Type = "Slider", Value = o.Default or min }

        function obj:Set(v, anim)
            v = math.clamp(tonumber(v) or min, min, max)
            v = math.floor(v / inc + 0.5) * inc
            v = tonumber(string.format("%.6f", v))
            self.Value = v
            local scale = (max - min) == 0 and 0 or (v - min) / (max - min)
            local ti = (anim == false) and TweenInfo.new(0) or TI.Fast
            Tween(fill, ti, { Size = UDim2.fromScale(scale, 1) })
            Tween(knob, ti, { Position = UDim2.fromScale(scale, 0.5) })
            valLabel.Text = tostring(v) .. (o.Suffix or "")
            Fire(self, o.Callback)
        end

        local dragging = false
        local function update(x)
            local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            obj:Set(min + (max - min) * rel, false)
        end

        local function beginDrag(i)
            if IsPress(i) then
                dragging = true
                update(i.Position.X)
            end
        end

        track.InputBegan:Connect(beginDrag)
        knob.InputBegan:Connect(beginDrag)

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
        local row = New("Frame", {
            Parent = holder,
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = Theme.Element,
        }, { Corner(6) })

        New("TextLabel", {
            Parent = row,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(0.4, 0, 1, 0),
            Text = o.Name or "",
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = Theme.Text,
        })

        local box = New("TextBox", {
            Parent = row,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.fromOffset(140, 24),
            BackgroundColor3 = Theme.Background,
            Text = o.Default or "",
            PlaceholderText = o.Placeholder or "",
            PlaceholderColor3 = Theme.SubText,
            TextColor3 = Theme.Text,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            ClearTextOnFocus = false,
        }, { Corner(5), Stroke() })

        local obj = { Type = "Input", Value = o.Default or "" }

        function obj:Set(v)
            v = tostring(v)
            if o.Numeric then v = tostring(tonumber(v) or 0) end
            self.Value = v
            box.Text = v
            Fire(self, o.Callback)
        end

        box.Focused:Connect(function()
            Tween(box, TI.Fast, { BackgroundColor3 = Theme.ElementHi })
        end)
        box.FocusLost:Connect(function()
            Tween(box, TI.Fast, { BackgroundColor3 = Theme.Background })
            obj:Set(box.Text)
        end)

        Register(o.Flag or o.Name, obj, o.Ignore)
        return obj
    end

    -- Dropdown with icon support
    -- Values can be strings or { Name = "...", Icon = "lucide-name" | number, Color = Color3 }
    function S:AddDropdown(o)
        local multi = o.Multi == true
        local rawValues = o.Values or {}
        local entries = {}
        for _, v in ipairs(rawValues) do
            table.insert(entries, ParseEntry(v))
        end

        local obj = {
            Type = "Dropdown",
            Values = entries,
            Value = multi and (o.Default or {}) or o.Default,
        }

        local open = false

        local container = New("Frame", {
            Parent = holder,
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = Theme.Element,
            ClipsDescendants = true,
        }, { Corner(6) })

        local header = New("TextButton", {
            Parent = container,
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundTransparency = 1,
            Text = "",
            ZIndex = 2,
        })

        New("TextLabel", {
            Parent = header,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(0.4, 0, 1, 0),
            Text = o.Name or "",
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = Theme.Text,
        })

        local valLabel = New("TextLabel", {
            Parent = header,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -28, 0, 0),
            Size = UDim2.new(0.5, 0, 1, 0),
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
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            Text = "▾",
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextColor3 = Theme.SubText,
        })

        local listFrame = New("Frame", {
            Parent = container,
            Position = UDim2.fromOffset(0, 32),
            Size = UDim2.new(1, 0, 0, 0),
            BackgroundTransparency = 1,
            Visible = false,
        }, { List(2), Pad(6, 2, 6, 6) })

        local function isSelected(name)
            if multi then
                return table.find(obj.Value, name) ~= nil
            end
            return obj.Value == name
        end

        local function renderText()
            if multi then
                if type(obj.Value) == "table" and #obj.Value > 0 then
                    valLabel.Text = table.concat(obj.Value, ", ")
                else
                    valLabel.Text = "None"
                end
            else
                valLabel.Text = obj.Value and tostring(obj.Value) or "None"
            end
        end

        local function setOpen(state)
            open = state
            listFrame.Visible = state
            arrow.Text = state and "▴" or "▾"
            if state then
                local count = #obj.Values
                local h = 32 + math.min(count, 8) * 28 + 8
                container.Size = UDim2.new(1, 0, 0, h)
                if count > 8 then
                    listFrame.Size = UDim2.new(1, 0, 0, 8 * 28 + 4)
                else
                    listFrame.Size = UDim2.new(1, 0, 0, count * 28 + 4)
                end
            else
                container.Size = UDim2.new(1, 0, 0, 32)
            end
        end

        local function rebuild()
            for _, c in ipairs(listFrame:GetChildren()) do
                if c:IsA("TextButton") then c:Destroy() end
            end

            for _, entry in ipairs(obj.Values) do
                local selected = isSelected(entry.Name)

                local btn = New("TextButton", {
                    Parent = listFrame,
                    Size = UDim2.new(1, 0, 0, 26),
                    BackgroundColor3 = selected and Theme.Accent or Theme.ElementHi,
                    Text = "",
                    AutoButtonColor = false,
                }, { Corner(5) })

                local iconSize = 16
                local textX = 8
                if entry.Icon then
                    local ic = MakeIcon(btn, entry.Icon, iconSize, entry.Color or Theme.Text)
                    ic.Position = UDim2.fromOffset(8, (26 - iconSize) / 2)
                    ic.ImageColor3 = entry.Color or (selected and Color3.new(1,1,1) or Theme.Text)
                    textX = 8 + iconSize + 6
                end

                New("TextLabel", {
                    Parent = btn,
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(textX, 0),
                    Size = UDim2.new(1, -textX - 6, 1, 0),
                    Text = entry.Name,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Font = Enum.Font.Gotham,
                    TextSize = 12,
                    TextColor3 = Theme.Text,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })

                btn.MouseEnter:Connect(function()
                    if not isSelected(entry.Name) then
                        Tween(btn, TI.Fast, {
                            BackgroundColor3 = Theme.ElementHi:Lerp(Theme.Accent, 0.3),
                        })
                    end
                end)
                btn.MouseLeave:Connect(function()
                    Tween(btn, TI.Fast, {
                        BackgroundColor3 = isSelected(entry.Name) and Theme.Accent or Theme.ElementHi,
                    })
                end)

                btn.MouseButton1Click:Connect(function()
                    if multi then
                        local t = type(obj.Value) == "table" and obj.Value or {}
                        local idx = table.find(t, entry.Name)
                        if idx then
                            table.remove(t, idx)
                        else
                            table.insert(t, entry.Name)
                        end
                        obj:Set(t)
                    else
                        obj:Set(entry.Name)
                        setOpen(false)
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
            self.Values = {}
            for _, v in ipairs(values or {}) do
                table.insert(self.Values, ParseEntry(v))
            end
            if not keep then
                self.Value = multi and {} or nil
            end
            renderText()
            rebuild()
            if open then setOpen(true) end
        end

        header.MouseButton1Click:Connect(function()
            setOpen(not open)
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

    local Window = { Tabs = {}, ActiveTab = nil }

    local gui = New("ScreenGui", {
        Name = "RevUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
    })
    pcall(function()
        gui.Parent = (gethui and gethui()) or CoreGui
    end)
    if not gui.Parent then
        gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    end
    Window.Gui = gui

    local size = cfg.Size or Vector2.new(620, 400)
    local sidebarW = cfg.SidebarWidth or 150

    local main = New("Frame", {
        Parent = gui,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(size.X * 0.96, size.Y * 0.96),
        BackgroundColor3 = Theme.Background,
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, { Corner(10), Stroke() })
    Window.Main = main

    Tween(main, TI.Soft, {
        Size = UDim2.fromOffset(size.X, size.Y),
        BackgroundTransparency = 0,
    })

    -- title bar
    local titlebar = New("Frame", {
        Parent = main,
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Theme.Topbar,
    }, { Corner(10) })

    New("Frame", {
        Parent = titlebar,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 14),
        BackgroundColor3 = Theme.Topbar,
        BorderSizePixel = 0,
    })

    MakeIcon(titlebar, cfg.Icon or "zap", 16, Theme.Accent).Position = UDim2.fromOffset(12, 10)

    New("TextLabel", {
        Parent = titlebar,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(34, 0),
        Size = UDim2.new(1, -100, 1, 0),
        Text = cfg.Title or "RevUI",
        TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = Theme.Text,
    })

    local function TitleBtn(txt, x, cb)
        local b = New("TextButton", {
            Parent = titlebar,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, x, 0, 0),
            Size = UDim2.fromOffset(32, 36),
            BackgroundTransparency = 1,
            Text = txt,
            Font = Enum.Font.GothamBold,
            TextSize = 16,
            TextColor3 = Theme.SubText,
        })
        b.MouseEnter:Connect(function()
            Tween(b, TI.Fast, { TextColor3 = Theme.Text })
        end)
        b.MouseLeave:Connect(function()
            Tween(b, TI.Fast, { TextColor3 = Theme.SubText })
        end)
        b.MouseButton1Click:Connect(cb)
        return b
    end

    TitleBtn("✕", -2, function()
        Tween(main, TI.Med, {
            Size = UDim2.fromOffset(size.X * 0.96, size.Y * 0.96),
            BackgroundTransparency = 1,
        })
        task.delay(0.25, function()
            if gui then gui:Destroy() end
        end)
    end)

    local minimized = false
    TitleBtn("–", -34, function()
        minimized = not minimized
        Tween(main, TI.Med, {
            Size = minimized
                and UDim2.fromOffset(size.X, 36)
                or UDim2.fromOffset(size.X, size.Y),
        })
    end)

    -- drag
    do
        local dragging, dragStart, startPos
        titlebar.InputBegan:Connect(function(i)
            if IsPress(i) then
                dragging = true
                dragStart = i.Position
                startPos = main.Position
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

    -- body
    local body = New("Frame", {
        Parent = main,
        Position = UDim2.fromOffset(0, 36),
        Size = UDim2.new(1, 0, 1, -36),
        BackgroundTransparency = 1,
    })

    -- left sidebar
    local sidebar = New("Frame", {
        Parent = body,
        Size = UDim2.new(0, sidebarW, 1, 0),
        BackgroundColor3 = Theme.Sidebar,
    })

    local sideList = New("ScrollingFrame", {
        Parent = sidebar,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.Stroke,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }, { List(4), Pad(8, 10, 8, 10) })

    -- divider
    New("Frame", {
        Parent = body,
        Position = UDim2.fromOffset(sidebarW, 0),
        Size = UDim2.new(0, 1, 1, 0),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
    })

    -- content area
    local content = New("Frame", {
        Parent = body,
        Position = UDim2.fromOffset(sidebarW + 1, 0),
        Size = UDim2.new(1, -(sidebarW + 1), 1, 0),
        BackgroundTransparency = 1,
    })

    -- notifications
    local toasts = New("Frame", {
        Parent = gui,
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -14, 1, -14),
        Size = UDim2.fromOffset(250, 400),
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
        }, { Corner(8), Stroke(), Pad(12, 10), List(3) })

        New("TextLabel", {
            Parent = t,
            Size = UDim2.new(1, 0, 0, 15),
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

        t.Position = UDim2.fromOffset(30, 0)
        Tween(t, TI.Soft, {
            BackgroundTransparency = 0,
            Position = UDim2.fromOffset(0, 0),
        })

        task.delay(duration or 3, function()
            local tw = Tween(t, TI.Med, {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(24, 0),
            })
            tw.Completed:Connect(function()
                t:Destroy()
            end)
        end)
    end

    ------------------------------------------------------------ tabs (sidebar items)
    function Window:SelectTab(tab)
        for _, t in ipairs(self.Tabs) do
            local on = t == tab
            t.Frame.Visible = on
            Tween(t.Btn, TI.Fast, {
                BackgroundColor3 = on and Theme.Accent or Theme.Element,
            })
            Tween(t.Label, TI.Fast, {
                TextColor3 = on and Color3.new(1, 1, 1) or Theme.SubText,
            })
            if t.IconImg then
                Tween(t.IconImg, TI.Fast, {
                    ImageColor3 = on and Color3.new(1, 1, 1) or Theme.SubText,
                })
            end
        end
        self.ActiveTab = tab
    end

    function Window:AddTab(o)
        local Tab = { Pages = {}, HasSidebar = false }

        local btn = New("TextButton", {
            Parent = sideList,
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = Theme.Element,
            Text = "",
            AutoButtonColor = false,
        }, { Corner(6) })
        Tab.Btn = btn

        local iconImg
        if o.Icon then
            iconImg = MakeIcon(btn, o.Icon, 15, Theme.SubText)
            iconImg.Position = UDim2.fromOffset(10, 8.5)
            Tab.IconImg = iconImg
        end

        Tab.Label = New("TextLabel", {
            Parent = btn,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(o.Icon and 32 or 12, 0),
            Size = UDim2.new(1, o.Icon and -40 or -16, 1, 0),
            Text = o.Name or "Tab",
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = Theme.SubText,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })

        btn.MouseEnter:Connect(function()
            if Window.ActiveTab ~= Tab then
                Tween(btn, TI.Fast, { BackgroundColor3 = Theme.ElementHi })
            end
        end)
        btn.MouseLeave:Connect(function()
            if Window.ActiveTab ~= Tab then
                Tween(btn, TI.Fast, { BackgroundColor3 = Theme.Element })
            end
        end)

        Tab.Frame = New("Frame", {
            Parent = content,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Visible = false,
        })

        -- optional sub-page sidebar inside content
        Tab.PageSidebar = New("Frame", {
            Parent = Tab.Frame,
            Size = UDim2.new(0, 44, 1, 0),
            BackgroundColor3 = Theme.Sidebar,
            Visible = false,
        }, { List(6), Pad(7, 10) })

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
                    Tween(p.SideBtn, TI.Fast, {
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
                self.PageSidebar.Visible = true
                self.Holder.Position = UDim2.fromOffset(44, 0)
                self.Holder.Size = UDim2.new(1, -44, 1, 0)

                page.SideBtn = New("TextButton", {
                    Parent = self.PageSidebar,
                    Size = UDim2.fromOffset(30, 30),
                    BackgroundColor3 = Theme.Element,
                    Text = "",
                    AutoButtonColor = false,
                }, { Corner(6) })

                if po.Icon then
                    local ic = MakeIcon(page.SideBtn, po.Icon, 15, Theme.Text)
                    ic.AnchorPoint = Vector2.new(0.5, 0.5)
                    ic.Position = UDim2.fromScale(0.5, 0.5)
                end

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
                }, { Corner(8), Stroke(), Pad(12, 10), List(8) })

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

                return BuildElements(card)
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

    ------------------------------------------------------------ config tab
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
        sec:AddButton({ Name = "Refresh list", Callback = refresh })

        if not fs then
            sec:AddLabel("File functions unavailable on this executor.")
        end

        return tab
    end

    return Window
end

return Library
