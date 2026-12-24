--[[
    Window.lua — base de tu librería
    Solo la ventana: fondo, header, arrastre, minimizar/cerrar, resize
    (por handle y por llamada), detección de PC/celular y contenedor
    de pestañas con íconos. Las pestañas y sus controles (Toggle,
    Slider, etc.) se agregan después, sobre este mismo objeto.
]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local Camera = workspace.CurrentCamera

local Library = {}
Library.__index = Library

-- ======================================================================
-- Utilidades
-- ======================================================================

local function tween(obj, props, duration, style, dir)
    local t = TweenService:Create(
        obj,
        TweenInfo.new(duration or 0.25, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out),
        props
    )
    t:Play()
    return t
end

local function round(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = parent
    return c
end

local function outline(parent, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or Color3.fromRGB(35, 35, 35)
    s.Thickness = thickness or 1
    s.Parent = parent
    return s
end

-- Hitbox invisible más grande que el botón real: en celular tocar justo
-- el borde de un botón de 24px es dificil, esto agranda el área sin
-- cambiar cómo se ve.
local function addTouchHitbox(button, padding)
    local hit = Instance.new("Frame")
    hit.Name = "TouchHitbox"
    hit.AnchorPoint = Vector2.new(0.5, 0.5)
    hit.Position = UDim2.new(0.5, 0, 0.5, 0)
    hit.Size = UDim2.new(1, padding or 24, 1, padding or 24)
    hit.BackgroundTransparency = 1
    hit.ZIndex = button.ZIndex
    hit.Parent = button

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            button.MouseButton1Click:Fire()
        end
    end)
end

-- ======================================================================
-- init: crea la ventana
-- ======================================================================

function Library.init(config)
    config = config or {}

    local self = setmetatable({}, Library)

    self.__title = config.title or "Librería"
    self.__minWidth = config.minWidth or 380
    self.__minHeight = config.minHeight or 280
    self.__resizable = config.resizable ~= false -- true por defecto
    self.__minimized = false
    self.__tabs = {}
    self.__current_tab = nil

    -- --- detección de dispositivo ---
    self.__device = (not UserInputService.TouchEnabled) and "pc"
        or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled) and "mobile"
        or "pc"

    -- --- ScreenGui ---
    local gui = Instance.new("ScreenGui")
    gui.Name = config.name or "MiLibreria"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999
    gui.Parent = CoreGui
    self.__gui = gui

    -- --- escala automática (celular / resoluciones raras) ---
    local scaleFrame = Instance.new("Frame")
    scaleFrame.Name = "Main"
    scaleFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    scaleFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    scaleFrame.Size = UDim2.new(0, config.width or 500, 0, config.height or 350)
    scaleFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
    scaleFrame.BackgroundTransparency = 0
    scaleFrame.BorderSizePixel = 0
    scaleFrame.ClipsDescendants = true
    scaleFrame.Parent = gui
    round(scaleFrame, 10)
    outline(scaleFrame, Color3.fromRGB(35, 35, 35))

    local uiScale = Instance.new("UIScale")
    uiScale.Parent = scaleFrame
    self.__uiScale = uiScale
    self.__main = scaleFrame

    local function refreshScale()
        local vp = Camera.ViewportSize.X
        local factor = math.clamp(vp / 1400, 0.6, 1)
        if self.__device == "mobile" then
            factor = math.min(factor * 1.15, 1)
        end
        uiScale.Scale = factor
    end
    refreshScale()
    Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshScale)

    -- Límite real de tamaño: cualquier valor que llegue por SetSize o por
    -- el handle de resize queda encajado dentro de esto automáticamente,
    -- sin que cada lugar que cambie el tamaño tenga que repetir el clamp.
    local sizeConstraint = Instance.new("UISizeConstraint")
    sizeConstraint.MinSize = Vector2.new(self.__minWidth, self.__minHeight)
    sizeConstraint.Parent = scaleFrame
    self.__sizeConstraint = sizeConstraint

    local function refreshMaxSize()
        local vp = Camera.ViewportSize
        sizeConstraint.MaxSize = Vector2.new(
            math.max(self.__minWidth, vp.X - 20),
            math.max(self.__minHeight, vp.Y - 20)
        )
    end
    refreshMaxSize()
    Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshMaxSize)

    -- --- header ---
    local header = Instance.new("Frame")
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 44)
    header.BackgroundColor3 = Color3.fromRGB(14, 14, 14)
    header.BorderSizePixel = 0
    header.ZIndex = 2
    header.Parent = scaleFrame
    round(header, 10)

    local headerFix = Instance.new("Frame") -- tapa el redondeado inferior del header
    headerFix.Size = UDim2.new(1, 0, 0, 10)
    headerFix.Position = UDim2.new(0, 0, 1, -10)
    headerFix.BackgroundColor3 = header.BackgroundColor3
    headerFix.BorderSizePixel = 0
    headerFix.ZIndex = 2
    headerFix.Parent = header

    local titleLabel = Instance.new("TextLabel")
    titleLabel.BackgroundTransparency = 1
    titleLabel.Position = UDim2.new(0, 16, 0, 0)
    titleLabel.Size = UDim2.new(1, -120, 1, 0)
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.Text = self.__title
    titleLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
    titleLabel.TextSize = 15
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.ZIndex = 3
    titleLabel.Parent = header

    -- --- botones minimizar / cerrar ---
    local function headerButton(x, text, hoverColor)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 28, 0, 28)
        btn.Position = UDim2.new(1, x, 0.5, -14)
        btn.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
        btn.BorderSizePixel = 0
        btn.Text = text
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 14
        btn.TextColor3 = Color3.fromRGB(200, 200, 200)
        btn.AutoButtonColor = false
        btn.ZIndex = 3
        btn.Parent = header
        round(btn, 6)
        addTouchHitbox(btn, 20)

        btn.MouseEnter:Connect(function()
            tween(btn, { BackgroundColor3 = hoverColor }, 0.15)
        end)
        btn.MouseLeave:Connect(function()
            tween(btn, { BackgroundColor3 = Color3.fromRGB(22, 22, 22) }, 0.15)
        end)
        return btn
    end

    local closeBtn = headerButton(-14, "X", Color3.fromRGB(170, 40, 40))
    local minimizeBtn = headerButton(-48, "_", Color3.fromRGB(45, 45, 45))

    closeBtn.MouseButton1Click:Connect(function()
        gui:Destroy()
    end)

    minimizeBtn.MouseButton1Click:Connect(function()
        self:ToggleMinimize()
    end)

    -- --- contenedor de pestañas (con íconos) ---
    -- ScrollingFrame + AutomaticCanvasSize: si en una ventana baja caben 5
    -- íconos y en otra más baja no caben los 8, hace scroll en vez de
    -- salirse o encimarse. Pase lo que pase con el tamaño, los íconos
    -- siempre quedan accesibles.
    local tabBar = Instance.new("ScrollingFrame")
    tabBar.Name = "TabBar"
    tabBar.Size = UDim2.new(0, 46, 1, -44)
    tabBar.Position = UDim2.new(0, 0, 0, 44)
    tabBar.BackgroundColor3 = Color3.fromRGB(13, 13, 13)
    tabBar.BorderSizePixel = 0
    tabBar.ScrollBarThickness = 2
    tabBar.ScrollBarImageColor3 = Color3.fromRGB(70, 70, 70)
    tabBar.ScrollingDirection = Enum.ScrollingDirection.Y
    tabBar.AutomaticCanvasSize = Enum.AutomaticSize.Y
    tabBar.CanvasSize = UDim2.new(0, 0, 0, 0)
    tabBar.ZIndex = 2
    tabBar.Parent = scaleFrame

    local tabList = Instance.new("UIListLayout")
    tabList.Padding = UDim.new(0, 6)
    tabList.HorizontalAlignment = Enum.HorizontalAlignment.Center
    tabList.SortOrder = Enum.SortOrder.LayoutOrder
    tabList.Parent = tabBar

    local tabPadding = Instance.new("UIPadding")
    tabPadding.PaddingTop = UDim.new(0, 10)
    tabPadding.Parent = tabBar

    self.__tabBar = tabBar

    -- --- contenedor de contenido (donde cada pestaña pone sus controles) ---
    -- Igual que arriba: AutomaticCanvasSize acomoda lo que cada pestaña
    -- vaya metiendo (toggles, sliders, etc) uno debajo del otro, y si no
    -- caben en el alto actual de la ventana, hace scroll en vez de que se
    -- encimen o se corten.
    local content = Instance.new("ScrollingFrame")
    content.Name = "Content"
    content.Size = UDim2.new(1, -46, 1, -44)
    content.Position = UDim2.new(0, 46, 0, 44)
    content.BackgroundTransparency = 1
    content.BorderSizePixel = 0
    content.ScrollBarThickness = 3
    content.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 80)
    content.ScrollingDirection = Enum.ScrollingDirection.Y
    content.AutomaticCanvasSize = Enum.AutomaticSize.Y
    content.CanvasSize = UDim2.new(0, 0, 0, 0)
    content.ZIndex = 2
    content.Parent = scaleFrame

    local contentLayout = Instance.new("UIListLayout")
    contentLayout.Padding = UDim.new(0, 8)
    contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
    contentLayout.Parent = content

    local contentPadding = Instance.new("UIPadding")
    contentPadding.PaddingTop = UDim.new(0, 10)
    contentPadding.PaddingLeft = UDim.new(0, 10)
    contentPadding.PaddingRight = UDim.new(0, 15)
    contentPadding.PaddingBottom = UDim.new(0, 15)
    contentPadding.Parent = content

    self.__content = content
    self.__contentLayout = contentLayout

    -- ------------------------------------------------------------------
    -- arrastre (mouse + touch)
    -- ------------------------------------------------------------------
    local dragging, dragStart, startPos = false, nil, nil

    header.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        dragging = true
        dragStart = input.Position
        startPos = scaleFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end)

    UserInputService.InputChanged:Connect(function(input)
        if not dragging then
            return
        end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        local delta = input.Position - dragStart
        scaleFrame.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end)

    -- ------------------------------------------------------------------
    -- resize: handle opcional (mouse + touch) + SetSize siempre disponible
    -- ------------------------------------------------------------------
    if self.__resizable then
        local handle = Instance.new("Frame")
        handle.Name = "ResizeHandle"
        handle.AnchorPoint = Vector2.new(1, 1)
        handle.Position = UDim2.new(1, 0, 1, 0)
        handle.Size = UDim2.new(0, 18, 0, 18)
        handle.BackgroundTransparency = 1
        handle.ZIndex = 5
        handle.Parent = scaleFrame

        -- hitbox más grande para el dedo, el handle visible se queda chico
        local handleHit = Instance.new("Frame")
        handleHit.AnchorPoint = Vector2.new(0.5, 0.5)
        handleHit.Position = UDim2.new(0.5, 0, 0.5, 0)
        handleHit.Size = UDim2.new(1, 24, 1, 24)
        handleHit.BackgroundTransparency = 1
        handleHit.Active = true
        handleHit.Parent = handle

        local resizing, resizeStart, sizeStart = false, nil, nil

        local function beginResize(input)
            resizing = true
            resizeStart = input.Position
            sizeStart = scaleFrame.Size
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    resizing = false
                end
            end)
        end

        handleHit.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                beginResize(input)
            end
        end)

        UserInputService.InputChanged:Connect(function(input)
            if not resizing then
                return
            end
            if input.UserInputType ~= Enum.UserInputType.MouseMovement
                and input.UserInputType ~= Enum.UserInputType.Touch then
                return
            end
            local delta = (input.Position - resizeStart) / uiScale.Scale
            -- Sin clamp manual aquí: UISizeConstraint ya encaja el resultado
            -- dentro de MinSize/MaxSize, así que el handle y SetSize nunca
            -- quedan desincronizados sobre cuál es el límite real.
            scaleFrame.Size = UDim2.new(
                0, sizeStart.X.Offset + delta.X,
                0, sizeStart.Y.Offset + delta.Y
            )
        end)
    end

    self.__gui_header = header
    self.__gui_closeBtn = closeBtn
    self.__gui_minimizeBtn = minimizeBtn

    return self
end

-- ======================================================================
-- Resize por llamada: funciona esté o no activado el handle
-- ======================================================================

function Library:SetSize(width, height, animate)
    -- Sin clamp manual: UISizeConstraint ya encaja cualquier valor dentro
    -- de MinSize/MaxSize (ver init). Pedir un tamaño absurdo no rompe nada,
    -- simplemente queda el más cercano permitido.
    local goal = UDim2.new(0, width, 0, height)
    if animate == false then
        self.__main.Size = goal
    else
        tween(self.__main, { Size = goal }, 0.25)
    end
end

-- ======================================================================
-- Minimizar
-- ======================================================================

function Library:ToggleMinimize()
    self.__minimized = not self.__minimized
    if self.__minimized then
        -- Guarda el tamaño que tenía la ventana en ese momento (sea cual
        -- sea), para devolverlo exacto al restaurar en vez de un alto fijo.
        self.__preMinimizeSize = self.__main.Size
        self.__content.Visible = false
        self.__tabBar.Visible = false
        tween(self.__main, { Size = UDim2.new(0, self.__main.Size.X.Offset, 0, 44) }, 0.2)
    else
        self.__content.Visible = true
        self.__tabBar.Visible = true
        tween(self.__main, self.__preMinimizeSize and { Size = self.__preMinimizeSize }
            or { Size = UDim2.new(0, self.__main.Size.X.Offset, 0, math.max(self.__minHeight, 280)) }, 0.2)
    end
end

return Library
