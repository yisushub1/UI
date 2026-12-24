--[=[
    Euphoria
    A compact Roblox UI library with responsive scaling, draggable windows,
    tabs, modules, sliders, textboxes, checkboxes, dropdowns, dividers, and
    queued notifications.

    Public entry point:
        local Euphoria = loadstring(game:HttpGet(URL))()
        local library = Euphoria:init("My interface")
        local tab = library:create_tab("Dashboard")
        library:create_config_tab() -- Adds manual Save/Load buttons; nothing runs automatically.

    Original attribution: Euphoria by riq and enrithy.
]=]

export type Library = { __current_tab: Tab?, __tabs: { Tab }, __all_elements: { { name: string, frame: Frame } }, __window: { main: Frame, euphoria: ScreenGui }, __resize_start: Vector2?, __size_start: UDim2?, __resizing: boolean, __ui_scale: number, __device: string?, __drag_input: InputObject?, __drag_start: Vector2?, __start_pos: UDim2?, __dragging: boolean?, __minimized: boolean, __config_items: { any }, __config_counts: { [string]: number }, __config_name: string, get_device: (self: Library) -> (), notify: (self: Library, index: { title: string, content: string, duration: number?, notify_type: string }) -> (), get_screen_scale: (self: Library) -> (), mobile_ui_scale: (self: Library) -> (), mobile_controls: (self: Library) -> (), init: (self: Library, title: string?, config: { width: number?, height: number?, resizable: boolean? }?) -> Library, create_tab: (self: Library, name: string, icon: string?) -> Tab, _register_config_item: (self: Library, path: string, kind: string, title: string, get: () -> any, set: (any) -> ()) -> (), save_config: (self: Library) -> (boolean, number?), load_config: (self: Library) -> (boolean, number?), create_config_tab: (self: Library, name: string?) -> Tab }
export type Tab = { __library: Library, __config_path: string, button: TextButton, container: ScrollingFrame, label: TextLabel, highlight: Frame, outline: UIStroke, highlight_effect: Frame, icon: ImageLabel?, create_button: (self: Tab, index: { title: string, callback: () -> () }) -> (), create_divider: (self: Tab, text: string?) -> (), create_slider: (self: Tab, index: { title: string, minimum: number?, maximum: number?, default: number?, rounding: number?, callback: (value: number) -> () }) -> { Set: (self: any, value: number) -> () }, create_textbox: (self: Tab, index: { title: string, placeholder: string?, callback: (text: string) -> () }) -> { Set: (self: any, text: string) -> () }, create_module: (self: Tab, index: { title: string, default: boolean?, callback: (state: boolean) -> () }) -> Module, create_checkbox: (self: Tab, index: { title: string, default: boolean?, callback: (state: boolean) -> () }) -> (), create_dropdown: (self: Tab, index: { title: string, options: { string }, default: string | { string }?, multi_selection: boolean?, callback: (value: string | { string }) -> () }) -> { Set: (self: any, value: string | { string }) -> () } }
export type Module = { __elements: { Instance }, __library: Library, __config_path: string, create_checkbox: (self: Module, index: { title: string, default: boolean?, callback: (state: boolean) -> () }) -> (), create_divider: (self: Module, text: string?) -> (), create_textbox: (self: Module, index: { title: string, placeholder: string?, callback: (text: string) -> () }) -> { Set: (self: any, text: string) -> () }, create_slider: (self: Module, index: { title: string, minimum: number?, maximum: number?, default: number?, rounding: number?, callback: (value: number) -> () }) -> { Set: (self: any, value: number) -> () }, create_button: (self: Module, index: { title: string, callback: () -> () }) -> (), create_dropdown: (self: Module, index: { title: string, options: { string }, default: string | { string }?, multi_selection: boolean?, callback: (value: string | { string }) -> () }) -> { Set: (self: any, value: string | { string }) -> () } }

local Service = setmetatable({} :: any, {
    __index = function(self: any, name: string): Instance
		rawset(self, name, (cloneref or (function(...) return ... end))(game:GetService(name)))

        return rawget(self, name)
    end
})

local UserInputService = Service.UserInputService
local CoreGui = Service.CoreGui

local Camera = workspace.CurrentCamera

local Library : Library = {
	__current_tab = nil,
	__tabs = {},

	__all_elements = {},
	__window = {},
__config_items = {},
__config_counts = {},
__config_name = 'Euphoria',

	__resize_start = nil,
	__size_start = nil,
	__resizing = false,

	__ui_scale = 1,
	__device = nil,

	__drag_input = nil,
	__drag_start = nil,
	__start_pos = nil,
	__dragging = nil,

	__minimized = false
}
Library.__index = Library

local function __sanitize_config_part(__value : string) : string
local __safe_value : string = tostring(__value or 'Euphoria')
__safe_value = string.gsub(__safe_value, '[^%w_%-]', '_')
return string.sub(__safe_value, 1, 64)
end

function Library:_register_config_item(__path : string, __kind : string, __title : string, __get : () -> any, __set : (any) -> ())
local __base_id : string = __path .. '/' .. __kind .. '/' .. __sanitize_config_part(__title)
local __count : number = (self.__config_counts[__base_id] or 0) + 1
self.__config_counts[__base_id] = __count

table.insert(self.__config_items, {
id = __base_id .. '/' .. tostring(__count),
get = __get,
set = __set
})
end

function Library:save_config() : (boolean, number?)
if type(writefile) ~= 'function' then
self:notify({title = 'Configuración', content = 'Este entorno no permite guardar archivos.', notify_type = 'error'})
return false, 0
end

local __values : { [string]: any } = {}
for _, __item in ipairs(self.__config_items) do
local __ok, __value = pcall(__item.get)
if __ok and __value ~= nil then
__values[__item.id] = __value
end
end

local __encoded_ok, __encoded = pcall(function()
return Service.HttpService:JSONEncode({version = 1, values = __values})
end)
if not __encoded_ok then
self:notify({title = 'Configuración', content = 'No se pudo preparar el archivo de configuración.', notify_type = 'error'})
return false, 0
end

local __path : string = 'Euphoria_' .. self.__config_name .. '.json'
local __write_ok = pcall(writefile, __path, __encoded)
if not __write_ok then
self:notify({title = 'Configuración', content = 'No se pudo escribir el archivo de configuración.', notify_type = 'error'})
return false, 0
end

self:notify({title = 'Configuración guardada', content = tostring(#self.__config_items) .. ' controles guardados manualmente.', notify_type = 'normal'})
return true, #self.__config_items
end

function Library:load_config() : (boolean, number?)
if type(readfile) ~= 'function' then
self:notify({title = 'Configuración', content = 'Este entorno no permite leer archivos.', notify_type = 'error'})
return false, 0
end

local __path : string = 'Euphoria_' .. self.__config_name .. '.json'
local __read_ok, __contents = pcall(readfile, __path)
if not __read_ok or type(__contents) ~= 'string' then
self:notify({title = 'Configuración', content = 'No se encontró un archivo guardado para esta UI.', notify_type = 'warn'})
return false, 0
end

local __decode_ok, __decoded = pcall(function()
return Service.HttpService:JSONDecode(__contents)
end)
if not __decode_ok or type(__decoded) ~= 'table' or type(__decoded.values) ~= 'table' then
self:notify({title = 'Configuración', content = 'El archivo de configuración no es válido.', notify_type = 'error'})
return false, 0
end

local __applied : number = 0
for _, __item in ipairs(self.__config_items) do
local __value = __decoded.values[__item.id]
if __value ~= nil then
local __set_ok = pcall(__item.set, __value)
if __set_ok then
__applied += 1
end
end
end

self:notify({title = 'Configuración cargada', content = tostring(__applied) .. ' controles restaurados manualmente.', notify_type = 'normal'})
return true, __applied
end

function Library:create_config_tab(__name : string?) : Tab
local __config_tab : Tab = self:create_tab(__name or 'Config')
__config_tab:create_divider('Guardado manual')
__config_tab:create_button({
title = 'Guardar configuración',
callback = function()
self:save_config()
end
})
__config_tab:create_button({
title = 'Cargar configuración',
callback = function()
self:load_config()
end
})
return __config_tab
end

local function __create_tween(__object : Instance, __properties : { [any]: any }, __duration : number?) : Tween
	local __tween = Service.TweenService:Create(__object, TweenInfo.new(__duration or 0.3, Enum.EasingStyle.Quint), __properties)
	__tween:Play()

	return __tween
end

local function __create_round(__parent : Instance, __radius : number?) : UICorner
	local __corner : UICorner = Instance.new('UICorner')

	__corner.CornerRadius = UDim.new(0, __radius or 8)
	__corner.Parent = __parent

	return __corner
end

local function __create_outline(__parent : Instance) : UIStroke
	local __outline : UIStroke = Instance.new('UIStroke')

	__outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	__outline.Color = Color3.fromRGB(35, 35, 35)
	__outline.Parent = __parent
	__outline.Thickness = 1

	return __outline
end

local function __create_animated_red_border(__parent : GuiObject) : UIStroke
	local __outline : UIStroke = Instance.new('UIStroke')
	__outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	__outline.Thickness = 2
	__outline.Transparency = 0.1
	__outline.Parent = __parent

	local __gradient : UIGradient = Instance.new('UIGradient')
	__gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 0, 0)),
		ColorSequenceKeypoint.new(0.14, Color3.fromRGB(255, 35, 35)),
		ColorSequenceKeypoint.new(0.28, Color3.fromRGB(90, 0, 0)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(65, 0, 0)),
		ColorSequenceKeypoint.new(0.64, Color3.fromRGB(255, 25, 25)),
		ColorSequenceKeypoint.new(0.78, Color3.fromRGB(95, 0, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 0, 0))
	})
	__gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.14, 0.02),
		NumberSequenceKeypoint.new(0.28, 0.65),
		NumberSequenceKeypoint.new(0.5, 0.8),
		NumberSequenceKeypoint.new(0.64, 0.02),
		NumberSequenceKeypoint.new(0.78, 0.65),
		NumberSequenceKeypoint.new(1, 0.3)
	})
	__gradient.Parent = __outline

	local __border_animation : Tween = Service.TweenService:Create(
		__gradient,
		TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Rotation = 360 }
	)
	__border_animation:Play()

	return __outline
end

function Library:get_device() : ()
	local __device : string = 'unknown'

	if not UserInputService.TouchEnabled then
		__device = 'pc'
	else
		__device = 'mobile'
	end

	self.__device = __device
end

local __NotificationQueue : { { title: string, content: string, duration: number?, type: string } } = {}
local __Notifications : { Frame } = {}

local __NotifyIcons : { [string]: string } = {
	normal = 'rbxassetid://10734888000',
	error = 'rbxassetid://10747384394',
	warn = 'rbxassetid://10709753149'
}

local function __update_notification_positions() : ()
	for __i, __notify in ipairs(__Notifications) do
		local __target_y : number = -20

		for __j = #__Notifications, __i + 1, -1 do
			if not __Notifications[__j] or not __Notifications[__j].AbsoluteSize then
				continue
			end

			__target_y = __target_y - __Notifications[__j].AbsoluteSize.Y - 10
		end

		if not __notify or not __notify.Parent then
			continue
		end

__create_tween(__notify, {Position = UDim2.new(1, -8, 1, __target_y)}, 0.3)
	end
end

local function __notification_init() : ()
	if #__NotificationQueue == 0 then
		return
	end

	local __notification = table.remove(__NotificationQueue, 1)

	local __euphoria_gui = CoreGui:FindFirstChild('Euphoria')

	if not __euphoria_gui then
		return
	end

	local __notify_width = 220
    local __notify_height = 52

	if Library.__device == 'mobile' or Library.__device == 'unknown' then
		__notify_width = 250
		__notify_height = 60
	end

	local __notify_frame : Frame = Instance.new('Frame')
	__notify_frame.Size = UDim2.new(0, 0, 0, 0)
	__notify_frame.Position = UDim2.new(1, -20, 1, -20)
	__notify_frame.AnchorPoint = Vector2.new(0.5, 0.5)
	__notify_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
	__notify_frame.BackgroundTransparency = 0
	__notify_frame.BorderSizePixel = 0
	__notify_frame.ZIndex = 100
	__notify_frame.ClipsDescendants = true
	__notify_frame.Parent = __euphoria_gui

	__create_round(__notify_frame, 4)

	local __icon_container : Frame = Instance.new('Frame')
	__icon_container.Size = UDim2.new(0, 50, 1, 0)
	__icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
	__icon_container.BackgroundTransparency = 0
	__icon_container.BorderSizePixel = 0
	__icon_container.ZIndex = 101
	__icon_container.Parent = __notify_frame
	__create_round(__icon_container, 8)

	local __icon : ImageLabel = Instance.new('ImageLabel')
	__icon.Size = UDim2.new(0, 24, 0, 24)
	__icon.Position = UDim2.new(0.5, -12, 0.5, -12)
	__icon.BackgroundTransparency = 1
	__icon.Image = __NotifyIcons[__notification.notify_type] or __NotifyIcons['normal']
	__icon.ImageColor3 = Color3.fromRGB(255, 255, 255)
	__icon.ZIndex = 102
	__icon.Parent = __icon_container

	local __divider : Frame = Instance.new('Frame')
	__divider.Size = UDim2.new(0, 1, 0.8, 0)
	__divider.Position = UDim2.new(0, 50, 0.1, 0)
	__divider.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
	__divider.BorderSizePixel = 0
	__divider.ZIndex = 101
	__divider.Parent = __notify_frame

	local __content_container : Frame = Instance.new('Frame')
	__content_container.Size = UDim2.new(1, -60, 1, -8)
	__content_container.Position = UDim2.new(0, 55, 0, 4)
	__content_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
	__content_container.BackgroundTransparency = 0
	__content_container.BorderSizePixel = 0
	__content_container.ZIndex = 101
	__content_container.Parent = __notify_frame

	local __title_label : TextLabel = Instance.new('TextLabel')
	__title_label.Size = UDim2.new(1, -10, 0, 18)
	__title_label.Position = UDim2.new(0, 5, 0, 5)
	__title_label.BackgroundTransparency = 1
	__title_label.Text = __notification.title
	__title_label.TextColor3 = Color3.fromRGB(220, 220, 220)
	__title_label.TextSize = 14
	__title_label.Font = Enum.Font.Gotham
	__title_label.TextXAlignment = Enum.TextXAlignment.Left
	__title_label.TextYAlignment = Enum.TextYAlignment.Top
	__title_label.ZIndex = 102
	__title_label.Parent = __content_container

	local __content_label : TextLabel = Instance.new('TextLabel')
	__content_label.Size = UDim2.new(1, -10, 1, -25)
	__content_label.Position = UDim2.new(0, 5, 0, 23)
	__content_label.BackgroundTransparency = 1
	__content_label.Text = __notification.content
	__content_label.TextColor3 = Color3.fromRGB(180, 180, 180)
	__content_label.TextSize = 14
	__content_label.Font = Enum.Font.Gotham
	__content_label.TextXAlignment = Enum.TextXAlignment.Left
	__content_label.TextYAlignment = Enum.TextYAlignment.Top
	__content_label.TextWrapped = true
	__content_label.ZIndex = 102
	__content_label.Parent = __content_container

	local __progress_bar : Frame = Instance.new('Frame')
	__progress_bar.Size = UDim2.new(0, 0, 0, 3)
	__progress_bar.Position = UDim2.new(0, 0, 1, -3)
	__progress_bar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	__progress_bar.BorderSizePixel = 0
	__progress_bar.ZIndex = 103
	__progress_bar.Parent = __notify_frame

	table.insert(__Notifications, __notify_frame)

	local __y_position : number = -20

	for __j = #__Notifications - 1, 1, -1 do
		if not __Notifications[__j] or not __Notifications[__j].AbsoluteSize then
			continue
		end

		__y_position = __y_position - __Notifications[__j].AbsoluteSize.Y - 10
	end

	__notify_frame.Position = UDim2.new(1, -8 - (__notify_width / 2), 1, __y_position - (__notify_height / 2))
	__notify_frame.AnchorPoint = Vector2.new(0.5, 0.5)

	__create_tween(__notify_frame, {Size = UDim2.new(0, __notify_width, 0, __notify_height)}, 0.25).Completed:Connect(function()
		__notify_frame.AnchorPoint = Vector2.new(1, 1)
__notify_frame.Position = UDim2.new(1, -8, 1, __y_position)

		__update_notification_positions()

		__create_tween(__progress_bar, {Size = UDim2.new(1, 0, 0, 3)}, __notification.duration)

		task.wait(__notification.duration)

		__notify_frame.AnchorPoint = Vector2.new(0.5, 0.5)
		__notify_frame.Position = UDim2.new(0, __notify_frame.AbsolutePosition.X + (__notify_frame.AbsoluteSize.X / 2), 0, __notify_frame.AbsolutePosition.Y + (__notify_frame.AbsoluteSize.Y / 2))

		__create_tween(__notify_frame, {BackgroundTransparency = 1}, 0.25)
		__create_tween(__icon_container, {BackgroundTransparency = 1}, 0.25)
		__create_tween(__content_container, {BackgroundTransparency = 1}, 0.25)
		__create_tween(__icon, {ImageTransparency = 1}, 0.25)
		__create_tween(__divider, {BackgroundTransparency = 1}, 0.25)
		__create_tween(__title_label, {TextTransparency = 1}, 0.25)
		__create_tween(__content_label, {TextTransparency = 1}, 0.25)
		__create_tween(__progress_bar, {BackgroundTransparency = 1}, 0.25)

		for _, __child in pairs(__notify_frame:GetChildren()) do
			if not __child:IsA('UIStroke') then
				continue
			end

			__create_tween(__child, {Transparency = 1}, 0.25)
		end

		__create_tween(__notify_frame, {Size = UDim2.new(0, 0, 0, 0)}, 0.3).Completed:Connect(function()
			__notify_frame:Destroy()

			for __i, __notif in ipairs(__Notifications) do
				if __notif ~= __notify_frame then
					continue
				end

				table.remove(__Notifications, __i)

				break
			end

			__update_notification_positions()

			if #__NotificationQueue <= 0 then
				return
			end

			task.spawn(__notification_init)
		end)
	end)
end

function Library:notify(__index : { title: string, content: string, duration: number?, notify_type: string }) : ()
	local __auto_selection : string = __index.notify_type or 'normal'

	if not __NotifyIcons[__auto_selection] then
		__auto_selection = 'normal'
	end
	
	table.insert(__NotificationQueue, {
		title = __index.title,
		content = __index.content,
		duration = __index.duration or 3,
		notify_type = __auto_selection
	})

	if #__Notifications >= 5 then
		return
	end

	task.spawn(__notification_init)
end

function Library:get_screen_scale() : ()
	local __viewport_size_x : number = Camera.ViewportSize.X

	self.__ui_scale = __viewport_size_x / 1400
end

function Library:mobile_ui_scale() : ()
	if self.__device ~= 'mobile' and self.__device ~= 'unknown' then
		return
	end

	for _, __object in pairs(self.__window.main:GetDescendants()) do
		if __object:IsA('TextLabel') or __object:IsA('TextButton') or __object:IsA('TextBox') then
			if not __object.TextSize then
				continue
			end

			__object.TextSize = math.max(12, math.floor(__object.TextSize * 1.05))
		elseif __object:IsA('ImageLabel') or __object:IsA('ImageButton') then
			if not (__object.Size.X.Offset > 0 and __object.Size.X.Offset < 30) then
				continue
			end

			__object.Size = UDim2.new(0, math.floor(__object.Size.X.Offset * 0.9), 0, math.floor(__object.Size.Y.Offset * 0.9))
		end
	end
end

function Library:mobile_controls() : ()
	if self.__device ~= 'mobile' then
		return
	end

	for _, __obj in pairs(self.__window.main:GetDescendants()) do
		if not ((__obj:IsA('TextButton') or __obj:IsA('ImageButton')) and __obj.Size.Y.Offset < 40) then
			continue
		end

		local __hitbox : Frame = Instance.new('Frame')
		__hitbox.Name = 'TouchHitbox'
		__hitbox.Size = UDim2.new(1, 10, 1, 10)
		__hitbox.Position = UDim2.new(0.5, 0, 0.5, 0)
		__hitbox.AnchorPoint = Vector2.new(0.5, 0.5)
		__hitbox.BackgroundTransparency = 1
		__hitbox.ZIndex = __obj.ZIndex
		__hitbox.Parent = __obj

		if not __obj:IsA('TextButton') then
			continue
		end

		__hitbox.InputBegan:Connect(function(__input)
			if __input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end

			__obj.MouseButton1Click:Fire()
		end)
	end
end

local function __attach_description(__element_frame : Frame, __text : string, __fallback_width : number, __on_resize : (() -> ())?)
	local __text_service : TextService = game:GetService('TextService')
	local __base_height : number = __element_frame.Size.Y.Offset

	local __content : Frame = Instance.new('Frame')
	__content.Name = 'Content'
	__content.Size = UDim2.new(1, 0, 0, __base_height)
	__content.BackgroundTransparency = 1
	__content.BorderSizePixel = 0
	__content.Parent = __element_frame

	for _, __child in ipairs(__element_frame:GetChildren()) do
		if __child ~= __content and __child:IsA('GuiObject') then
			__child.Parent = __content
		end
	end

	local __description_label : TextLabel = Instance.new('TextLabel')
	__description_label.Name = 'Description'
	__description_label.Size = UDim2.new(1, -30, 0, 0)
	__description_label.Position = UDim2.new(0, 15, 0, __base_height - 4)
	__description_label.BackgroundTransparency = 1
	__description_label.Text = __text
	__description_label.TextColor3 = Color3.fromRGB(120, 120, 120)
	__description_label.TextSize = 12
	__description_label.Font = Enum.Font.Gotham
	__description_label.TextWrapped = true
	__description_label.TextXAlignment = Enum.TextXAlignment.Left
	__description_label.TextYAlignment = Enum.TextYAlignment.Top
	__description_label.ZIndex = 5
	__description_label.Parent = __element_frame

	local function __update_description()
		local __scale : number = 1
		local __main_frame : Instance? = __element_frame:FindFirstAncestor('Main')
		local __ui_scale : UIScale? = __main_frame and __main_frame:FindFirstChildOfClass('UIScale')

		if __ui_scale and __ui_scale.Scale > 0 then
			__scale = __ui_scale.Scale
		end

		local __width : number = __element_frame.AbsoluteSize.X / __scale

		if __width <= 0 then
			__width = __fallback_width
		end

		local __bounds : Vector2 = __text_service:GetTextSize(__text, 12, Enum.Font.Gotham, Vector2.new(math.max(__width - 30, 40), 10000))
		local __height : number = math.ceil(__bounds.Y)
		local __extra : number = __height + 2

		if __element_frame:GetAttribute('DescriptionExtra') == __extra then
			return
		end

		__element_frame:SetAttribute('DescriptionExtra', __extra)
		__description_label.Size = UDim2.new(1, -30, 0, __height)

		local __current_size : UDim2 = __element_frame.Size
		__element_frame.Size = UDim2.new(__current_size.X.Scale, __current_size.X.Offset, 0, __base_height + __extra)

		if __on_resize then
			__on_resize()
		end
	end

	__element_frame:GetPropertyChangedSignal('AbsoluteSize'):Connect(__update_description)

	__update_description()
end

-- ✅ CAMBIO 1: init ahora acepta __config
function Library:init(__title : string?, __config : { width: number?, height: number?, resizable: boolean?, config_name: string?, title: string? }?) : Library
__config = __config or {}
self.__config_name = __sanitize_config_part(__config.config_name or __title or 'Euphoria')
local __display_title = __config.title or __title or 'Euphoria'
	local __euphoria : ScreenGui = Instance.new('ScreenGui')

__euphoria.Name = 'Euphoria'
__euphoria.ResetOnSpawn = false
__euphoria.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
__euphoria.IgnoreGuiInset = true          -- ← agrega esta
__euphoria.DisplayOrder = 999             -- ← y esta
__euphoria.Parent = CoreGui

	self:get_device()
	self.__window = {
    width = (__config and __config.width) or 450,
    height = (__config and __config.height) or 340
}

	local __main : Frame = Instance.new('Frame')
__main.Name = 'Main'
__main.Size = UDim2.new(0, self.__window.width, 0, self.__window.height)
__main.AnchorPoint = Vector2.new(0.5, 0.5)
__main.Position = UDim2.new(0.5, 0, 0.5, 0)
__main.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
__main.BackgroundTransparency = 0.1
__main.BorderSizePixel = 0
__main.ClipsDescendants = true
__main.Parent = __euphoria
__main.Visible = false

__create_round(__main, 50)
__create_animated_red_border(__main)

self.__window.main = __main
self.__window.euphoria = __euphoria
	local __UIScale : UIScale = Instance.new('UIScale')
	__UIScale.Parent = __main

	if self.__device == 'mobile' or self.__device == 'unknown' then
		self:get_screen_scale()

		__UIScale.Scale = math.min(self.__ui_scale * 1.2, 1)

		Camera:GetPropertyChangedSignal('ViewportSize'):Connect(function()
			self:get_screen_scale()

			__UIScale.Scale = math.min(self.__ui_scale * 1.2, 1)
		end)
	end

	local __blur_frame : Frame = Instance.new('Frame')
	__blur_frame.Size = UDim2.new(1, 0, 1, 0)
	__blur_frame.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
	__blur_frame.BackgroundTransparency = 0
	__blur_frame.BorderSizePixel = 0
	__blur_frame.ZIndex = 0
	__blur_frame.Parent = __main
	__create_round(__blur_frame, 12)
	__create_outline(__blur_frame)

	local __header : Frame = Instance.new('Frame')
	__header.Name = 'Header'
	__header.Size = UDim2.new(1, 0, 0, 50)
	__header.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
	__header.BackgroundTransparency = 1
	__header.BorderSizePixel = 0
	__header.ZIndex = 2
	__header.Parent = __main
	__create_round(__header, 6)

	local __header_outline_bottom : Frame = Instance.new('Frame')
	__header_outline_bottom.Size = UDim2.new(1, 0, 0, 1)
	__header_outline_bottom.Position = UDim2.new(0, 0, 1, -1)
	__header_outline_bottom.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	__header_outline_bottom.BorderSizePixel = 0
	__header_outline_bottom.ZIndex = 3
	__header_outline_bottom.Parent = __header

	local __title_label : TextLabel = Instance.new('TextLabel')
	__title_label.Size = UDim2.new(0, 150, 1, 0)
	__title_label.Position = UDim2.new(0, 20, 0, 0)
	__title_label.BackgroundTransparency = 1
	__title_label.Text = __display_title
	__title_label.TextColor3 = Color3.fromRGB(255, 255, 255)
	__title_label.TextSize = 16
	__title_label.Font = Enum.Font.Gotham
	__title_label.TextXAlignment = Enum.TextXAlignment.Left
	__title_label.ZIndex = 3
	__title_label.Parent = __header

	local __search_container : Frame = Instance.new('Frame')
	__search_container.Size = UDim2.new(1, -10, 0, 32)
	__search_container.LayoutOrder = -1
	__search_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
	__search_container.BackgroundTransparency = 0.4
	__search_container.BorderSizePixel = 0
	__search_container.ZIndex = 3
	
	__create_round(__search_container, 6)
	__create_outline(__search_container)

	local __search_icon_container : Frame = Instance.new('Frame')
	__search_icon_container.Size = UDim2.new(0, 30, 1, 0)
	__search_icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
	__search_icon_container.BackgroundTransparency = 0.6
	__search_icon_container.BorderSizePixel = 0
	__search_icon_container.ZIndex = 3
	__search_icon_container.Parent = __search_container
	__create_round(__search_icon_container, 6)

	local __search_divider : Frame = Instance.new('Frame')
	__search_divider.Size = UDim2.new(0, 1, 0.6, 0)
	__search_divider.Position = UDim2.new(0, 30, 0.2, 0)
	__search_divider.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	__search_divider.BorderSizePixel = 0
	__search_divider.ZIndex = 4
	__search_divider.Parent = __search_container

	local __search_icon : ImageLabel = Instance.new('ImageLabel')
	__search_icon.Size = UDim2.new(0, 16, 0, 16)
	__search_icon.Position = UDim2.new(0.5, -8, 0.5, -8)
	__search_icon.BackgroundTransparency = 1
	__search_icon.Image = 'rbxassetid://10734943674'
	__search_icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
	__search_icon.ZIndex = 4
	__search_icon.Parent = __search_icon_container

	local __search_box : TextBox = Instance.new('TextBox')
	__search_box.Size = UDim2.new(1, -40, 1, 0)
	__search_box.Position = UDim2.new(0, 35, 0, 0)
	__search_box.BackgroundTransparency = 1
	__search_box.Text = ''
	__search_box.PlaceholderText = 'Search'
	__search_box.TextColor3 = Color3.fromRGB(255, 255, 255)
	__search_box.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
	__search_box.TextSize = 13
	__search_box.Font = Enum.Font.Gotham
	__search_box.TextXAlignment = Enum.TextXAlignment.Left
	__search_box.ClearTextOnFocus = false
	__search_box.ZIndex = 4
	__search_box.Parent = __search_container

	__search_box:GetPropertyChangedSignal('Text'):Connect(function()
		local __search_text : string = __search_box.Text:lower()

		for _, __element in pairs(self.__all_elements) do
			local __is_divider : boolean = __element.frame.Name == 'Divider' or __element.frame.Name == 'DividerItem'

			if __search_text == '' then
				__element.frame.Visible = true

				if not __is_divider then
					__element.frame.BackgroundTransparency = 0.3

					__create_tween(__element.frame, {BackgroundTransparency = 0.3}, 0.2)
				end
			else
				if __is_divider then
					__element.frame.Visible = false
				else
					local __element_text : string = __element.name:lower()

					if __element_text:find(__search_text) == nil then
						__create_tween(__element.frame, {BackgroundTransparency = 1}, 0.2)

						task.delay(0.2, function()
							if __search_box.Text:lower():find(__element_text) == nil then
								__element.frame.Visible = false
							end
						end)
					else
						__element.frame.Visible = true

						__create_tween(__element.frame, {BackgroundTransparency = 0.3}, 0.2)
					end
				end
			end
		end
	end)

	local __controls : Frame = Instance.new('Frame')
	__controls.Name = 'WindowControls'
	__controls.AnchorPoint = Vector2.new(1, 0.5)
	__controls.Position = UDim2.new(1, -10, 0.5, 0)
	__controls.Size = UDim2.new(0, 62, 0, 28)
	__controls.BackgroundTransparency = 1
	__controls.ZIndex = 4
	__controls.Parent = __header

	local function __control_button(__x : number, __hover_color : Color3) : TextButton
		local __btn : TextButton = Instance.new('TextButton')
		__btn.Size = UDim2.new(0, 28, 0, 28)
		__btn.Position = UDim2.new(0, __x, 0, 0)
		__btn.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
		__btn.BackgroundTransparency = 0.1
		__btn.BorderSizePixel = 0
		__btn.Text = ''
		__btn.AutoButtonColor = false
		__btn.ZIndex = 4
		__btn.Parent = __controls
		__create_round(__btn, 6)
		__create_outline(__btn)

		__btn.MouseEnter:Connect(function()
			__create_tween(__btn, {BackgroundColor3 = __hover_color}, 0.2)
		end)
		__btn.MouseLeave:Connect(function()
			__create_tween(__btn, {BackgroundColor3 = Color3.fromRGB(8, 8, 8)}, 0.2)
		end)

		return __btn
	end

	local function __control_bar(__parent : Instance, __width : number, __rotation : number)
		local __line : Frame = Instance.new('Frame')
		__line.AnchorPoint = Vector2.new(0.5, 0.5)
		__line.Position = UDim2.new(0.5, 0, 0.5, 0)
		__line.Size = UDim2.new(0, __width, 0, 2)
		__line.Rotation = __rotation
		__line.BackgroundColor3 = Color3.fromRGB(220, 220, 220)
		__line.BorderSizePixel = 0
		__line.ZIndex = 5
		__line.Parent = __parent
		__create_round(__line, 1)
	end

	local __minimize_btn : TextButton = __control_button(0, Color3.fromRGB(25, 25, 25))
	__control_bar(__minimize_btn, 12, 0)

	local __close_btn : TextButton = __control_button(34, Color3.fromRGB(170, 40, 40))
	__control_bar(__close_btn, 14, 45)
	__control_bar(__close_btn, 14, -45)

	__minimize_btn.MouseButton1Click:Connect(function()
		__main.Visible = false
	end)

	__close_btn.MouseButton1Click:Connect(function()
		for _, __item in ipairs(self.__config_items or {}) do
			if type(__item.id) == 'string'
				and (__item.id:find('/toggle/', 1, true) or __item.id:find('/checkbox/', 1, true)) then
				pcall(__item.set, false)
			end
		end

		for _, __fn in ipairs(self.__close_callbacks or {}) do
			pcall(__fn)
		end

		for _, __fb in ipairs(self.__float_buttons or {}) do
			pcall(__fb.set, false)
			pcall(__fb.destroy)
		end

		__euphoria:Destroy()
	end)

-- El resize sigue siendo opcional: está activo por defecto y se desactiva con resizable = false.
local __allow_resize : boolean = __config.resizable ~= false

	if __allow_resize then
		local __resize_button : ImageButton = Instance.new('ImageButton')
__resize_button.Size = UDim2.new(0, 24, 0, 24)
__resize_button.Position = UDim2.new(1, -30, 1, -30)
		__resize_button.BackgroundTransparency = 1
		__resize_button.Image = 'rbxassetid://10734961133'
		__resize_button.ImageColor3 = Color3.fromRGB(120, 120, 120)
__resize_button.ZIndex = 12
		__resize_button.Parent = __main

		self.__resizing = false

		if self.__device == 'mobile' or self.__device == 'unknown' then
local __resize_touch_input : InputObject? = nil

local function __begin_touch_resize(__input : InputObject)
if __input.UserInputType ~= Enum.UserInputType.Touch then
return
end

self.__resizing = true
__resize_touch_input = __input
self.__resize_start = Vector2.new(__input.Position.X, __input.Position.Y)
self.__size_start = __main.Size
end

local function __update_touch_resize(__input : InputObject)
if not self.__resizing or __input.UserInputType ~= Enum.UserInputType.Touch then
return
end

if __resize_touch_input and __input ~= __resize_touch_input then
return
end

local __current_pos : Vector2 = Vector2.new(__input.Position.X, __input.Position.Y)
local __delta : Vector2 = __current_pos - self.__resize_start
local __scale : number = math.max(__UIScale.Scale, 0.1)
local __logical_delta_x : number = __delta.X / __scale
local __logical_delta_y : number = __delta.Y / __scale

__main.Size = UDim2.new(
    0,
    math.max(380, self.__size_start.X.Offset + __logical_delta_x),
    0,
    math.max(320, self.__size_start.Y.Offset + __logical_delta_y)
)
end

local function __end_touch_resize(__input : InputObject)
if __input.UserInputType ~= Enum.UserInputType.Touch then
return
end

if __resize_touch_input and __input ~= __resize_touch_input then
return
end

self.__resizing = false
__resize_touch_input = nil
end

			local __resize_hitbox : Frame = Instance.new('Frame')

__resize_hitbox.Size = UDim2.new(0, 80, 0, 80)
__resize_hitbox.Position = UDim2.new(1, -80, 1, -80)
			__resize_hitbox.BackgroundTransparency = 1
__resize_hitbox.Active = true
__resize_hitbox.ZIndex = 11
			__resize_hitbox.Parent = __main

			__resize_hitbox.InputBegan:Connect(function(__input)
__begin_touch_resize(__input)
			end)

__resize_button.InputBegan:Connect(__begin_touch_resize)
UserInputService.TouchMoved:Connect(__update_touch_resize)
UserInputService.TouchEnded:Connect(__end_touch_resize)
		end

		__resize_button.MouseButton1Down:Connect(function()
			if self.__device ~= 'pc' then
				return
			end

			self.__resizing = true

			self.__resize_start = UserInputService:GetMouseLocation()
			self.__size_start = __main.Size
		end)

		UserInputService.InputEnded:Connect(function(__input)
			if __input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end

			self.__resizing = false
		end)

		UserInputService.InputChanged:Connect(function(__input)
			if not self.__resizing or __input.UserInputType ~= Enum.UserInputType.MouseMovement or self.__device ~= 'pc' then
				return
			end

local __delta : Vector2 = UserInputService:GetMouseLocation() - self.__resize_start

-- Resize directo en vez de crear un tween de 0.5 s en cada movimiento del mouse;
-- eso evita que los controles internos se queden persiguiendo el tamaño anterior.
__main.Size = UDim2.new(
    0,
    math.max(400, self.__size_start.X.Offset + __delta.X),
    0,
    math.max(300, self.__size_start.Y.Offset + __delta.Y)
)
		end)
	end

	local __original_size : UDim2 = __main.Size
	local __original_position : UDim2 = __main.Position

	local __is_animating : boolean = false
	local __current_tweens : { Tween } = {}

	local __saved_scroll_positions : { [ScrollingFrame]: Vector2 } = {}
local __active_slider_hitbox : GuiObject? = nil

	UserInputService.InputBegan:Connect(function(__input, __process)
		if __process then
			return
		end

		if __input.KeyCode ~= Enum.KeyCode.Insert then
			return
		end

		if __is_animating then
			for _, __tween in pairs(__current_tweens) do
				if __tween then
					__tween:Cancel()
				end
			end

			__current_tweens = {}
			__is_animating = false
		end

		if not self.__minimized then
			__is_animating = true

			self.__minimized = true

			__original_size = __main.Size
			__original_position = __main.Position

			if self.__current_tab and self.__current_tab.container then
				__saved_scroll_positions[self.__current_tab.container] = self.__current_tab.container.CanvasPosition
			end

			__main.ClipsDescendants = true

			local __expand_tween = __create_tween(__main, {
				Size = UDim2.new(__original_size.X.Scale, __original_size.X.Offset + 30, __original_size.Y.Scale, __original_size.Y.Offset + 30),
				Position = UDim2.new(__original_position.X.Scale, __original_position.X.Offset - (30 / 2), __original_position.Y.Scale, __original_position.Y.Offset - (30 / 2))
			}, 0.35)

			table.insert(__current_tweens, __expand_tween)

			__expand_tween.Completed:Connect(function()
				if not self.__minimized then
					__is_animating = false
					__main.ClipsDescendants = false

					return
				end

				local __shrink_tween = __create_tween(__main, {
					Size = UDim2.new(0, 0, 0, 0),
					Position = UDim2.new(__original_position.X.Scale, __original_position.X.Offset + (__original_size.X.Offset / 2), __original_position.Y.Scale, __original_position.Y.Offset + (__original_size.Y.Offset / 2)),
					BackgroundTransparency = 1
				}, 0.3)

				table.insert(__current_tweens, __shrink_tween)

				__shrink_tween.Completed:Connect(function()
					if self.__minimized then
						__main.Visible = false
					else
						__main.ClipsDescendants = false
					end

					__is_animating = false
					__current_tweens = {}
				end)
			end)
		else
			__is_animating = true

			self.__minimized = false

			__main.Size = UDim2.new(0, 0, 0, 0)
			__main.Position = UDim2.new(__original_position.X.Scale, __original_position.X.Offset + (__original_size.X.Offset / 2), __original_position.Y.Scale, __original_position.Y.Offset + (__original_size.Y.Offset / 2))
			__main.Visible = true
			__main.BackgroundTransparency = 0.1
			__main.ClipsDescendants = true

			local __grow_tween = __create_tween(__main, {
				Size = __original_size,
				Position = __original_position
			}, 0.25)

			table.insert(__current_tweens, __grow_tween)

			__grow_tween.Completed:Connect(function()
				__main.ClipsDescendants = false

				if self.__current_tab and self.__current_tab.container then
					local __container = self.__current_tab.container

					__container.ScrollBarImageTransparency = 0
					__container.Active = true
					__container.ScrollingEnabled = true

					if __saved_scroll_positions[__container] then
						__container.CanvasPosition = __saved_scroll_positions[__container]
					end
				end

				__is_animating = false
				__current_tweens = {}
			end)
		end
	end)

local __tab_container : ScrollingFrame = Instance.new('ScrollingFrame')
__tab_container.Name = 'TabContainer'
__tab_container.Size = UDim2.new(0, 140, 1, -51)
__tab_container.Position = UDim2.new(0, 6.7, 0, 51)
__tab_container.BackgroundTransparency = 1
__tab_container.BorderSizePixel = 0
__tab_container.ScrollBarThickness = 3
__tab_container.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 80)
__tab_container.ScrollingDirection = Enum.ScrollingDirection.Y
__tab_container.AutomaticCanvasSize = Enum.AutomaticSize.Y
__tab_container.CanvasSize = UDim2.new(0, 0, 0, 0)
__tab_container.ElasticBehavior = Enum.ElasticBehavior.Never
__tab_container.ZIndex = 2
__tab_container.Parent = __main
__search_container.Parent = __tab_container

local __tab_separator : Frame = Instance.new('Frame')
__tab_separator.Size = UDim2.new(0, 1, 1, -49)
__tab_separator.Position = UDim2.new(0, 150, 0, 49)
__tab_separator.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
__tab_separator.BorderSizePixel = 0
__tab_separator.ZIndex = 2
__tab_separator.Parent = __main

local __tab_layout : UIListLayout = Instance.new('UIListLayout')
__tab_layout.Padding = UDim.new(0, 5)
__tab_layout.SortOrder = Enum.SortOrder.LayoutOrder
__tab_layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
__tab_layout.Parent = __tab_container

local __tab_padding : UIPadding = Instance.new('UIPadding')
__tab_padding.PaddingTop = UDim.new(0, 8)
__tab_padding.PaddingBottom = UDim.new(0, 12)
__tab_padding.Parent = __tab_container

	__header.InputBegan:Connect(function(__input)
		if __input.UserInputType ~= Enum.UserInputType.MouseButton1 and __input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		self.__dragging = true

		self.__drag_start = __input.Position
		self.__start_pos = __main.Position

		__input.Changed:Connect(function()
			if __input.UserInputState ~= Enum.UserInputState.End then
				return
			end

			self.__dragging = false
		end)
	end)

	__header.InputChanged:Connect(function(__input)
		if __input.UserInputType ~= Enum.UserInputType.MouseMovement and __input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		self.__drag_input = __input
	end)

	UserInputService.InputChanged:Connect(function(__input)
		if __input ~= self.__drag_input or not self.__dragging then
			return
		end

		local __delta : Vector2 = __input.Position - self.__drag_start

		__create_tween(__main, {
			Position = UDim2.new(self.__start_pos.X.Scale, self.__start_pos.X.Offset + __delta.X, self.__start_pos.Y.Scale, self.__start_pos.Y.Offset + __delta.Y)
		}, 0.5)
	end)

	function Library:create_tab(__name : string, __icon : string?) : Tab
		local __tab : Tab = {}
		__tab.__library = self
__tab.__config_path = __sanitize_config_part(__name)

		local __tab_button : TextButton = Instance.new('TextButton')
		__tab_button.Size = UDim2.new(1, -10, 0, 35)
		__tab_button.Position = UDim2.new(0, 5, 0, 0)
		__tab_button.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
		__tab_button.BackgroundTransparency = 1
		__tab_button.BorderSizePixel = 0
		__tab_button.Text = ''
		__tab_button.AutoButtonColor = false
		__tab_button.ClipsDescendants = true
		__tab_button.ZIndex = 3
		__tab_button.Parent = __tab_container
		__create_round(__tab_button, 6)

		local __tab_outline : UIStroke = __create_outline(__tab_button)
		__tab_outline.Transparency = 1

		local __tab_highlight : Frame = Instance.new('Frame')
		__tab_highlight.Size = UDim2.new(0, 2, 0.6, 0)
		__tab_highlight.Position = UDim2.new(0, 3, 0.2, 0)
		__tab_highlight.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		__tab_highlight.BackgroundTransparency = 1
		__tab_highlight.BorderSizePixel = 0
		__tab_highlight.ZIndex = 4
		__tab_highlight.Parent = __tab_button
		__create_round(__tab_highlight, 1)

		local __tab_highlight_effect : Frame = Instance.new('Frame')
		__tab_highlight_effect.Size = UDim2.new(1, 0, 1, 0)
		__tab_highlight_effect.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		__tab_highlight_effect.BackgroundTransparency = 1
		__tab_highlight_effect.BorderSizePixel = 0
		__tab_highlight_effect.ZIndex = 3
		__tab_highlight_effect.Parent = __tab_button

		local __tab_icon : ImageLabel?
		local __label_x_offset : number = 10

		if __icon then
			__tab_icon = Instance.new('ImageLabel')
			__tab_icon.Size = UDim2.new(0, 16, 0, 16)
			__tab_icon.Position = UDim2.new(0, 10, 0.5, -8)
			__tab_icon.BackgroundTransparency = 1
			__tab_icon.Image = __icon
			__tab_icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
			__tab_icon.ZIndex = 4
			__tab_icon.Parent = __tab_button
			__label_x_offset = 32
		end

		local __tab_label : TextLabel = Instance.new('TextLabel')
		__tab_label.Size = UDim2.new(1, -__label_x_offset - 10, 1, 0)
		__tab_label.Position = UDim2.new(0, __label_x_offset, 0, 0)
		__tab_label.BackgroundTransparency = 1
		__tab_label.Text = __name
		__tab_label.TextColor3 = Color3.fromRGB(120, 120, 120)
		__tab_label.TextSize = 14
		__tab_label.Font = Enum.Font.GothamMedium
		__tab_label.TextXAlignment = Enum.TextXAlignment.Left
		__tab_label.ZIndex = 4
		__tab_label.Parent = __tab_button

		
         
local __container : ScrollingFrame = Instance.new('ScrollingFrame')
__container.Name = 'TabContent'
__container.Size = UDim2.new(1, -165, 1, -60)
__container.Position = UDim2.new(0, 155, 0, 55)
__container.BackgroundTransparency = 1
__container.BorderSizePixel = 0
__container.ScrollBarThickness = 3
__container.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 80)
__container.AutomaticCanvasSize = Enum.AutomaticSize.Y
__container.CanvasSize = UDim2.new(0, 0, 0, 0)
__container.ScrollingDirection = Enum.ScrollingDirection.Y
__container.Active = true
__container.ScrollingEnabled = true
__container.Visible = false
__container.ZIndex = 2
__container.Parent = __main

local __layout : UIListLayout = Instance.new('UIListLayout')
__layout.Padding = UDim.new(0, 6)
__layout.SortOrder = Enum.SortOrder.LayoutOrder
__layout.Parent = __container

local __container_padding : UIPadding = Instance.new('UIPadding')
__container_padding.PaddingTop = UDim.new(0, 10)
__container_padding.PaddingLeft = UDim.new(0, 1)
__container_padding.PaddingRight = UDim.new(0, 15)
__container_padding.PaddingBottom = UDim.new(0, 20)
__container_padding.Parent = __container


		local function __activate_tab()
			for _, __t in pairs(self.__tabs) do
				__t.container.Visible = false

				__t.button.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__t.label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__t.highlight.BackgroundTransparency = 1
				__t.outline.Transparency = 1
				__t.highlight_effect.BackgroundTransparency = 1

				if __t.icon then
					__t.icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
				end
			end

			__container.Visible = true

			local __layout_order : number = 0

			for _, __child in ipairs(__container:GetChildren()) do
				
if not (__child:IsA('Frame') or __child:IsA('TextButton')) then
    continue
end


				__child.LayoutOrder = __layout_order
				__layout_order += 1

				local __original_pos : UDim2 = __child.Position
				__child.Position = UDim2.new(0, 0, 0, -20)

				local __target_transparency : number = 1

				if __child.Name == 'Divider' then
					__target_transparency = 1
				elseif __child.Name:find('Module') then
					__target_transparency = 0.3
					__child.BackgroundTransparency = 1
			
elseif __child.Name == 'ColorPicker' then
    __target_transparency = 0.3
    __child.BackgroundTransparency = 1

        	elseif __child.Name:find('Button') or __child.Name:find('Checkbox') or __child.Name:find('Dropdown') then
					__target_transparency = 0.3
					__child.BackgroundTransparency = 1
				else
					__child.BackgroundTransparency = 1
				end

				local __outline_child = __child:FindFirstChild('UIStroke')

				if __outline_child then
					__outline_child.Transparency = 1
				end

				task.delay(__child.LayoutOrder * 0.03, function()
					__create_tween(__child, {
						Position = __original_pos,
						BackgroundTransparency = __target_transparency
					}, 0.25)

					if __outline_child then
						__create_tween(__outline_child, {Transparency = 0}, 0.25)
					end
				end)
			end

			__tab_button.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
			__tab_label.TextColor3 = Color3.fromRGB(255, 255, 255)
			__tab_outline.Transparency = 0
			__tab_highlight.Position = UDim2.new(0, -10, 0.2, 0)
			__tab_highlight.BackgroundTransparency = 0.1

			__create_tween(__tab_highlight, {Position = UDim2.new(0, 3, 0.2, 0)}, 0.5)

			if __tab_icon then
				__tab_icon.ImageColor3 = Color3.fromRGB(255, 255, 255)
			end

			self.__current_tab = __tab
		end

		__tab_button.MouseButton1Click:Connect(__activate_tab)

		__tab.button = __tab_button
		__tab.container = __container
		__tab.label = __tab_label
		__tab.highlight = __tab_highlight
		__tab.outline = __tab_outline
		__tab.highlight_effect = __tab_highlight_effect
		__tab.icon = __tab_icon

		table.insert(self.__tabs, __tab)

		if #self.__tabs == 1 then
			__activate_tab()
		end

		function __tab:create_button(__index : { title: string, callback: () -> () })
			local __button_frame : Frame = Instance.new('Frame')
			__button_frame.Name = 'Button'
			__button_frame.Size = UDim2.new(1, 2, 0, 40)
			__button_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__button_frame.BackgroundTransparency = 0.3
			__button_frame.BorderSizePixel = 0
			__button_frame.ZIndex = 3
			__button_frame.Parent = __container
			__create_round(__button_frame, 8)
			__create_outline(__button_frame)

			local __icon : ImageLabel = Instance.new('ImageLabel')
			__icon.Size = UDim2.new(0, 18, 0, 18)
			__icon.Position = UDim2.new(1, -35, 0.5, -9)
			__icon.BackgroundTransparency = 1
__icon.Image = 'rbxassetid://93530051461054'
			__icon.ImageColor3 = Color3.fromRGB(255, 255, 255)
			__icon.ZIndex = 4
			__icon.Parent = __button_frame

			local __label : TextLabel = Instance.new('TextLabel')
			__label.Size = UDim2.new(1, -60, 1, 0)
			__label.Position = UDim2.new(0, 15, 0, 0)
			__label.BackgroundTransparency = 1
			__label.Text = __index.title
			__label.TextColor3 = Color3.fromRGB(255, 255, 255)
			__label.TextSize = 15
			__label.Font = Enum.Font.Gotham
			__label.TextXAlignment = Enum.TextXAlignment.Left
			__label.ZIndex = 4
			__label.Parent = __button_frame

			local __button : TextButton = Instance.new('TextButton')
			__button.Size = UDim2.new(1, 0, 1, 0)
			__button.BackgroundTransparency = 1
			__button.Text = ''
			__button.ZIndex = 5
			__button.Parent = __button_frame

			__button.MouseButton1Click:Connect(function()
				__create_tween(__button_frame, {BackgroundColor3 = Color3.fromRGB(15, 15, 15)}, 0.1)

				task.delay(0.12, function()
					__create_tween(__button_frame, {BackgroundColor3 = Color3.fromRGB(8, 8, 8)}, 0.2)
				end)

				if __index.callback then
					__index.callback()
				end
			end)

			table.insert(self.__library.__all_elements, {name = __index.title, frame = __button_frame})
		end

		function __tab:create_divider(__text : string?)
			local __divider_frame : Frame = Instance.new('Frame')
			__divider_frame.Name = 'Divider'
			__divider_frame.Size = UDim2.new(1, 9, 0, 23)
			__divider_frame.BackgroundTransparency = 1
			__divider_frame.BorderSizePixel = 0
			__divider_frame.ZIndex = 3
			__divider_frame.Parent = __container
			__divider_frame.LayoutOrder = 0

			local __divider_label : TextLabel = Instance.new('TextLabel')
			__divider_label.Size = UDim2.new(1, -20, 1, 0)
			__divider_label.Position = UDim2.new(0, 5, 0, 0)
			__divider_label.BackgroundTransparency = 1
			__divider_label.Text = __text or ''
			__divider_label.TextColor3 = Color3.fromRGB(60, 60, 60)
			__divider_label.TextSize = 14
			__divider_label.Font = Enum.Font.GothamBold
			__divider_label.TextXAlignment = Enum.TextXAlignment.Left
			__divider_label.ZIndex = 4
			__divider_label.Parent = __divider_frame

			table.insert(self.__library.__all_elements, {name = __text or '', frame = __divider_frame})
		end
   
        
function __tab:create_colorpicker(__index)
    __index = __index or {}

    local title = __index.title or "Color Picker"
    local callback = __index.callback or function() end
    local appliedColor = __index.default or Color3.fromRGB(139, 92, 246)
    local originalColor = appliedColor
    local h, s, v = appliedColor:ToHSV()
    local opened = false
    local squareDragging = false
    local hueDragging = false
    local panel = Color3.fromRGB(8, 8, 8)
    local field = Color3.fromRGB(25, 25, 25)
    local border = Color3.fromRGB(35, 35, 35)
    local accent = Color3.fromRGB(90, 90, 90)
    local textColor = Color3.fromRGB(245, 245, 250)
    local mutedColor = Color3.fromRGB(150, 150, 165)
    local screenGui = self.__library.__window.euphoria

    
local frame = Instance.new("TextButton")
frame.Name = "ColorPicker"
frame.Size = UDim2.new(1, 2, 0, 40)
frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
frame.BackgroundTransparency = 0.3
frame.BorderSizePixel = 0
frame.Text = ""
frame.AutoButtonColor = false
frame.Selectable = false
frame.ZIndex = 3
frame.Parent = __container

__create_round(frame, 8)
local frameStroke = __create_outline(frame)

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -60, 1, 0)
label.Position = UDim2.new(0, 15, 0, 0)
label.BackgroundTransparency = 1
label.Text = title
label.TextColor3 = Color3.fromRGB(255, 255, 255)
label.TextSize = 15
label.Font = Enum.Font.Gotham
label.TextXAlignment = Enum.TextXAlignment.Left
label.ZIndex = 4
label.Parent = frame

local preview = Instance.new("Frame")
preview.Size = UDim2.new(0, 28, 0, 20)
preview.AnchorPoint = Vector2.new(1, 0.5)
preview.Position = UDim2.new(1, -13, 0.5, 0)
preview.BackgroundColor3 = appliedColor
preview.BorderSizePixel = 0
preview.ZIndex = 5
preview.Parent = frame

__create_round(preview, 5)
__create_outline(preview)

    frame.MouseEnter:Connect(function()
        if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then return end
        frame.BackgroundTransparency = 0.05
        frameStroke.Color = accent
        frameStroke.Transparency = 0.2
    end)

    frame.MouseLeave:Connect(function()
        frame.BackgroundTransparency = 0.25
        frameStroke.Color = border
        frameStroke.Transparency = 0
    end)

    local blocker = Instance.new("TextButton")
    blocker.Name = "ColorPickerBlocker"
    blocker.Size = UDim2.new(1, 0, 1, 0)
    blocker.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    blocker.BackgroundTransparency = 0.45
    blocker.BorderSizePixel = 0
    blocker.Text = ""
    blocker.AutoButtonColor = false
    blocker.Selectable = false
    blocker.Visible = false
    blocker.ZIndex = 150
    blocker.Parent = screenGui

    local popup = Instance.new("Frame")
    popup.Name = "ColorPickerPopup"
    popup.AnchorPoint = Vector2.new(0.5, 0.5)
    popup.Position = UDim2.new(0.5, 0, 0.5, 0)
    popup.Size = UDim2.new(0, 320, 0, 280)
    popup.BackgroundColor3 = panel
    popup.BorderSizePixel = 0
    popup.Visible = false
    popup.ZIndex = 200
    popup.Parent = screenGui
    __create_round(popup, 14)
    local popupStroke = __create_outline(popup)
    popupStroke.Color = border
    popupStroke.Thickness = 1

    local popupScale = Instance.new("UIScale")
    popupScale.Scale = 1
    popupScale.Parent = popup

    
local function updatePopupScale()
    local main = self.__library.__window.main
    if not main or not main.Parent then
        return
    end

    local size = main.AbsoluteSize
    local baseWidth = 320
    local baseHeight = 280

    local availableWidth = math.max(180, size.X - 30)
    local availableHeight = math.max(180, size.Y - 30)

    popupScale.Scale = math.min(
        1,
        availableWidth / baseWidth,
        availableHeight / baseHeight
    )
end

updatePopupScale()

local main = self.__library.__window.main
main:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePopupScale)

    local popupTitle = Instance.new("TextLabel")
    popupTitle.BackgroundTransparency = 1
    popupTitle.Position = UDim2.new(0, 16, 0, 11)
    popupTitle.Size = UDim2.new(1, -52, 0, 24)
    popupTitle.Font = Enum.Font.GothamBold
    popupTitle.Text = title
    popupTitle.TextColor3 = textColor
    popupTitle.TextSize = 14
    popupTitle.TextXAlignment = Enum.TextXAlignment.Left
    popupTitle.ZIndex = 201
    popupTitle.Parent = popup

    local closeButton = Instance.new("TextButton")
    closeButton.Size = UDim2.new(0, 26, 0, 26)
    closeButton.AnchorPoint = Vector2.new(1, 0)
    closeButton.Position = UDim2.new(1, -9, 0, 9)
    closeButton.BackgroundColor3 = field
    closeButton.BorderSizePixel = 0
    closeButton.Text = "×"
    closeButton.Font = Enum.Font.GothamBold
    closeButton.TextSize = 18
    closeButton.TextColor3 = mutedColor
    closeButton.Selectable = false
    closeButton.ZIndex = 202
    closeButton.Parent = popup
    __create_round(closeButton, 7)

    local square = Instance.new("Frame")
    square.Position = UDim2.new(0, 16, 0, 45)
    square.Size = UDim2.new(0, 160, 0, 140)
    square.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
    square.BorderSizePixel = 0
    square.Active = true
    square.ClipsDescendants = true
    square.ZIndex = 201
    square.Parent = popup
    __create_round(square, 10)

    local whiteLayer = Instance.new("Frame")
    whiteLayer.Size = UDim2.new(1, 0, 1, 0)
    whiteLayer.BackgroundColor3 = Color3.new(1, 1, 1)
    whiteLayer.BorderSizePixel = 0
    whiteLayer.ZIndex = 202
    whiteLayer.Parent = square
    local whiteGradient = Instance.new("UIGradient")
    whiteGradient.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(1, 1)
    })
    whiteGradient.Parent = whiteLayer
    __create_round(whiteLayer, 10)

    local blackLayer = Instance.new("Frame")
    blackLayer.Size = UDim2.new(1, 0, 1, 0)
    blackLayer.BackgroundColor3 = Color3.new(0, 0, 0)
    blackLayer.BorderSizePixel = 0
    blackLayer.ZIndex = 203
    blackLayer.Parent = square
    local blackGradient = Instance.new("UIGradient")
    blackGradient.Rotation = 90
    blackGradient.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(1, 0)
    })
    blackGradient.Parent = blackLayer
    __create_round(blackLayer, 10)

    local squareInput = Instance.new("TextButton")
    squareInput.Size = UDim2.new(1, 0, 1, 0)
    squareInput.BackgroundTransparency = 1
    squareInput.Text = ""
    squareInput.AutoButtonColor = false
    squareInput.Active = true
    squareInput.ZIndex = 204
    squareInput.Parent = square

    local cursor = Instance.new("Frame")
    cursor.AnchorPoint = Vector2.new(0.5, 0.5)
    cursor.Size = UDim2.new(0, 11, 0, 11)
    cursor.Position = UDim2.new(s, 0, 1 - v, 0)
    cursor.BackgroundColor3 = Color3.new(1, 1, 1)
    cursor.BorderSizePixel = 0
    cursor.ZIndex = 205
    cursor.Parent = square
    __create_round(cursor, 6)
    local cursorStroke = __create_outline(cursor)
    cursorStroke.Color = Color3.new(0, 0, 0)
    cursorStroke.Thickness = 2

    local hueBar = Instance.new("Frame")
    hueBar.Position = UDim2.new(0, 186, 0, 45)
    hueBar.Size = UDim2.new(0, 10, 0, 140)
    hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
    hueBar.BorderSizePixel = 0
    hueBar.Active = true
    hueBar.ZIndex = 201
    hueBar.Parent = popup
    __create_round(hueBar, 5)

    local hueGradient = Instance.new("UIGradient")
    hueGradient.Rotation = 90
    hueGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
        ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
        ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
        ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
        ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0))
    })
    hueGradient.Parent = hueBar

    local hueInput = Instance.new("TextButton")
    hueInput.Size = UDim2.new(1, 0, 1, 0)
    hueInput.BackgroundTransparency = 1
    hueInput.Text = ""
    hueInput.AutoButtonColor = false
    hueInput.Active = true
    hueInput.ZIndex = 204
    hueInput.Parent = hueBar

    local hueCursor = Instance.new("Frame")
    hueCursor.AnchorPoint = Vector2.new(0.5, 0.5)
    hueCursor.Position = UDim2.new(0.5, 0, h, 0)
    hueCursor.Size = UDim2.new(1, 4, 0, 4)
    hueCursor.BackgroundColor3 = Color3.new(1, 1, 1)
    hueCursor.BorderSizePixel = 0
    hueCursor.ZIndex = 205
    hueCursor.Parent = hueBar
    __create_round(hueCursor, 2)
    local hueStroke = __create_outline(hueCursor)
    hueStroke.Color = Color3.new(0, 0, 0)
    hueStroke.Thickness = 1

    local hexBox = Instance.new("TextBox")
    hexBox.Position = UDim2.new(0, 216, 0, 45)
    hexBox.Size = UDim2.new(0, 88, 0, 26)
    hexBox.BackgroundColor3 = field
    hexBox.BorderSizePixel = 0
    hexBox.Font = Enum.Font.Gotham
    hexBox.TextSize = 12
    hexBox.TextColor3 = textColor
    hexBox.Text = "#8B5CF6"
    hexBox.ClearTextOnFocus = false
    hexBox.ZIndex = 202
    hexBox.Parent = popup
    __create_round(hexBox, 7)
    local hexStroke = __create_outline(hexBox)
    hexStroke.Color = border

    local function createRGBBox(name, yPos)
        local box = Instance.new("TextBox")
        box.Position = UDim2.new(0, 216, 0, yPos)
        box.Size = UDim2.new(0, 50, 0, 26)
        box.BackgroundColor3 = field
        box.BorderSizePixel = 0
        box.Font = Enum.Font.Gotham
        box.TextSize = 12
        box.TextColor3 = textColor
        box.Text = "0"
        box.ClearTextOnFocus = false
        box.ZIndex = 202
        box.Parent = popup
        __create_round(box, 7)
        local boxStroke = __create_outline(box)
        boxStroke.Color = border

        local nameLabel = Instance.new("TextLabel")
        nameLabel.BackgroundTransparency = 1
        nameLabel.Position = UDim2.new(0, 270, 0, yPos)
        nameLabel.Size = UDim2.new(0, 34, 0, 26)
        nameLabel.Font = Enum.Font.Gotham
        nameLabel.Text = name
        nameLabel.TextColor3 = mutedColor
        nameLabel.TextSize = 11
        nameLabel.TextXAlignment = Enum.TextXAlignment.Left
        nameLabel.ZIndex = 202
        nameLabel.Parent = popup
        return box
    end

    local rBox = createRGBBox("R", 78)
    local gBox = createRGBBox("G", 110)
    local bBox = createRGBBox("B", 142)

    local finalPreview = Instance.new("Frame")
    finalPreview.Position = UDim2.new(0, 16, 0, 198)
    finalPreview.Size = UDim2.new(0, 50, 0, 28)
    finalPreview.BackgroundColor3 = appliedColor
    finalPreview.BorderSizePixel = 0
    finalPreview.ZIndex = 201
    finalPreview.Parent = popup
    __create_round(finalPreview, 7)
    local finalPreviewStroke = __create_outline(finalPreview)
    finalPreviewStroke.Color = border

    local function makePopupButton(buttonText, position, size, color)
        local button = Instance.new("TextButton")
        button.Position = position
        button.Size = size
        button.BackgroundColor3 = color
        button.BorderSizePixel = 0
        button.Text = buttonText
        button.TextColor3 = textColor
        button.TextSize = 12
        button.Font = Enum.Font.GothamSemibold
        button.AutoButtonColor = true
        button.Selectable = false
        button.ZIndex = 202
        button.Parent = popup
        __create_round(button, 8)
        return button
    end

    local cancelButton = makePopupButton(
        "Cancelar",
        UDim2.new(0, 80, 0, 198),
        UDim2.new(0, 90, 0, 28),
        field
    )
    local cancelStroke = __create_outline(cancelButton)
    cancelStroke.Color = border

    
local applyButton = makePopupButton(
    "Aplicar",
    UDim2.new(0, 180, 0, 198),
    UDim2.new(0, 120, 0, 28),
    Color3.fromRGB(8, 8, 8)
)
applyButton.TextColor3 = Color3.fromRGB(255, 255, 255)


    local function updateDisplay()
        local selected = Color3.fromHSV(h, s, v)
        preview.BackgroundColor3 = selected
        finalPreview.BackgroundColor3 = selected
        square.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        cursor.Position = UDim2.new(s, 0, 1 - v, 0)
        cursor.BackgroundColor3 = Color3.new(1, 1, 1)
        hueCursor.Position = UDim2.new(0.5, 0, h, 0)

        local r = math.floor(selected.R * 255 + 0.5)
        local g = math.floor(selected.G * 255 + 0.5)
        local b = math.floor(selected.B * 255 + 0.5)
        hexBox.Text = string.format("#%02X%02X%02X", r, g, b)
        rBox.Text = tostring(r)
        gBox.Text = tostring(g)
        bBox.Text = tostring(b)
    end

    local function updateFromRGB()
        local r = math.clamp(tonumber(rBox.Text) or 0, 0, 255)
        local g = math.clamp(tonumber(gBox.Text) or 0, 0, 255)
        local b = math.clamp(tonumber(bBox.Text) or 0, 0, 255)
        local selected = Color3.fromRGB(r, g, b)
        h, s, v = selected:ToHSV()
        updateDisplay()
    end

    local function updateFromHex()
        local raw = hexBox.Text:gsub("#", "")
        if #raw == 6 and raw:match("^[%x]+$") then
            local r = tonumber(raw:sub(1, 2), 16)
            local g = tonumber(raw:sub(3, 4), 16)
            local b = tonumber(raw:sub(5, 6), 16)
            local selected = Color3.fromRGB(r, g, b)
            h, s, v = selected:ToHSV()
            updateDisplay()
        else
            updateDisplay()
        end
    end

    local function updateSquare(input)
        local size = squareInput.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then return end
        s = math.clamp((input.Position.X - squareInput.AbsolutePosition.X) / size.X, 0, 1)
        v = 1 - math.clamp((input.Position.Y - squareInput.AbsolutePosition.Y) / size.Y, 0, 1)
        updateDisplay()
    end

    local function updateHue(input)
        local size = hueInput.AbsoluteSize
        if size.Y <= 0 then return end
        h = math.clamp((input.Position.Y - hueInput.AbsolutePosition.Y) / size.Y, 0, 1)
        updateDisplay()
    end

    squareInput.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            squareDragging = true
            updateSquare(input)
        end
    end)
    hueInput.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            hueDragging = true
            updateHue(input)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        if squareDragging then
            updateSquare(input)
        elseif hueDragging then
            updateHue(input)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            squareDragging = false
            hueDragging = false
        end
    end)

    rBox.FocusLost:Connect(updateFromRGB)
    gBox.FocusLost:Connect(updateFromRGB)
    bBox.FocusLost:Connect(updateFromRGB)
    hexBox.FocusLost:Connect(updateFromHex)

    local function closePopup(restoreColor)
        if restoreColor then
            h, s, v = originalColor:ToHSV()
            updateDisplay()
        end
        opened = false
        popup.Visible = false
        blocker.Visible = false
    end

    frame.Activated:Connect(function()
        if opened then return end
        opened = true
        originalColor = appliedColor
        h, s, v = appliedColor:ToHSV()
        updateDisplay()
        updatePopupScale()
        blocker.Visible = true
        popup.Visible = true
    end)

    closeButton.Activated:Connect(function()
        closePopup(true)
    end)
    
    
cancelButton.Activated:Connect(function()
    h, s, v = originalColor:ToHSV()
    updateDisplay()
end)


    applyButton.Activated:Connect(function()
        appliedColor = Color3.fromHSV(h, s, v)
        originalColor = appliedColor
        preview.BackgroundColor3 = appliedColor
        pcall(callback, appliedColor)
        closePopup(false)
    end)

    updateDisplay()

    table.insert(self.__library.__all_elements, {
        name = title,
        frame = frame
    })

    self.__library:_register_config_item(self.__config_path, "color", title, function()
        return {appliedColor.R, appliedColor.G, appliedColor.B}
    end, function(__value)
        if type(__value) ~= "table"
            or type(__value[1]) ~= "number"
            or type(__value[2]) ~= "number"
            or type(__value[3]) ~= "number" then
            return
        end

        appliedColor = Color3.new(
            math.clamp(__value[1], 0, 1),
            math.clamp(__value[2], 0, 1),
            math.clamp(__value[3], 0, 1)
        )
        originalColor = appliedColor
        h, s, v = appliedColor:ToHSV()
        updateDisplay()
        pcall(callback, appliedColor)
    end)

    return {
        GetColor = function()
            return appliedColor
        end,
        SetColor = function(_, newColor)
            if typeof(newColor) ~= "Color3" then return end
            appliedColor = newColor
            originalColor = newColor
            h, s, v = newColor:ToHSV()
            updateDisplay()
        end
    }
end

function __tab:create_slider(__index)
    __index = __index or {}

    local __min = __index.minimum or 0
    local __max = __index.maximum or 100
    local __rounding = __index.rounding or 0
    local __callback = __index.callback or function() end
    local __value = __index.default or __min
    local __dragging = false
    local __activeInput = nil
    local __scrolling_container = self.container
    local __scrolling_was_enabled = true

    local __slider_frame = Instance.new("Frame")
    __slider_frame.Name = "Slider"
    __slider_frame.Size = UDim2.new(1, 3, 0, 50)
    __slider_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
    __slider_frame.BackgroundTransparency = 0.3
    __slider_frame.BorderSizePixel = 0
    __slider_frame.ZIndex = 3
    __slider_frame.Parent = __container
    __create_round(__slider_frame, 8)
    __create_outline(__slider_frame)

    local __label = Instance.new("TextLabel")
    __label.Size = UDim2.new(0.6, 0, 0, 20)
    __label.Position = UDim2.new(0, 15, 0, 8)
    __label.BackgroundTransparency = 1
    __label.Text = __index.title or "Slider"
    __label.TextColor3 = Color3.fromRGB(255, 255, 255)
    __label.TextSize = 16
    __label.Font = Enum.Font.Gotham
    __label.TextXAlignment = Enum.TextXAlignment.Left
    __label.ZIndex = 4
    __label.Parent = __slider_frame

    local __value_label = Instance.new("TextLabel")
    __value_label.Size = UDim2.new(0.3, 0, 0, 20)
    __value_label.Position = UDim2.new(0.7, -15, 0, 8)
    __value_label.BackgroundTransparency = 1
    __value_label.TextColor3 = Color3.fromRGB(160, 160, 160)
    __value_label.TextSize = 13
    __value_label.Font = Enum.Font.GothamMedium
    __value_label.TextXAlignment = Enum.TextXAlignment.Right
    __value_label.ZIndex = 4
    __value_label.Parent = __slider_frame

    local __slider_track_bg = Instance.new("Frame")
    __slider_track_bg.Size = UDim2.new(1, -30, 0, 4)
    __slider_track_bg.Position = UDim2.new(0, 15, 1, -18)
    __slider_track_bg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    __slider_track_bg.BorderSizePixel = 0
    __slider_track_bg.ZIndex = 4
    __slider_track_bg.Parent = __slider_frame
    __create_round(__slider_track_bg, 2)

    
    local __slider_track = Instance.new("Frame")
    __slider_track.Size = UDim2.new(0, 0, 1, 0)
    __slider_track.BackgroundColor3 = Color3.fromRGB(145, 145, 145)
    __slider_track.BorderSizePixel = 0
    __slider_track.ZIndex = 5
    __slider_track.Parent = __slider_track_bg
    __create_round(__slider_track, 2)

    local __slider_ball = Instance.new("Frame")
    __slider_ball.Name = "SliderKnob"
    __slider_ball.Size = UDim2.new(0, 14, 0, 14)
    __slider_ball.AnchorPoint = Vector2.new(0.5, 0.5)
    __slider_ball.Position = UDim2.new(0, 0, 0.5, 0)
    __slider_ball.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    __slider_ball.BorderSizePixel = 0
    __slider_ball.ZIndex = 7
    __slider_ball.Parent = __slider_track_bg
    __create_round(__slider_ball, 7)

    local __ball_outline = __create_outline(__slider_ball)
    __ball_outline.Color = Color3.fromRGB(100, 100, 100)
    __ball_outline.Thickness = 1

    local __slider_hitbox = Instance.new("TextButton")
    __slider_hitbox.Name = "SliderHitbox"
    __slider_hitbox.Size = UDim2.new(0, 26, 0, 26)
    __slider_hitbox.AnchorPoint = Vector2.new(0.5, 0.5)
    __slider_hitbox.Position = UDim2.new(0, 0, 0.5, 0)
    __slider_hitbox.BackgroundTransparency = 1
    __slider_hitbox.Text = ""
    __slider_hitbox.AutoButtonColor = false
    __slider_hitbox.Active = true
    __slider_hitbox.Selectable = true
    __slider_hitbox.ZIndex = 8
    __slider_hitbox.Parent = __slider_track_bg

    local function __get_position(__input)
        local __width = __slider_track_bg.AbsoluteSize.X
        if __width <= 0 then
            return 0
        end

        return math.clamp(
            (__input.Position.X - __slider_track_bg.AbsolutePosition.X) / __width,
            0,
            1
        )
    end

    local function __refresh_slider(__position)
        __position = math.clamp(__position, 0, 1)

        local __range = __max - __min
        __value = __min + __range * __position

        if __rounding > 0 then
            __value = __min
                + math.floor((__value - __min) / __rounding + 0.5) * __rounding
        else
            __value = math.floor(__value + 0.5)
        end

        __value = math.clamp(__value, __min, __max)

        local __display_position = 0
        if __range ~= 0 then
            __display_position = (__value - __min) / __range
        end

        __value_label.Text = tostring(__value)
        __slider_track.Size = UDim2.new(__display_position, 0, 1, 0)
        __slider_ball.Position = UDim2.new(__display_position, 0, 0.5, 0)
        __slider_hitbox.Position = UDim2.new(__display_position, 0, 0.5, 0)

        __callback(__value)
    end

    local function __set_value(__new_value)
        if __max < __min then
            return
        end

        __new_value = math.clamp(__new_value, __min, __max)

        local __position = 0
        if __max ~= __min then
            __position = (__new_value - __min) / (__max - __min)
        end

        __refresh_slider(__position)
    end

    __slider_hitbox.InputBegan:Connect(function(__input)
        if __input.UserInputType ~= Enum.UserInputType.Touch
            and __input.UserInputType ~= Enum.UserInputType.MouseButton1 then
            return
        end

        if __activeInput ~= nil then
            return
        end

        if __active_slider_hitbox ~= nil then
            return
        end

        __active_slider_hitbox = __slider_hitbox
        __activeInput = __input
        __dragging = true
        __scrolling_was_enabled = __scrolling_container.ScrollingEnabled
        __scrolling_container.ScrollingEnabled = false

        __slider_ball:TweenSize(
            UDim2.new(0, 18, 0, 18),
            Enum.EasingDirection.Out,
            Enum.EasingStyle.Quad,
            0.1,
            true
        )

        __refresh_slider(__get_position(__input))
    end)

    UserInputService.InputChanged:Connect(function(__input)
        if __active_slider_hitbox ~= __slider_hitbox or not __dragging or not __activeInput then
            return
        end

        if __activeInput.UserInputType == Enum.UserInputType.Touch then
            if __input ~= __activeInput then
                return
            end
        elseif __input.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end

        __refresh_slider(__get_position(__input))
    end)

    UserInputService.InputEnded:Connect(function(__input)
        if not __activeInput then
            return
        end

        local __sameInput = __input == __activeInput
        local __mouseReleased = __activeInput.UserInputType
            == Enum.UserInputType.MouseButton1
            and __input.UserInputType == Enum.UserInputType.MouseButton1

        if __sameInput or __mouseReleased then
            __dragging = false
            __activeInput = nil
            __active_slider_hitbox = nil
            __scrolling_container.ScrollingEnabled = __scrolling_was_enabled

            __slider_ball:TweenSize(
                UDim2.new(0, 14, 0, 14),
                Enum.EasingDirection.Out,
                Enum.EasingStyle.Quad,
                0.1,
                true
            )
        end
    end)

    __set_value(__value)

    table.insert(self.__library.__all_elements, {
        name = __index.title,
        frame = __slider_frame
    })

    self.__library:_register_config_item(self.__config_path, 'slider', __index.title or 'Slider', function()
        return __value
    end, __set_value)

    return {
        Set = function(__self, __new_value)
            __set_value(__new_value)
        end
    }
end


		function __tab:create_textbox(__index : { title: string, placeholder: string?, callback: (text: string) -> () }) : { Set: (self: any, text: string) -> () }
			local __callback : (text: string) -> () = __index.callback or (function() end)

			local __textbox_frame : Frame = Instance.new('Frame')
			__textbox_frame.Name = 'Textbox'
			__textbox_frame.Size = __allow_resize and UDim2.new(1, 2, 0, 60) or UDim2.new(1, 2, 0, 40)
			__textbox_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__textbox_frame.BackgroundTransparency = 0.3
			__textbox_frame.BorderSizePixel = 0
			__textbox_frame.ClipsDescendants = __allow_resize
			__textbox_frame.ZIndex = 3
			__textbox_frame.Parent = __container
			__create_round(__textbox_frame, 8)
			__create_outline(__textbox_frame)

			local __label : TextLabel = Instance.new('TextLabel')
			__label.Size = __allow_resize and UDim2.new(1, -20, 0, 18) or UDim2.new(0, 100, 1, 0)
			__label.Position = __allow_resize and UDim2.new(0, 10, 0, 2) or UDim2.new(0, 15, 0, 0)
			__label.BackgroundTransparency = 1
			__label.Text = __index.title
			__label.TextColor3 = Color3.fromRGB(255, 255, 255)
			__label.TextSize = __allow_resize and 12 or 16
			__label.Font = Enum.Font.Gotham
			__label.TextXAlignment = Enum.TextXAlignment.Left
			__label.ZIndex = 4
			__label.Parent = __textbox_frame

			local __input_container : Frame = Instance.new('Frame')
			__input_container.Size = __allow_resize and UDim2.new(1, -20, 0, 28) or UDim2.new(0, 200, 0, 28)
			__input_container.Position = __allow_resize and UDim2.new(0, 10, 0, 27) or UDim2.new(1, -210, 0.5, -14)
			__input_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__input_container.BackgroundTransparency = 0.4
			__input_container.BorderSizePixel = 0
			__input_container.ZIndex = 4
			__input_container.Parent = __textbox_frame
			__create_round(__input_container, 6)
			__create_outline(__input_container)

			local __icon_container : Frame = Instance.new('Frame')
			__icon_container.Size = UDim2.new(0, 28, 1, 0)
			__icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__icon_container.BackgroundTransparency = 0.6
			__icon_container.BorderSizePixel = 0
			__icon_container.ZIndex = 4
			__icon_container.Parent = __input_container
			__create_round(__icon_container, 6)

			local __input_divider : Frame = Instance.new('Frame')
			__input_divider.Size = UDim2.new(0, 1, 0.6, 0)
			__input_divider.Position = UDim2.new(0, 28, 0.2, 0)
			__input_divider.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
			__input_divider.BorderSizePixel = 0
			__input_divider.ZIndex = 5
			__input_divider.Parent = __input_container

			local __textbox_icon : ImageLabel = Instance.new('ImageLabel')
			__textbox_icon.Size = UDim2.new(0, 16, 0, 16)
			__textbox_icon.Position = UDim2.new(0.5, -8, 0.5, -8)
			__textbox_icon.BackgroundTransparency = 1
			__textbox_icon.Image = 'rbxassetid://10723433811'
			__textbox_icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
			__textbox_icon.ZIndex = 5
			__textbox_icon.Parent = __icon_container

			local __textbox : TextBox = Instance.new('TextBox')
			__textbox.Size = UDim2.new(1, -35, 1, 0)
			__textbox.Position = UDim2.new(0, 32, 0, 0)
			__textbox.BackgroundTransparency = 1
			__textbox.Text = ''
			__textbox.PlaceholderText = __index.placeholder or ''
			__textbox.TextColor3 = Color3.fromRGB(255, 255, 255)
			__textbox.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
			__textbox.TextSize = 13
			__textbox.Font = Enum.Font.Gotham
			__textbox.TextXAlignment = Enum.TextXAlignment.Left
			__textbox.ClearTextOnFocus = false
			__textbox.ZIndex = 5
			__textbox.Parent = __input_container

			__textbox.FocusLost:Connect(function(__enter_pressed)
				if not __enter_pressed then
					return
				end

				__callback(__textbox.Text)
			end)

			table.insert(self.__library.__all_elements, {name = __index.title, frame = __textbox_frame})

self.__library:_register_config_item(self.__config_path, 'textbox', __index.title or 'Textbox', function()
return __textbox.Text
end, function(__value)
if type(__value) ~= 'string' then
return
end
__textbox.Text = __value
__callback(__value)
end)

			return {
				Set = function(__self, __new_text : string)
					__textbox.Text = __new_text
				end
			}
		end

		function __tab:create_module(__index : { title: string, default: boolean?, callback: (state: boolean) -> () }) : Module
			local __module : Module = {}

			__module.__elements = {}
			__module.__library = self.__library
__module.__config_path = self.__config_path .. '/module/' .. __sanitize_config_part(__index.title or 'Module')

			local __default : boolean = __index.default or false
			local __callback : (state: boolean) -> () = __index.callback or (function() end)
			local __toggled : boolean = __default
			local __current_keybind : Enum.KeyCode? = nil
			local __waiting_for_key : boolean = false
			local __header_extra : number = 0

			local __module_frame : Frame = Instance.new('Frame')
			__module_frame.Name = 'Module'
			__module_frame.Size = UDim2.new(1, 2, 0, 40)
			__module_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__module_frame.BackgroundTransparency = 0.3
			__module_frame.BorderSizePixel = 0
			__module_frame.ClipsDescendants = false
			__module_frame.ZIndex = 3
			__module_frame.Parent = __container
			__create_round(__module_frame, 8)
			__create_outline(__module_frame)

			local __label : TextLabel = Instance.new('TextLabel')
			__label.Size = UDim2.new(1, -110, 0, 40)
			__label.Position = UDim2.new(0, 15, 0, 0)
			__label.BackgroundTransparency = 1
			__label.Text = __index.title
			__label.TextColor3 = Color3.fromRGB(255, 255, 255)
			__label.TextSize = 15
			__label.Font = Enum.Font.Gotham
			__label.TextXAlignment = Enum.TextXAlignment.Left
			__label.ZIndex = 4
			__label.Parent = __module_frame

			local __keybind_btn : TextButton = Instance.new('TextButton')
			__keybind_btn.Size = UDim2.new(0, 30, 0, 24)
			__keybind_btn.Position = UDim2.new(1, -90, 0, 8)
			__keybind_btn.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
			__keybind_btn.BorderSizePixel = 0
			__keybind_btn.Text = ''
			__keybind_btn.ZIndex = 5
			__keybind_btn.Parent = __module_frame
			__create_round(__keybind_btn, 6)
			__create_outline(__keybind_btn)

			local __keybind_icon : ImageLabel = Instance.new('ImageLabel')
			__keybind_icon.Size = UDim2.new(0, 16, 0, 16)
			__keybind_icon.Position = UDim2.new(0.5, -8, 0.5, -8)
			__keybind_icon.BackgroundTransparency = 1
			__keybind_icon.Image = 'rbxassetid://10709818996'
			__keybind_icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
			__keybind_icon.ZIndex = 6
			__keybind_icon.Parent = __keybind_btn

			local __keybind_label : TextLabel = Instance.new('TextLabel')
			__keybind_label.Size = UDim2.new(1, 0, 1, 0)
			__keybind_label.BackgroundTransparency = 1
			__keybind_label.Text = ''
			__keybind_label.TextColor3 = Color3.fromRGB(255, 255, 255)
			__keybind_label.TextSize = 10
			__keybind_label.Font = Enum.Font.GothamBold
			__keybind_label.ZIndex = 7
			__keybind_label.Parent = __keybind_btn

			local __toggle_frame : Frame = Instance.new('Frame')
			__toggle_frame.Size = UDim2.new(0, 45, 0, 24)
			__toggle_frame.Position = UDim2.new(1, -55, 0, 8)
			__toggle_frame.BackgroundColor3 = __toggled and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(25, 25, 25)
			__toggle_frame.BorderSizePixel = 0
			__toggle_frame.ZIndex = 4
			__toggle_frame.Parent = __module_frame
			__create_round(__toggle_frame, 12)
			__create_outline(__toggle_frame)

			local __toggle_circle : Frame = Instance.new('Frame')
			__toggle_circle.Size = UDim2.new(0, 18, 0, 18)
			__toggle_circle.Position = __toggled and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
			__toggle_circle.BackgroundColor3 = __toggled and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
			__toggle_circle.BorderSizePixel = 0
			__toggle_circle.ZIndex = 5
			__toggle_circle.Parent = __toggle_frame
			__create_round(__toggle_circle, 9)

			local __button : TextButton = Instance.new('TextButton')
			__button.Size = UDim2.new(1, -100, 0, 40)
			__button.BackgroundTransparency = 1
			__button.Text = ''
			__button.ZIndex = 5
			__button.Parent = __module_frame

			local __toggle_button : TextButton = Instance.new('TextButton')
			__toggle_button.Size = UDim2.new(0, 45, 0, 24)
			__toggle_button.Position = UDim2.new(1, -55, 0, 8)
			__toggle_button.BackgroundTransparency = 1
			__toggle_button.Text = ''
			__toggle_button.ZIndex = 6
			__toggle_button.Parent = __module_frame

			local __module_separator : Frame = Instance.new('Frame')
			__module_separator.Size = UDim2.new(1, -20, 0, 1)
			__module_separator.Position = UDim2.new(0, 10, 0, 40)
			__module_separator.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
			__module_separator.BorderSizePixel = 0
			__module_separator.ZIndex = 4
			__module_separator.Visible = false
			__module_separator.Parent = __module_frame

			local __module_container : Frame = Instance.new('Frame')
			__module_container.Size = UDim2.new(1, 0, 0, 0)
			__module_container.Position = UDim2.new(0, 0, 0, 45)
			__module_container.BackgroundTransparency = 1
			__module_container.Visible = false
			__module_container.ZIndex = 4
			__module_container.Parent = __module_frame

			local __module_padding : UIPadding = Instance.new('UIPadding')
			__module_padding.PaddingLeft = UDim.new(0, 10)
			__module_padding.PaddingRight = UDim.new(0, 10)
			__module_padding.PaddingTop = UDim.new(0, 1)
			__module_padding.Parent = __module_container

			local __module_layout : UIListLayout = Instance.new('UIListLayout')
			__module_layout.Padding = UDim.new(0, 5)
			__module_layout.SortOrder = Enum.SortOrder.LayoutOrder
			__module_layout.Parent = __module_container

			local function __update_module_height()
				local __total_height : number = 40 + __header_extra

				for _, __elem in pairs(__module.__elements) do
					__total_height += __elem.Size.Y.Offset + 5
				end

				__create_tween(__module_frame, {Size = UDim2.new(1, 2, 0, __total_height + 10)}, 0.3)
			end

			local function __toggle_module(__state : boolean)
				if __toggled == __state then
					return
				end

				__toggled = __state

				__create_tween(__toggle_frame, {BackgroundColor3 = __toggled and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(25, 25, 25)}, 0.3)
				__create_tween(__toggle_circle, {
					Position = __toggled and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9),
					BackgroundColor3 = __toggled and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
				}, 0.3)

				if __toggled and #__module.__elements > 0 then
					__module_separator.Visible = true
					__module_container.Visible = true

					__update_module_height()
				elseif not __toggled then
					__create_tween(__module_frame, {Size = UDim2.new(1, 2, 0, 40 + __header_extra)}, 0.3)

					__module_separator.Visible = false
					__module_container.Visible = false
				end

				__callback(__toggled)
			end

self.__library:_register_config_item(__module.__config_path, 'toggle', __index.title or 'Module', function()
return __toggled
end, function(__value)
if type(__value) == 'boolean' then
__toggle_module(__value)
end
end)

self.__library:_register_config_item(__module.__config_path, 'keybind', 'Keybind', function()
return __current_keybind and __current_keybind.Name or ''
end, function(__value)
if type(__value) ~= 'string' then
return
end

if __value == '' then
__current_keybind = nil
else
local __saved_key = Enum.KeyCode[__value]
if not __saved_key then
return
end
__current_keybind = __saved_key
end

__keybind_label.Text = __current_keybind and __current_keybind.Name or ''
__create_tween(__keybind_icon, {ImageTransparency = __current_keybind and 1 or 0}, 0.2)
end)

			__keybind_btn.MouseButton1Click:Connect(function()
				if __waiting_for_key then
					__waiting_for_key = false
					__keybind_label.Text = __current_keybind and __current_keybind.Name or ''

					__create_tween(__keybind_icon, {ImageTransparency = __current_keybind and 1 or 0}, 0.2)

					return
				end

				__waiting_for_key = true
				__keybind_label.Text = '...'

				__create_tween(__keybind_icon, {ImageTransparency = 1}, 0.2)

				local __connection
				__connection = UserInputService.InputBegan:Connect(function(__input, __process)
					if __process then
						return
					end

					if __input.UserInputType ~= Enum.UserInputType.Keyboard then
						return
					end

					__waiting_for_key = false
					__current_keybind = __input.KeyCode
					__keybind_label.Text = __input.KeyCode.Name
					__keybind_icon.ImageTransparency = 1

					__connection:Disconnect()
				end)
			end)

			UserInputService.InputBegan:Connect(function(__input, __process)
				if __process or __waiting_for_key then
					return
				end

				if __current_keybind and __input.KeyCode == __current_keybind then
					__toggle_module(not __toggled)
				end
			end)

			__button.MouseButton1Click:Connect(function()
				__toggle_module(not __toggled)
			end)

			__toggle_button.MouseButton1Click:Connect(function()
				__toggle_module(not __toggled)
			end)

			if type(__index.description) == 'string' and __index.description ~= '' then
				local __text_service : TextService = game:GetService('TextService')
				local __description_text : string = __index.description

				local __description_label : TextLabel = Instance.new('TextLabel')
				__description_label.Name = 'Description'
				__description_label.Size = UDim2.new(1, -30, 0, 0)
				__description_label.Position = UDim2.new(0, 15, 0, 36)
				__description_label.BackgroundTransparency = 1
				__description_label.Text = __description_text
				__description_label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__description_label.TextSize = 12
				__description_label.Font = Enum.Font.Gotham
				__description_label.TextWrapped = true
				__description_label.TextXAlignment = Enum.TextXAlignment.Left
				__description_label.TextYAlignment = Enum.TextYAlignment.Top
				__description_label.ZIndex = 4
				__description_label.Parent = __module_frame

				local function __update_description()
					local __scale : number = 1
					local __main_frame : Instance? = __module_frame:FindFirstAncestor('Main')
					local __ui_scale : UIScale? = __main_frame and __main_frame:FindFirstChildOfClass('UIScale')

					if __ui_scale and __ui_scale.Scale > 0 then
						__scale = __ui_scale.Scale
					end

					local __width : number = __module_frame.AbsoluteSize.X / __scale

					if __width <= 0 then
						__width = (self.__library.__window.width or 450) - 190
					end

					local __bounds : Vector2 = __text_service:GetTextSize(__description_text, 12, Enum.Font.Gotham, Vector2.new(math.max(__width - 30, 40), 10000))
					local __height : number = math.ceil(__bounds.Y)
					local __extra : number = __height + 2

					if __extra == __header_extra then
						return
					end

					__header_extra = __extra
					__description_label.Size = UDim2.new(1, -30, 0, __height)
					__module_separator.Position = UDim2.new(0, 10, 0, 40 + __header_extra)
					__module_container.Position = UDim2.new(0, 0, 0, 45 + __header_extra)
					__module_frame:SetAttribute('DescriptionExtra', __header_extra)

					if __toggled and #__module.__elements > 0 then
						__update_module_height()
					else
						__module_frame.Size = UDim2.new(1, 2, 0, 40 + __header_extra)
					end
				end

				__module_frame:GetPropertyChangedSignal('AbsoluteSize'):Connect(__update_description)

				__update_description()
			end

			function __module:create_checkbox(__index : { title: string, default: boolean?, callback: (state: boolean) -> () })
				local __item_default : boolean = __index.default or false
				local __item_callback : (state: boolean) -> () = __index.callback or (function() end)

				local __item_toggled : boolean = __item_default

				local __item_frame : Frame = Instance.new('Frame')
				__item_frame.Size = UDim2.new(1, 0, 0, 35)
				__item_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__item_frame.BackgroundTransparency = 0.2
				__item_frame.BorderSizePixel = 0
				__item_frame.ZIndex = 4
				__item_frame.Parent = __module_container
				__create_round(__item_frame, 6)
				__create_outline(__item_frame)

				local __item_label : TextLabel = Instance.new('TextLabel')
				__item_label.Size = UDim2.new(1, -60, 1, 0)
				__item_label.Position = UDim2.new(0, 15, 0, 0)
				__item_label.BackgroundTransparency = 1
				__item_label.Text = __index.title
				__item_label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__item_label.TextSize = 13
				__item_label.Font = Enum.Font.Gotham
				__item_label.TextXAlignment = Enum.TextXAlignment.Left
				__item_label.ZIndex = 5
				__item_label.Parent = __item_frame

				local __item_check_frame : Frame = Instance.new('Frame')
				__item_check_frame.Size = UDim2.new(0, 20, 0, 20)
				__item_check_frame.Position = UDim2.new(1, -35, 0.5, -10)
				__item_check_frame.BackgroundColor3 = __item_toggled and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(25, 25, 25)
				__item_check_frame.BorderSizePixel = 0
				__item_check_frame.ZIndex = 5
				__item_check_frame.Parent = __item_frame
				__create_round(__item_check_frame, 5)
				__create_outline(__item_check_frame)

				local __item_check_icon : ImageLabel = Instance.new('ImageLabel')
				__item_check_icon.Size = UDim2.new(0, 14, 0, 14)
				__item_check_icon.Position = UDim2.new(0.5, -7, 0.5, -7)
				__item_check_icon.BackgroundTransparency = 1
				__item_check_icon.Image = 'rbxassetid://10709790644'
				__item_check_icon.ImageColor3 = Color3.fromRGB(0, 0, 0)
				__item_check_icon.ImageTransparency = __item_toggled and 0.2 or 1
				__item_check_icon.ZIndex = 6
				__item_check_icon.Parent = __item_check_frame

				local __item_button : TextButton = Instance.new('TextButton')
				__item_button.Size = UDim2.new(1, 0, 1, 0)
				__item_button.BackgroundTransparency = 1
				__item_button.Text = ''
				__item_button.ZIndex = 6
				__item_button.Parent = __item_frame

local function __set_item_toggled(__state : boolean)
if type(__state) ~= 'boolean' then
return
end
__item_toggled = __state
__create_tween(__item_check_frame, {BackgroundColor3 = __item_toggled and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(25, 25, 25)}, 0.3)
__create_tween(__item_check_icon, {ImageTransparency = __item_toggled and 0.2 or 1}, 0.3)
__item_callback(__item_toggled)
end

__item_button.MouseButton1Click:Connect(function()
__set_item_toggled(not __item_toggled)
				end)

self.__library:_register_config_item(self.__config_path, 'checkbox', __index.title or 'Checkbox', function()
return __item_toggled
end, function(__value)
__set_item_toggled(__value)
end)

				table.insert(__module.__elements, __item_frame)

				if __toggled then
					__update_module_height()
				end
			end

			function __module:create_divider(__text : string?)
				local __item_frame : Frame = Instance.new('Frame')
				__item_frame.Name = 'DividerItem'
				__item_frame.Size = UDim2.new(1, 9, 0, 22)
				__item_frame.BackgroundTransparency = 1
				__item_frame.BorderSizePixel = 0
				__item_frame.ZIndex = 4
				__item_frame.Parent = __module_container

				local __divider_label : TextLabel = Instance.new('TextLabel')
				__divider_label.Size = UDim2.new(1, -20, 1, 0)
				__divider_label.Position = UDim2.new(0, 5, 0, 0)
				__divider_label.BackgroundTransparency = 1
				__divider_label.Text = __text or ''
				__divider_label.TextColor3 = Color3.fromRGB(50, 50, 50)
				__divider_label.TextSize = 13
				__divider_label.Font = Enum.Font.GothamBold
				__divider_label.TextXAlignment = Enum.TextXAlignment.Left
				__divider_label.ZIndex = 5
				__divider_label.Parent = __item_frame

				table.insert(__module.__elements, __item_frame)

				if __toggled then
					__update_module_height()
				end
			end

			function __module:create_textbox(__index : { title: string, placeholder: string?, callback: (text: string) -> () }) : { Set: (self: any, text: string) -> () }
				local __item_callback : (text: string) -> () = __index.callback or (function() end)

				local __item_frame : Frame = Instance.new('Frame')
				__item_frame.Name = 'TextboxItem'
				__item_frame.Size = __allow_resize and UDim2.new(1, 0, 0, 58) or UDim2.new(1, 0, 0, 40)
				__item_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__item_frame.BackgroundTransparency = 0.2
				__item_frame.BorderSizePixel = 0
				__item_frame.ClipsDescendants = __allow_resize
				__item_frame.ZIndex = 4
				__item_frame.Parent = __module_container
				__create_round(__item_frame, 6)
				__create_outline(__item_frame)

				local __label : TextLabel = Instance.new('TextLabel')
				__label.Size = __allow_resize and UDim2.new(1, -20, 0, 16) or UDim2.new(0, 100, 1, 0)
				__label.Position = __allow_resize and UDim2.new(0, 10, 0, 2) or UDim2.new(0, 15, 0, 0)
				__label.BackgroundTransparency = 1
				__label.Text = __index.title
				__label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__label.TextSize = __allow_resize and 12 or 14
				__label.Font = Enum.Font.Gotham
				__label.TextXAlignment = Enum.TextXAlignment.Left
				__label.ZIndex = 5
				__label.Parent = __item_frame

				local __input_container : Frame = Instance.new('Frame')
				__input_container.Size = __allow_resize and UDim2.new(1, -20, 0, 28) or UDim2.new(0, 200, 0, 28)
				__input_container.Position = __allow_resize and UDim2.new(0, 10, 0, 25) or UDim2.new(1, -210, 0.5, -14)
				__input_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__input_container.BackgroundTransparency = 0.4
				__input_container.BorderSizePixel = 0
				__input_container.ZIndex = 4
				__input_container.Parent = __item_frame
				__create_round(__input_container, 6)
				__create_outline(__input_container)

				local __icon_container : Frame = Instance.new('Frame')
				__icon_container.Size = UDim2.new(0, 28, 1, 0)
				__icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__icon_container.BackgroundTransparency = 0.6
				__icon_container.BorderSizePixel = 0
				__icon_container.ZIndex = 4
				__icon_container.Parent = __input_container
				__create_round(__icon_container, 6)

				local __input_divider : Frame = Instance.new('Frame')
				__input_divider.Size = UDim2.new(0, 1, 0.6, 0)
				__input_divider.Position = UDim2.new(0, 28, 0.2, 0)
				__input_divider.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
				__input_divider.BorderSizePixel = 0
				__input_divider.ZIndex = 5
				__input_divider.Parent = __input_container

				local __textbox_icon : ImageLabel = Instance.new('ImageLabel')
				__textbox_icon.Size = UDim2.new(0, 16, 0, 16)
				__textbox_icon.Position = UDim2.new(0.5, -8, 0.5, -8)
				__textbox_icon.BackgroundTransparency = 1
				__textbox_icon.Image = 'rbxassetid://10723433811'
				__textbox_icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
				__textbox_icon.ZIndex = 5
				__textbox_icon.Parent = __icon_container

				local __textbox : TextBox = Instance.new('TextBox')
				__textbox.Size = UDim2.new(1, -35, 1, 0)
				__textbox.Position = UDim2.new(0, 32, 0, 0)
				__textbox.BackgroundTransparency = 1
				__textbox.Text = ''
				__textbox.PlaceholderText = __index.placeholder or ''
				__textbox.TextColor3 = Color3.fromRGB(255, 255, 255)
				__textbox.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
				__textbox.TextSize = 13
				__textbox.Font = Enum.Font.Gotham
				__textbox.TextXAlignment = Enum.TextXAlignment.Left
				__textbox.ClearTextOnFocus = false
				__textbox.ZIndex = 5
				__textbox.Parent = __input_container

				__textbox.FocusLost:Connect(function(__enter_pressed)
					if not __enter_pressed then
						return
					end

					__item_callback(__textbox.Text)
				end)

				table.insert(__module.__elements, __item_frame)

				if __toggled then
					__update_module_height()
				end

self.__library:_register_config_item(self.__config_path, 'textbox', __index.title or 'Textbox', function()
return __textbox.Text
end, function(__value)
if type(__value) ~= 'string' then
return
end
__textbox.Text = __value
__item_callback(__value)
end)

				return {
					Set = function(__self, __new_text : string)
						__textbox.Text = __new_text
					end
				}
			end

			function __module:create_slider(__index : { title: string, minimum: number?, maximum: number?, default: number?, rounding: number?, callback: (value: number) -> () }) : { Set: (self: any, value: number) -> () }
				local __min : number = __index.minimum or 0
				local __max : number = __index.maximum or 100

				local __default : number = __index.default or __min
				local __rounding : number = __index.rounding or 0

				local __item_callback : (value: number) -> () = __index.callback or (function() end)

				local __value : number = __default
				local __dragging : boolean = false
local __active_input : InputObject? = nil
local __scrolling_was_enabled : boolean = true
local __scrolling_container : ScrollingFrame = __container

				local __item_frame : Frame = Instance.new('Frame')
				__item_frame.Name = 'SliderItem'
				__item_frame.Size = UDim2.new(1, 0, 0, 50)
				__item_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__item_frame.BackgroundTransparency = 0.2
				__item_frame.BorderSizePixel = 0
				__item_frame.ZIndex = 4
				__item_frame.Parent = __module_container
				__create_round(__item_frame, 8)
				__create_outline(__item_frame)

				local __label : TextLabel = Instance.new('TextLabel')
				__label.Size = UDim2.new(0.6, 0, 0, 20)
				__label.Position = UDim2.new(0, 15, 0, 8)
				__label.BackgroundTransparency = 1
				__label.Text = __index.title
				__label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__label.TextSize = 14
				__label.Font = Enum.Font.Gotham
				__label.TextXAlignment = Enum.TextXAlignment.Left
				__label.ZIndex = 5
				__label.Parent = __item_frame

				local __value_label : TextLabel = Instance.new('TextLabel')
				__value_label.Size = UDim2.new(0.3, 0, 0, 20)
				__value_label.Position = UDim2.new(0.7, -15, 0, 8)
				__value_label.BackgroundTransparency = 1
				__value_label.Text = tostring(__value)
				__value_label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__value_label.TextSize = 11
				__value_label.Font = Enum.Font.GothamMedium
				__value_label.TextXAlignment = Enum.TextXAlignment.Right
				__value_label.ZIndex = 5
				__value_label.Parent = __item_frame

				local __slider_track_bg : Frame = Instance.new('Frame')
				__slider_track_bg.Size = UDim2.new(1, -30, 0, 4)
				__slider_track_bg.Position = UDim2.new(0, 15, 1, -18)
				__slider_track_bg.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
				__slider_track_bg.BorderSizePixel = 0
				__slider_track_bg.ZIndex = 4
				__slider_track_bg.Parent = __item_frame
				__create_round(__slider_track_bg, 2)

				local __slider_hitbox : Frame = Instance.new('Frame')
__slider_hitbox.Name = 'SliderHitbox'
__slider_hitbox.Size = UDim2.new(0, 26, 0, 26)
__slider_hitbox.AnchorPoint = Vector2.new(0.5, 0.5)
__slider_hitbox.Position = UDim2.new(0, 0, 0.5, 0)
__slider_hitbox.BackgroundTransparency = 1
__slider_hitbox.Active = true
__slider_hitbox.ZIndex = 8
__slider_hitbox.Parent = __slider_track_bg

				local __slider_track : Frame = Instance.new('Frame')
				__slider_track.Size = UDim2.new(0, 0, 1, 0)
				__slider_track.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				__slider_track.BorderSizePixel = 0
				__slider_track.ZIndex = 5
				__slider_track.Parent = __slider_track_bg
				__create_round(__slider_track, 2)

				local __slider_ball : Frame = Instance.new('Frame')
				__slider_ball.Size = UDim2.new(0, 10, 0, 10)
				__slider_ball.Position = UDim2.new(1, -5, 0.5, -5)
				__slider_ball.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				__slider_ball.BorderSizePixel = 0
				__slider_ball.ZIndex = 6
				__slider_ball.Parent = __slider_track
				__create_round(__slider_ball, 5)
				__create_outline(__slider_ball)

				local function __update_slider(__input : InputObject)
                    local __position : number = math.clamp(
                        (__input.Position.X - __slider_track_bg.AbsolutePosition.X)
                            / math.max(__slider_track_bg.AbsoluteSize.X, 1),
                        0,
                        1
                    )

                    __value = math.floor(__min + (__max - __min) * __position)

                    if __rounding > 0 then
                        __value = math.floor(__value / __rounding) * __rounding
                    end

                    __value = math.clamp(__value, __min, __max)

                    local __display_position : number = 0
                    if __max ~= __min then
                        __display_position = (__value - __min) / (__max - __min)
                    end

                    __value_label.Text = tostring(__value)
                    __slider_track.Size = UDim2.new(__display_position, 0, 1, 0)
                    __slider_hitbox.Position = UDim2.new(__display_position, 0, 0.5, 0)

                    __item_callback(__value)
                end

                local function __set_value(__new_value : number)
                    __value = math.clamp(__new_value, __min, __max)

                    if __rounding > 0 then
                        __value = math.floor(__value / __rounding) * __rounding
                    end

                    local __display_position : number = 0
                    if __max ~= __min then
                        __display_position = (__value - __min) / (__max - __min)
                    end

                    __value_label.Text = tostring(__value)
                    __slider_track.Size = UDim2.new(__display_position, 0, 1, 0)
                    __slider_hitbox.Position = UDim2.new(__display_position, 0, 0.5, 0)

                    __item_callback(__value)
                end

				__set_value(__default)

				__slider_hitbox.InputBegan:Connect(function(__input)
					if __input.UserInputType ~= Enum.UserInputType.MouseButton1 and __input.UserInputType ~= Enum.UserInputType.Touch then
						return
					end

if __active_slider_hitbox ~= nil then
return
end

__active_slider_hitbox = __slider_hitbox
__active_input = __input
					__dragging = true
__scrolling_was_enabled = __scrolling_container.ScrollingEnabled
__scrolling_container.ScrollingEnabled = false

					__create_tween(__slider_ball, {Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(1, -6, 0.5, -6)}, 0.2)
					__update_slider(__input)
				end)

				UserInputService.InputChanged:Connect(function(__input)
if __active_slider_hitbox ~= __slider_hitbox or not __dragging or not __active_input then
						return
					end

if __active_input.UserInputType == Enum.UserInputType.Touch then
if __input ~= __active_input then
return
end
elseif __input.UserInputType ~= Enum.UserInputType.MouseMovement then
return
end

					__update_slider(__input)
				end)

UserInputService.InputEnded:Connect(function(__input)
if __active_slider_hitbox ~= __slider_hitbox or not __active_input then
return
end

local __same_input : boolean = __input == __active_input
local __mouse_released : boolean = __active_input.UserInputType == Enum.UserInputType.MouseButton1
    and __input.UserInputType == Enum.UserInputType.MouseButton1

if __same_input or __mouse_released then
__dragging = false
__active_input = nil
__active_slider_hitbox = nil
__scrolling_container.ScrollingEnabled = __scrolling_was_enabled

__create_tween(__slider_ball, {Size = UDim2.new(0, 10, 0, 10), Position = UDim2.new(1, -5, 0.5, -5)}, 0.2)
end
end)

				table.insert(__module.__elements, __item_frame)

				if __toggled then
					__update_module_height()
				end

self.__library:_register_config_item(self.__config_path, 'slider', __index.title or 'Slider', function()
return __value
end, __set_value)

				return {
					Set = function(__self, __new_value : number)
						__set_value(__new_value)
					end
				}
			end

			function __module:create_button(__index : { title: string, callback: () -> () })
				local __item_callback : () -> () = __index.callback or (function() end)

				local __item_frame : Frame = Instance.new('Frame')
				__item_frame.Name = 'ButtonItem'
				__item_frame.Size = UDim2.new(1, 0, 0, 35)
				__item_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__item_frame.BackgroundTransparency = 0.2
				__item_frame.BorderSizePixel = 0
				__item_frame.ZIndex = 4
				__item_frame.Parent = __module_container
				__create_round(__item_frame, 6)
				__create_outline(__item_frame)

				local __icon : ImageLabel = Instance.new('ImageLabel')
				__icon.Size = UDim2.new(0, 18, 0, 18)
				__icon.Position = UDim2.new(1, -35, 0.5, -9)
				__icon.BackgroundTransparency = 1
				__icon.Image = 'rbxassetid://93530051461054'
				__icon.ImageColor3 = Color3.fromRGB(255, 255, 255)
				__icon.ZIndex = 5
				__icon.Parent = __item_frame

				local __label : TextLabel = Instance.new('TextLabel')
				__label.Size = UDim2.new(1, -60, 1, 0)
				__label.Position = UDim2.new(0, 15, 0, 0)
				__label.BackgroundTransparency = 1
				__label.Text = __index.title
				__label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__label.TextSize = 13
				__label.Font = Enum.Font.Gotham
				__label.TextXAlignment = Enum.TextXAlignment.Left
				__label.ZIndex = 5
				__label.Parent = __item_frame

				local __button : TextButton = Instance.new('TextButton')
				__button.Size = UDim2.new(1, 0, 1, 0)
				__button.BackgroundTransparency = 1
				__button.Text = ''
				__button.ZIndex = 6
				__button.Parent = __item_frame

				__button.MouseButton1Click:Connect(function()
					__create_tween(__item_frame, {BackgroundColor3 = Color3.fromRGB(15, 15, 15)}, 0.1)

					task.delay(0.12, function()
						__create_tween(__item_frame, {BackgroundColor3 = Color3.fromRGB(8, 8, 8)}, 0.2)
					end)

					__item_callback()
				end)

				table.insert(__module.__elements, __item_frame)

				if __toggled then
					__update_module_height()
				end
			end

			function __module:create_dropdown(__index : { title: string, options: { string }, default: string | { string }?, multi_selection: boolean?, callback: (value: string | { string }) -> () }) : { Set: (self: any, value: string | { string }) -> () }
				local __options_list : { string } = __index.options or {}

				local __default_value : string | { string } = __index.default or '--'
				local __multi_selection : boolean = __index.multi_selection or false

				local __item_callback : (value: string | { string }) -> () = __index.callback or (function() end)

				local __selected : string | { string } = {}

				if not __multi_selection then
					__selected = (__default_value ~= '--' and __default_value :: string) or __options_list[1]
				else
					__selected = (type(__default_value) == 'table' and __default_value :: { string }) or {}
				end

				local __opened : boolean = false
				local __is_animating : boolean = false

				local __item_frame : Frame = Instance.new('Frame')
				__item_frame.Name = 'DropdownItem'
__item_frame.Size = __allow_resize and UDim2.new(1, 0, 0, 58) or UDim2.new(1, 0, 0, 35)
				__item_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__item_frame.BackgroundTransparency = 0.2
				__item_frame.BorderSizePixel = 0
				__item_frame.ClipsDescendants = false
				__item_frame.ZIndex = 4
				__item_frame.Parent = __module_container
				__create_round(__item_frame, 6)
				__create_outline(__item_frame)

				local __item_label : TextLabel = Instance.new('TextLabel')
__item_label.Size = __allow_resize and UDim2.new(1, -20, 0, 16) or UDim2.new(0.5, 0, 1, 0)
__item_label.Position = __allow_resize and UDim2.new(0, 10, 0, 2) or UDim2.new(0, 15, 0, 0)
				__item_label.BackgroundTransparency = 1
				__item_label.Text = __index.title
				__item_label.TextColor3 = Color3.fromRGB(120, 120, 120)
				__item_label.TextSize = __allow_resize and 12 or 13
				__item_label.Font = Enum.Font.Gotham
				__item_label.TextXAlignment = Enum.TextXAlignment.Left
				__item_label.ZIndex = 5
				__item_label.Parent = __item_frame

				local __dropdown_container : Frame = Instance.new('Frame')
__dropdown_container.Size = __allow_resize and UDim2.new(1, -20, 0, 24) or UDim2.new(0, 135, 0, 24)
__dropdown_container.Position = __allow_resize and UDim2.new(0, 10, 0, 25) or UDim2.new(1, -145, 0.5, -12)
				__dropdown_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__dropdown_container.BackgroundTransparency = 0
				__dropdown_container.BorderSizePixel = 0
				__dropdown_container.ClipsDescendants = true
				__dropdown_container.ZIndex = 15
				__dropdown_container.Parent = __item_frame
				__create_round(__dropdown_container, 6)
				__create_outline(__dropdown_container)

				local function __get_display_text() : string
					if __multi_selection then
						if #(__selected :: { string }) == 0 then
							return '--'
						end

						return table.concat(__selected :: { string }, ', ')
					else
						return __selected :: string
					end
				end

				local __icon_container : Frame = Instance.new('Frame')
				__icon_container.Size = UDim2.new(0, 24, 0, 24)
				__icon_container.Position = UDim2.new(1, -24, 0, 0)
				__icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__icon_container.BackgroundTransparency = 0.6
				__icon_container.BorderSizePixel = 0
				__icon_container.ZIndex = 16
				__icon_container.Parent = __dropdown_container
				__create_round(__icon_container, 6)

				local __arrow : ImageLabel = Instance.new('ImageLabel')
				__arrow.Size = UDim2.new(0, 12, 0, 12)
				__arrow.Position = UDim2.new(0.5, -6, 0.5, -6)
				__arrow.BackgroundTransparency = 1
				__arrow.Image = 'rbxassetid://10709790948'
				__arrow.ImageColor3 = Color3.fromRGB(120, 120, 120)
				__arrow.Rotation = 0
				__arrow.ZIndex = 17
				__arrow.Parent = __icon_container

				local __input_divider : Frame = Instance.new('Frame')
				__input_divider.Size = UDim2.new(0, 1, 0, 14)
				__input_divider.Position = UDim2.new(1, -25, 0, 5)
				__input_divider.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
				__input_divider.BorderSizePixel = 0
				__input_divider.ZIndex = 17
				__input_divider.Parent = __dropdown_container

				local __selected_label : TextLabel = Instance.new('TextLabel')
				__selected_label.Size = UDim2.new(1, -30, 0, 24)
				__selected_label.Position = UDim2.new(0, 8, 0, 0)
				__selected_label.BackgroundTransparency = 1
				__selected_label.Text = __get_display_text()
				__selected_label.TextColor3 = Color3.fromRGB(255, 255, 255)
				__selected_label.TextSize = 11
				__selected_label.Font = Enum.Font.Gotham
				__selected_label.TextXAlignment = Enum.TextXAlignment.Left
				__selected_label.TextTruncate = Enum.TextTruncate.None
				__selected_label.ClipsDescendants = true
				__selected_label.ZIndex = 16
				__selected_label.Parent = __dropdown_container

				local __fade_gradient : UIGradient = Instance.new('UIGradient')
				__fade_gradient.Color = ColorSequence.new{
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255))
				}
				__fade_gradient.Transparency = NumberSequence.new{
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.75, 0.4),
					NumberSequenceKeypoint.new(0.85, 0.7),
					NumberSequenceKeypoint.new(0.95, 0.9),
					NumberSequenceKeypoint.new(1, 1)
				}
				__fade_gradient.Parent = __selected_label

				local __dropdown_search_container : Frame = Instance.new('Frame')
				__dropdown_search_container.Size = UDim2.new(1, -10, 0, 26)
				__dropdown_search_container.Position = UDim2.new(0, 5, 0, 26)
				__dropdown_search_container.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
				__dropdown_search_container.BorderSizePixel = 0
				__dropdown_search_container.Visible = false
				__dropdown_search_container.ZIndex = 17
				__dropdown_search_container.Parent = __dropdown_container
				__create_round(__dropdown_search_container, 5)

				local __dropdown_search_icon_container : Frame = Instance.new('Frame')
				__dropdown_search_icon_container.Size = UDim2.new(0, 26, 1, 0)
				__dropdown_search_icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
				__dropdown_search_icon_container.BackgroundTransparency = 0.5
				__dropdown_search_icon_container.BorderSizePixel = 0
				__dropdown_search_icon_container.ZIndex = 17
				__dropdown_search_icon_container.Parent = __dropdown_search_container
				__create_round(__dropdown_search_icon_container, 5)

				local __dropdown_search_divider : Frame = Instance.new('Frame')
				__dropdown_search_divider.Size = UDim2.new(0, 1, 0.6, 0)
				__dropdown_search_divider.Position = UDim2.new(0, 26, 0.2, 0)
				__dropdown_search_divider.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
				__dropdown_search_divider.BorderSizePixel = 0
				__dropdown_search_divider.ZIndex = 18
				__dropdown_search_divider.Parent = __dropdown_search_container

				local __dropdown_search_icon : ImageLabel = Instance.new('ImageLabel')
				__dropdown_search_icon.Size = UDim2.new(0, 12, 0, 12)
				__dropdown_search_icon.Position = UDim2.new(0.5, -6, 0.5, -6)
				__dropdown_search_icon.BackgroundTransparency = 1
				__dropdown_search_icon.Image = 'rbxassetid://10734943674'
				__dropdown_search_icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
				__dropdown_search_icon.ZIndex = 18
				__dropdown_search_icon.Parent = __dropdown_search_icon_container

				local __dropdown_search : TextBox = Instance.new('TextBox')
				__dropdown_search.Size = UDim2.new(1, -30, 1, 0)
				__dropdown_search.Position = UDim2.new(0, 29, 0, 0)
				__dropdown_search.BackgroundTransparency = 1
				__dropdown_search.Text = ''
				__dropdown_search.PlaceholderText = 'Search'
				__dropdown_search.TextColor3 = Color3.fromRGB(255, 255, 255)
				__dropdown_search.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
				__dropdown_search.TextSize = 10
				__dropdown_search.Font = Enum.Font.Gotham
				__dropdown_search.TextXAlignment = Enum.TextXAlignment.Left
				__dropdown_search.ClearTextOnFocus = false
				__dropdown_search.ZIndex = 18
				__dropdown_search.Parent = __dropdown_search_container

				


local __options_container : ScrollingFrame = Instance.new('ScrollingFrame')
__options_container.Name = 'DropdownOptions'
__options_container.Size = UDim2.new(1, 0, 0, 0)
__options_container.Position = UDim2.new(0, 0, 0, 58)
__options_container.BackgroundTransparency = 1
__options_container.BorderSizePixel = 0
__options_container.ScrollBarThickness = 4
__options_container.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 100)
__options_container.ScrollingDirection = Enum.ScrollingDirection.Y
__options_container.ScrollingEnabled = true
__options_container.Active = true
__options_container.ElasticBehavior = Enum.ElasticBehavior.Never
__options_container.AutomaticCanvasSize = Enum.AutomaticSize.Y
__options_container.CanvasSize = UDim2.new(0, 0, 0, 0)
__options_container.ClipsDescendants = true
__options_container.ZIndex = 17
__options_container.Parent = __dropdown_container


 
				local __options_padding : UIPadding = Instance.new('UIPadding')
				__options_padding.PaddingLeft = UDim.new(0, 5)
				__options_padding.PaddingRight = UDim.new(0, 5)
				__options_padding.Parent = __options_container

				local __options_layout : UIListLayout = Instance.new('UIListLayout')
				__options_layout.SortOrder = Enum.SortOrder.LayoutOrder
				__options_layout.Padding = UDim.new(0, 2)
				__options_layout.Parent = __options_container

				__options_layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
					__options_container.CanvasSize = UDim2.new(0, 0, 0, __options_layout.AbsoluteContentSize.Y)
				end)

				local function __close_dropdown(__instant : boolean)
					if not __opened then
						return
					end

					__opened = false
					__is_animating = false

					__dropdown_search_container.Visible = false
					__options_container.Size = UDim2.new(1, 0, 0, 0)
					__dropdown_search.Text = ''

					if __instant then
						__arrow.Rotation = 0
						__item_frame.ZIndex = 4
						__dropdown_container.ZIndex = 15
						__dropdown_container.ClipsDescendants = true
						__item_label.ZIndex = 5
						__selected_label.ZIndex = 16
						__icon_container.ZIndex = 16
						__arrow.ZIndex = 17
						__input_divider.ZIndex = 17
						__dropdown_container.Parent = __item_frame
__dropdown_container.Size = __allow_resize and UDim2.new(1, -20, 0, 24) or UDim2.new(0, 135, 0, 24)
__dropdown_container.Position = __allow_resize and UDim2.new(0, 10, 0, 25) or UDim2.new(1, -145, 0.5, -12)
					else
						__is_animating = true

						__create_tween(__dropdown_container, {Size = UDim2.new(0, 135, 0, 24)}, 0.3)
						__create_tween(__arrow, {Rotation = 0}, 0.3)

						task.wait(0.3)

						__item_frame.ZIndex = 4
						__dropdown_container.ZIndex = 15
						__dropdown_container.ClipsDescendants = true
						__item_label.ZIndex = 5
						__selected_label.ZIndex = 16
						__icon_container.ZIndex = 16
						__arrow.ZIndex = 17
						__input_divider.ZIndex = 17
						__dropdown_container.Parent = __item_frame
__dropdown_container.Size = __allow_resize and UDim2.new(1, -20, 0, 24) or UDim2.new(0, 135, 0, 24)
__dropdown_container.Position = __allow_resize and UDim2.new(0, 10, 0, 25) or UDim2.new(1, -145, 0.5, -12)

						__is_animating = false
					end
				end

				__container:GetPropertyChangedSignal('Visible'):Connect(function()
					if not __container.Visible and __opened then
						__close_dropdown(true)
					end
				end)

				

				__module_container:GetPropertyChangedSignal('Visible'):Connect(function()
					if not __module_container.Visible and __opened then
						__close_dropdown(true)
					end
				end)

				local function __create_option(__option : string)
					local __is_selected : boolean = false

					if __multi_selection then
						__is_selected = table.find(__selected :: { string }, __option) ~= nil
					else
						__is_selected = __selected == __option
					end

					local __option_button : TextButton = Instance.new('TextButton')
					__option_button.Size = UDim2.new(1, 0, 0, 35)
					__option_button.BackgroundColor3 = __is_selected and Color3.fromRGB(20, 20, 20) or Color3.fromRGB(8, 8, 8)
					__option_button.BackgroundTransparency = 0.2
					__option_button.BorderSizePixel = 0
					__option_button.Text = ''
					__option_button.AutoButtonColor = false
					__option_button.ZIndex = 18
					__option_button.Parent = __options_container
					__create_round(__option_button, 5)

					local __option_highlight : Frame = Instance.new('Frame')
					__option_highlight.Size = UDim2.new(0, 2, 0.6, 0)
					__option_highlight.Position = UDim2.new(0, 1, 0.2, 0)
					__option_highlight.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					__option_highlight.BackgroundTransparency = __is_selected and 0.1 or 1
					__option_highlight.BorderSizePixel = 0
					__option_highlight.ZIndex = 19
					__option_highlight.Parent = __option_button
					__create_round(__option_highlight, 1)

					local __option_label : TextLabel = Instance.new('TextLabel')
					__option_label.Size = UDim2.new(1, -10, 1, 0)
					__option_label.Position = UDim2.new(0, 8, 0, 0)
					__option_label.BackgroundTransparency = 1
					__option_label.Text = __option
					__option_label.TextColor3 = __is_selected and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(120, 120, 120)
					__option_label.TextSize = 13
					__option_label.Font = Enum.Font.GothamMedium
					__option_label.TextXAlignment = Enum.TextXAlignment.Left
					__option_label.ZIndex = 19
					__option_label.Parent = __option_button

					local __option_highlight_effect : Frame = Instance.new('Frame')
					__option_highlight_effect.Size = UDim2.new(1, 0, 1, 0)
					__option_highlight_effect.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
					__option_highlight_effect.BackgroundTransparency = 1
					__option_highlight_effect.BorderSizePixel = 0
					__option_highlight_effect.ZIndex = 17
					__option_highlight_effect.Parent = __option_button
					__create_round(__option_highlight_effect, 5)

					__option_button.MouseButton1Click:Connect(function()
						__option_highlight_effect.BackgroundTransparency = 1

						__create_tween(__option_highlight_effect, {BackgroundTransparency = 0.92}, 0.3)

						task.delay(0.3, function()
							__create_tween(__option_highlight_effect, {BackgroundTransparency = 1}, 0.3)
						end)

						if __multi_selection then
							local __idx = table.find(__selected :: { string }, __option)

							if __idx then
								table.remove(__selected :: { string }, __idx)

								__is_selected = false

								__create_tween(__option_button, {BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2}, 0.2)
								__create_tween(__option_label, {TextColor3 = Color3.fromRGB(120, 120, 120)}, 0.2)
								__create_tween(__option_highlight, {BackgroundTransparency = 1}, 0.3)
							else
								table.insert(__selected :: { string }, __option)

								__is_selected = true

								__create_tween(__option_button, {BackgroundColor3 = Color3.fromRGB(20, 20, 20), BackgroundTransparency = 0.2}, 0.2)
								__create_tween(__option_label, {TextColor3 = Color3.fromRGB(255, 255, 255)}, 0.2)
								__create_tween(__option_highlight, {BackgroundTransparency = 0.1}, 0.3)
							end

							__selected_label.Text = __get_display_text()

							__item_callback(__selected)
						else
							for _, __child in pairs(__options_container:GetChildren()) do
								if not __child:IsA('TextButton') then
									continue
								end

								local __child_highlight = __child:FindFirstChildOfClass('Frame')
								local __child_label = __child:FindFirstChildOfClass('TextLabel')

								if __child ~= __option_button then
									__create_tween(__child, {BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2}, 0.2)

									if __child_label then
										__create_tween(__child_label, {TextColor3 = Color3.fromRGB(120, 120, 120)}, 0.2)
									end

									if __child_highlight then
										__create_tween(__child_highlight, {BackgroundTransparency = 1}, 0.3)
									end
								end
							end

							__selected = __option
							__is_selected = true
							__selected_label.Text = __option

							__create_tween(__option_button, {BackgroundColor3 = Color3.fromRGB(20, 20, 20), BackgroundTransparency = 0.2}, 0.2)
							__create_tween(__option_label, {TextColor3 = Color3.fromRGB(255, 255, 255)}, 0.2)
							__create_tween(__option_highlight, {BackgroundTransparency = 0.1}, 0.3)

							__item_callback(__option)
						end
					end)

					return __option_button
				end

				for _, __option in ipairs(__options_list) do
					__create_option(__option)
				end

				__dropdown_search:GetPropertyChangedSignal('Text'):Connect(function()
					local __search_text : string = __dropdown_search.Text:lower()

					for _, __child in pairs(__options_container:GetChildren()) do
						if not __child:IsA('TextButton') then
							continue
						end

						local __label_child = __child:FindFirstChildOfClass('TextLabel')

						if __label_child then
							if __search_text == '' then
								__child.Visible = true
							else
								__child.Visible = __label_child.Text:lower():find(__search_text) ~= nil
							end
						end
					end
				end)

				local __dropdown_button : TextButton = Instance.new('TextButton')
				__dropdown_button.Size = UDim2.new(1, 0, 1, 0)
				__dropdown_button.BackgroundTransparency = 1
				__dropdown_button.Text = ''
				__dropdown_button.ZIndex = 16
				__dropdown_button.Parent = __dropdown_container

				__dropdown_button.MouseButton1Click:Connect(function()
					if __is_animating then
						return
					end

					if __opened then
						__close_dropdown(false)

						return
					end

					__is_animating = true
					__opened = true

					local __absolute_position = __dropdown_container.AbsolutePosition
					local __main_absolute_position = __main.AbsolutePosition

					__dropdown_container.Parent = __main
					__dropdown_container.Position = UDim2.new(0, __absolute_position.X - __main_absolute_position.X, 0, __absolute_position.Y - __main_absolute_position.Y)
					__dropdown_container.Size = UDim2.new(0, 135, 0, 24)

					__item_frame.ZIndex = 20
					__dropdown_container.ZIndex = 21
					__dropdown_container.ClipsDescendants = false
					__item_label.ZIndex = 22
					__selected_label.ZIndex = 23
					__icon_container.ZIndex = 23
					__arrow.ZIndex = 24
					__input_divider.ZIndex = 24

					local __actual_height : number = math.min(__options_layout.AbsoluteContentSize.Y, 148)

					__dropdown_search_container.Visible = true
					__options_container.Size = UDim2.new(1, 0, 0, __actual_height)

					for __i, __child in pairs(__options_container:GetChildren()) do
						if not __child:IsA('TextButton') then
							continue
						end

						__child.BackgroundTransparency = 1

						local __label_child = __child:FindFirstChildOfClass('TextLabel')

						if __label_child then
							__label_child.TextTransparency = 1
						end

						task.delay(0.1 + (__i * 0.001), function()
							__create_tween(__child, {BackgroundTransparency = 0.2}, 0.2)

							if __label_child then
								__create_tween(__label_child, {TextTransparency = 0}, 0.2)
							end
						end)
					end

					__create_tween(__dropdown_container, {Size = UDim2.new(0, 135, 0, 54 + __actual_height + 6)}, 0.3)
					__create_tween(__arrow, {Rotation = 180}, 0.3)

					task.wait(0.3)

					__is_animating = false
				end)

				table.insert(__module.__elements, __item_frame)

				if __toggled then
					__update_module_height()
				end

				task.spawn(function()
					while __item_frame and __item_frame.Parent do
						task.wait()

						if __module.__library.__minimized and __opened then
							__close_dropdown(true)
						end
					end
				end)

self.__library:_register_config_item(self.__config_path, 'dropdown', __index.title or 'Dropdown', function()
return __selected
end, function(__value)
if __multi_selection then
if type(__value) ~= 'table' then
return
end
local __valid_selection : { string } = {}
for _, __option in ipairs(__value) do
if type(__option) == 'string' and table.find(__options_list, __option) then
table.insert(__valid_selection, __option)
end
end
__selected = __valid_selection
else
if type(__value) ~= 'string' or not table.find(__options_list, __value) then
return
end
__selected = __value
end
__selected_label.Text = __get_display_text()
__item_callback(__selected)
end)

				return {
					Set = function(__self, __option : string | { string })
						if __multi_selection then
							__selected = (type(__option) == 'table' and __option :: { string }) or {}
						else
							__selected = __option :: string
						end

						__selected_label.Text = __get_display_text()
						__item_callback(__selected)
					end
				}
			end

			for _, __method_name in ipairs({'create_checkbox', 'create_textbox', 'create_slider', 'create_button', 'create_dropdown'}) do
				local __original_method = __module[__method_name]

				if __original_method then
					__module[__method_name] = function(__self, __index, ...)
						local __count_before : number = #__module.__elements
						local __result = __original_method(__self, __index, ...)
						local __description : string? = type(__index) == 'table' and __index.description or nil

						if type(__description) == 'string' and __description ~= '' and #__module.__elements > __count_before then
							local __item_frame = __module.__elements[#__module.__elements]

							if __item_frame and __item_frame.Parent then
								__attach_description(__item_frame, __description, (self.__library.__window.width or 450) - 230, function()
									if __toggled then
										__update_module_height()
									end
								end)

								if __toggled then
									__update_module_height()
								end
							end
						end

						return __result
					end
				end
			end

			table.insert(self.__library.__all_elements, {name = __index.title, frame = __module_frame})

			return __module
		end

		function __tab:create_checkbox(__index : { title: string, default: boolean?, callback: (state: boolean) -> () })
			local __default : boolean = __index.default or false

			local __callback : (state: boolean) -> () = __index.callback or (function() end)
			local __toggled : boolean = __default

			local __checkbox_frame : Frame = Instance.new('Frame')
			__checkbox_frame.Name = 'Checkbox'
			__checkbox_frame.Size = UDim2.new(1, 2, 0, 40)
			__checkbox_frame.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__checkbox_frame.BackgroundTransparency = 0.3
			__checkbox_frame.BorderSizePixel = 0
			__checkbox_frame.ZIndex = 3
			__checkbox_frame.Parent = __container
			__create_round(__checkbox_frame, 8)
			__create_outline(__checkbox_frame)

			local __label : TextLabel = Instance.new('TextLabel')
			__label.Size = UDim2.new(1, -60, 1, 0)
			__label.Position = UDim2.new(0, 15, 0, 0)
			__label.BackgroundTransparency = 1
			__label.Text = __index.title
			__label.TextColor3 = Color3.fromRGB(255, 255, 255)
			__label.TextSize = 15
			__label.Font = Enum.Font.Gotham
			__label.TextXAlignment = Enum.TextXAlignment.Left
			__label.ZIndex = 4
			__label.Parent = __checkbox_frame

			local __check_frame : Frame = Instance.new('Frame')
			__check_frame.Size = UDim2.new(0, 24, 0, 24)
			__check_frame.Position = UDim2.new(1, -40, 0.5, -12)
			__check_frame.BackgroundColor3 = __toggled and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(25, 25, 25)
			__check_frame.BorderSizePixel = 0
			__check_frame.ZIndex = 4
			__check_frame.Parent = __checkbox_frame
			__create_round(__check_frame, 6)
			__create_outline(__check_frame)

			local __check_icon : ImageLabel = Instance.new('ImageLabel')
			__check_icon.Size = UDim2.new(0, 16, 0, 16)
			__check_icon.Position = UDim2.new(0.5, -8, 0.5, -8)
			__check_icon.BackgroundTransparency = 1
			__check_icon.Image = 'rbxassetid://10709790644'
			__check_icon.ImageColor3 = Color3.fromRGB(0, 0, 0)
			__check_icon.ImageTransparency = __toggled and 0.2 or 1
			__check_icon.ZIndex = 5
			__check_icon.Parent = __check_frame

			local __button : TextButton = Instance.new('TextButton')
			__button.Size = UDim2.new(1, 0, 1, 0)
			__button.BackgroundTransparency = 1
			__button.Text = ''
			__button.ZIndex = 5
			__button.Parent = __checkbox_frame

local function __set_checkbox_state(__state : boolean)
if type(__state) ~= 'boolean' then
return
end
__toggled = __state
				__create_tween(__check_frame, {BackgroundColor3 = __toggled and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(25, 25, 25)}, 0.3)
				__create_tween(__check_icon, {ImageTransparency = __toggled and 0.2 or 1}, 0.3)
				__callback(__toggled)
end

__button.MouseButton1Click:Connect(function()
__set_checkbox_state(not __toggled)
			end)

self.__library:_register_config_item(self.__config_path, 'checkbox', __index.title or 'Checkbox', function()
return __toggled
end, function(__value)
__set_checkbox_state(__value)
end)

			table.insert(self.__library.__all_elements, {name = __index.title, frame = __checkbox_frame})
		end

		function __tab:create_dropdown(__index : { title: string, options: { string }, default: string | { string }?, multi_selection: boolean?, callback: (value: string | { string }) -> () }) : { Set: (self: any, value: string | { string }) -> () }
			local __options_list : { string } = __index.options or {}

			local __default_value : string | { string } = __index.default or '--'
			local __multi_selection : boolean = __index.multi_selection or false

			local __callback : (value: string | { string }) -> () = __index.callback or (function() end)

			local __selected : string | { string } = {}

			if not __multi_selection then
				__selected = (__default_value ~= '--' and __default_value :: string) or __options_list[1]
			else
				__selected = (type(__default_value) == 'table' and __default_value :: { string }) or {}
			end

			local __opened : boolean = false
			local __is_animating : boolean = false

			local __dropdown : Frame = Instance.new('Frame')
			__dropdown.Name = 'Dropdown'
__dropdown.Size = __allow_resize and UDim2.new(1, 2, 0, 60) or UDim2.new(1, 2, 0, 40)
			__dropdown.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__dropdown.BackgroundTransparency = 0.3
			__dropdown.BorderSizePixel = 0
			__dropdown.ZIndex = 10
			__dropdown.ClipsDescendants = false
			__dropdown.Parent = __container
			__create_round(__dropdown, 8)
			__create_outline(__dropdown)

			local __label : TextLabel = Instance.new('TextLabel')
__label.Size = __allow_resize and UDim2.new(1, -20, 0, 18) or UDim2.new(0, 150, 0, 40)
__label.Position = __allow_resize and UDim2.new(0, 10, 0, 2) or UDim2.new(0, 15, 0, 0)
			__label.BackgroundTransparency = 1
			__label.Text = __index.title
			__label.TextColor3 = Color3.fromRGB(255, 255, 255)
				__label.TextSize = __allow_resize and 12 or 15
			__label.Font = Enum.Font.Gotham
			__label.TextXAlignment = Enum.TextXAlignment.Left
			__label.ZIndex = 11
			__label.Parent = __dropdown

			local __dropdown_container : Frame = Instance.new('Frame')
__dropdown_container.Size = __allow_resize and UDim2.new(1, -20, 0, 28) or UDim2.new(0, 145, 0, 28)
__dropdown_container.Position = __allow_resize and UDim2.new(0, 10, 0, 27) or UDim2.new(1, -155, 0.5, -14)
			__dropdown_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__dropdown_container.BackgroundTransparency = 0
			__dropdown_container.BorderSizePixel = 0
			__dropdown_container.ClipsDescendants = true
			__dropdown_container.ZIndex = 15
			__dropdown_container.Parent = __dropdown
			__create_round(__dropdown_container, 6)
			__create_outline(__dropdown_container)

			local function __get_display_text() : string
				if __multi_selection then
					if #(__selected :: { string }) == 0 then
						return '--'
					end

					return table.concat(__selected :: { string }, ', ')
				else
					return __selected :: string
				end
			end

			local __icon_container : Frame = Instance.new('Frame')
			__icon_container.Size = UDim2.new(0, 28, 0, 28)
			__icon_container.Position = UDim2.new(1, -28, 0, 0)
			__icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__icon_container.BackgroundTransparency = 0.6
			__icon_container.BorderSizePixel = 0
			__icon_container.ZIndex = 16
			__icon_container.Parent = __dropdown_container
			__create_round(__icon_container, 6)

			local __arrow : ImageLabel = Instance.new('ImageLabel')
			__arrow.Size = UDim2.new(0, 12, 0, 12)
			__arrow.Position = UDim2.new(0.5, -6, 0.5, -6)
			__arrow.BackgroundTransparency = 1
			__arrow.Image = 'rbxassetid://10709790948'
			__arrow.ImageColor3 = Color3.fromRGB(120, 120, 120)
			__arrow.Rotation = 0
			__arrow.ZIndex = 17
			__arrow.Parent = __icon_container

			local __input_divider : Frame = Instance.new('Frame')
			__input_divider.Size = UDim2.new(0, 1, 0, 17)
			__input_divider.Position = UDim2.new(1, -29, 0, 6)
			__input_divider.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
			__input_divider.BorderSizePixel = 0
			__input_divider.ZIndex = 17
			__input_divider.Parent = __dropdown_container

			local __selected_label : TextLabel = Instance.new('TextLabel')
			__selected_label.Size = UDim2.new(1, -35, 0, 28)
			__selected_label.Position = UDim2.new(0, 8, 0, 0)
			__selected_label.BackgroundTransparency = 1
			__selected_label.Text = __get_display_text()
			__selected_label.TextColor3 = Color3.fromRGB(255, 255, 255)
			__selected_label.TextSize = 12
			__selected_label.Font = Enum.Font.Gotham
			__selected_label.TextXAlignment = Enum.TextXAlignment.Left
			__selected_label.TextTruncate = Enum.TextTruncate.None
			__selected_label.ClipsDescendants = true
			__selected_label.ZIndex = 16
			__selected_label.Parent = __dropdown_container

			local __fade_gradient : UIGradient = Instance.new('UIGradient')
			__fade_gradient.Color = ColorSequence.new{
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255))
			}
			__fade_gradient.Transparency = NumberSequence.new{
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.75, 0.4),
				NumberSequenceKeypoint.new(0.85, 0.7),
				NumberSequenceKeypoint.new(0.95, 0.9),
				NumberSequenceKeypoint.new(1, 1)
			}
			__fade_gradient.Parent = __selected_label

			local __dropdown_search_container : Frame = Instance.new('Frame')
			__dropdown_search_container.Size = UDim2.new(1, -10, 0, 26)
			__dropdown_search_container.Position = UDim2.new(0, 5, 0, 30)
			__dropdown_search_container.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
			__dropdown_search_container.BorderSizePixel = 0
			__dropdown_search_container.Visible = false
			__dropdown_search_container.ZIndex = 17
			__dropdown_search_container.Parent = __dropdown_container
			__create_round(__dropdown_search_container, 5)

			local __dropdown_search_icon_container : Frame = Instance.new('Frame')
			__dropdown_search_icon_container.Size = UDim2.new(0, 26, 1, 0)
			__dropdown_search_icon_container.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
			__dropdown_search_icon_container.BackgroundTransparency = 0.5
			__dropdown_search_icon_container.BorderSizePixel = 0
			__dropdown_search_icon_container.ZIndex = 17
			__dropdown_search_icon_container.Parent = __dropdown_search_container
			__create_round(__dropdown_search_icon_container, 5)

			local __dropdown_search_divider : Frame = Instance.new('Frame')
			__dropdown_search_divider.Size = UDim2.new(0, 1, 0.6, 0)
			__dropdown_search_divider.Position = UDim2.new(0, 26, 0.2, 0)
			__dropdown_search_divider.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
			__dropdown_search_divider.BorderSizePixel = 0
			__dropdown_search_divider.ZIndex = 18
			__dropdown_search_divider.Parent = __dropdown_search_container

			local __dropdown_search_icon : ImageLabel = Instance.new('ImageLabel')
			__dropdown_search_icon.Size = UDim2.new(0, 12, 0, 12)
			__dropdown_search_icon.Position = UDim2.new(0.5, -6, 0.5, -6)
			__dropdown_search_icon.BackgroundTransparency = 1
			__dropdown_search_icon.Image = 'rbxassetid://10734943674'
			__dropdown_search_icon.ImageColor3 = Color3.fromRGB(120, 120, 120)
			__dropdown_search_icon.ZIndex = 18
			__dropdown_search_icon.Parent = __dropdown_search_icon_container

			local __dropdown_search : TextBox = Instance.new('TextBox')
			__dropdown_search.Size = UDim2.new(1, -30, 1, 0)
			__dropdown_search.Position = UDim2.new(0, 29, 0, 0)
			__dropdown_search.BackgroundTransparency = 1
			__dropdown_search.Text = ''
			__dropdown_search.PlaceholderText = 'Search'
			__dropdown_search.TextColor3 = Color3.fromRGB(255, 255, 255)
			__dropdown_search.PlaceholderColor3 = Color3.fromRGB(120, 120, 120)
			__dropdown_search.TextSize = 10
			__dropdown_search.Font = Enum.Font.Gotham
			__dropdown_search.TextXAlignment = Enum.TextXAlignment.Left
			__dropdown_search.ClearTextOnFocus = false
			__dropdown_search.ZIndex = 18
			__dropdown_search.Parent = __dropdown_search_container

            
local __options_container : ScrollingFrame = Instance.new('ScrollingFrame')
__options_container.Name = 'DropdownOptions'
__options_container.Size = UDim2.new(1, 0, 0, 0)
__options_container.Position = UDim2.new(0, 0, 0, 58)
__options_container.BackgroundTransparency = 1
__options_container.BorderSizePixel = 0
__options_container.ScrollBarThickness = 4
__options_container.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 100)
__options_container.ScrollingDirection = Enum.ScrollingDirection.Y
__options_container.ScrollingEnabled = true
__options_container.Active = true
__options_container.ElasticBehavior = Enum.ElasticBehavior.Never
__options_container.AutomaticCanvasSize = Enum.AutomaticSize.Y
__options_container.CanvasSize = UDim2.new(0, 0, 0, 0)
__options_container.ClipsDescendants = true
__options_container.ZIndex = 17
__options_container.Parent = __dropdown_container


			local __options_padding : UIPadding = Instance.new('UIPadding')
			__options_padding.PaddingLeft = UDim.new(0, 5)
			__options_padding.PaddingRight = UDim.new(0, 5)
			__options_padding.Parent = __options_container

			local __options_layout : UIListLayout = Instance.new('UIListLayout')
			__options_layout.SortOrder = Enum.SortOrder.LayoutOrder
			__options_layout.Padding = UDim.new(0, 2)
			__options_layout.Parent = __options_container

			__options_layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
				__options_container.CanvasSize = UDim2.new(0, 0, 0, __options_layout.AbsoluteContentSize.Y)
			end)

			local function __close_dropdown(__instant : boolean)
				if not __opened then
					return
				end

				__opened = false
				__is_animating = false

				__dropdown_search_container.Visible = false
				__options_container.Size = UDim2.new(1, 0, 0, 0)
				__dropdown_search.Text = ''

				if __instant then
					__arrow.Rotation = 0
					__dropdown.ZIndex = 10
					__dropdown_container.ZIndex = 15
					__dropdown_container.ClipsDescendants = true
					__label.ZIndex = 11
					__selected_label.ZIndex = 16
					__icon_container.ZIndex = 16
					__arrow.ZIndex = 17
					__input_divider.ZIndex = 17
					__dropdown_container.Parent = __dropdown
__dropdown_container.Size = __allow_resize and UDim2.new(1, -20, 0, 28) or UDim2.new(0, 145, 0, 28)
__dropdown_container.Position = __allow_resize and UDim2.new(0, 10, 0, 27) or UDim2.new(1, -155, 0.5, -14)
				else
					__is_animating = true

					__create_tween(__dropdown_container, {Size = UDim2.new(0, 145, 0, 28)}, 0.3)
					__create_tween(__arrow, {Rotation = 0}, 0.3)

					task.wait(0.3)

					__dropdown.ZIndex = 10
					__dropdown_container.ZIndex = 15
					__dropdown_container.ClipsDescendants = true
					__label.ZIndex = 11
					__selected_label.ZIndex = 16
					__icon_container.ZIndex = 16
					__arrow.ZIndex = 17
					__input_divider.ZIndex = 17
					__dropdown_container.Parent = __dropdown
__dropdown_container.Size = __allow_resize and UDim2.new(1, -20, 0, 28) or UDim2.new(0, 145, 0, 28)
__dropdown_container.Position = __allow_resize and UDim2.new(0, 10, 0, 27) or UDim2.new(1, -155, 0.5, -14)

					__is_animating = false
				end
			end

			__container:GetPropertyChangedSignal('Visible'):Connect(function()
				if not __container.Visible and __opened then
					__close_dropdown(true)
				end
			end)



			local function __create_option(__option : string)
				local __is_selected : boolean = false

				if __multi_selection then
					__is_selected = table.find(__selected :: { string }, __option) ~= nil
				else
					__is_selected = __selected == __option
				end

				local __option_button : TextButton = Instance.new('TextButton')
				__option_button.Size = UDim2.new(1, 0, 0, 35)
				__option_button.BackgroundColor3 = __is_selected and Color3.fromRGB(20, 20, 20) or Color3.fromRGB(8, 8, 8)
				__option_button.BackgroundTransparency = 0.2
				__option_button.BorderSizePixel = 0
				__option_button.Text = ''
				__option_button.AutoButtonColor = false
				__option_button.ZIndex = 18
				__option_button.Parent = __options_container
				__create_round(__option_button, 5)

				local __option_highlight : Frame = Instance.new('Frame')
				__option_highlight.Size = UDim2.new(0, 2, 0.6, 0)
				__option_highlight.Position = UDim2.new(0, 1, 0.2, 0)
				__option_highlight.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				__option_highlight.BackgroundTransparency = __is_selected and 0.1 or 1
				__option_highlight.BorderSizePixel = 0
				__option_highlight.ZIndex = 19
				__option_highlight.Parent = __option_button
				__create_round(__option_highlight, 1)

				local __option_label : TextLabel = Instance.new('TextLabel')
				__option_label.Size = UDim2.new(1, -10, 1, 0)
				__option_label.Position = UDim2.new(0, 8, 0, 0)
				__option_label.BackgroundTransparency = 1
				__option_label.Text = __option
				__option_label.TextColor3 = __is_selected and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(120, 120, 120)
				__option_label.TextSize = 13
				__option_label.Font = Enum.Font.GothamMedium
				__option_label.TextXAlignment = Enum.TextXAlignment.Left
				__option_label.ZIndex = 19
				__option_label.Parent = __option_button

				local __option_highlight_effect : Frame = Instance.new('Frame')
				__option_highlight_effect.Size = UDim2.new(1, 0, 1, 0)
				__option_highlight_effect.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				__option_highlight_effect.BackgroundTransparency = 1
				__option_highlight_effect.BorderSizePixel = 0
				__option_highlight_effect.ZIndex = 17
				__option_highlight_effect.Parent = __option_button
				__create_round(__option_highlight_effect, 5)

				__option_button.MouseButton1Click:Connect(function()
					__option_highlight_effect.BackgroundTransparency = 1

					__create_tween(__option_highlight_effect, {BackgroundTransparency = 0.92}, 0.3)

					task.delay(0.3, function()
						__create_tween(__option_highlight_effect, {BackgroundTransparency = 1}, 0.3)
					end)

					if __multi_selection then
						local __idx = table.find(__selected :: { string }, __option)

						if __idx then
							table.remove(__selected :: { string }, __idx)

							__is_selected = false

							__create_tween(__option_button, {BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2}, 0.2)
							__create_tween(__option_label, {TextColor3 = Color3.fromRGB(120, 120, 120)}, 0.2)
							__create_tween(__option_highlight, {BackgroundTransparency = 1}, 0.3)
						else
							table.insert(__selected :: { string }, __option)

							__is_selected = true

							__create_tween(__option_button, {BackgroundColor3 = Color3.fromRGB(20, 20, 20), BackgroundTransparency = 0.2}, 0.2)
							__create_tween(__option_label, {TextColor3 = Color3.fromRGB(255, 255, 255)}, 0.2)
							__create_tween(__option_highlight, {BackgroundTransparency = 0.1}, 0.3)
						end

						__selected_label.Text = __get_display_text()

						__callback(__selected)
					else
						for _, __child in pairs(__options_container:GetChildren()) do
							if not __child:IsA('TextButton') then
								continue
							end

							local __child_highlight = __child:FindFirstChildOfClass('Frame')
							local __child_label = __child:FindFirstChildOfClass('TextLabel')

							if __child ~= __option_button then
								__create_tween(__child, {BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2}, 0.2)

								if __child_label then
									__create_tween(__child_label, {TextColor3 = Color3.fromRGB(120, 120, 120)}, 0.2)
								end

								if __child_highlight then
									__create_tween(__child_highlight, {BackgroundTransparency = 1}, 0.3)
								end
							end
						end

						__selected = __option
						__is_selected = true
						__selected_label.Text = __option

						__create_tween(__option_button, {BackgroundColor3 = Color3.fromRGB(20, 20, 20), BackgroundTransparency = 0.2}, 0.2)
						__create_tween(__option_label, {TextColor3 = Color3.fromRGB(255, 255, 255)}, 0.2)
						__create_tween(__option_highlight, {BackgroundTransparency = 0.1}, 0.3)

						__callback(__option)
					end
				end)

				return __option_button
			end

			for _, __option in ipairs(__options_list) do
				__create_option(__option)
			end

			__dropdown_search:GetPropertyChangedSignal('Text'):Connect(function()
				local __search_text : string = __dropdown_search.Text:lower()

				for _, __child in pairs(__options_container:GetChildren()) do
					if not __child:IsA('TextButton') then
						continue
					end

					local __label_child = __child:FindFirstChildOfClass('TextLabel')

					if __label_child then
						if __search_text == '' then
							__child.Visible = true
						else
							__child.Visible = __label_child.Text:lower():find(__search_text) ~= nil
						end
					end
				end
			end)

			local __dropdown_button : TextButton = Instance.new('TextButton')
			__dropdown_button.Size = UDim2.new(1, 0, 1, 0)
			__dropdown_button.BackgroundTransparency = 1
			__dropdown_button.Text = ''
			__dropdown_button.ZIndex = 16
			__dropdown_button.Parent = __dropdown_container

			__dropdown_button.MouseButton1Click:Connect(function()
				if __is_animating then
					return
				end

				if __opened then
					__close_dropdown(false)

					return
				end

				__is_animating = true
				__opened = true

				local __absolute_position = __dropdown_container.AbsolutePosition
				local __main_absolute_position = __main.AbsolutePosition

				__dropdown_container.Parent = __main
				__dropdown_container.Position = UDim2.new(0, __absolute_position.X - __main_absolute_position.X, 0, __absolute_position.Y - __main_absolute_position.Y)
				__dropdown_container.Size = UDim2.new(0, 145, 0, 28)

				__dropdown.ZIndex = 20
				__dropdown_container.ZIndex = 21
				__dropdown_container.ClipsDescendants = false
				__label.ZIndex = 22
				__selected_label.ZIndex = 23
				__icon_container.ZIndex = 23
				__arrow.ZIndex = 24
				__input_divider.ZIndex = 24

				local __actual_height : number = math.min(__options_layout.AbsoluteContentSize.Y, 148)

				__dropdown_search_container.Visible = true
				__options_container.Size = UDim2.new(1, 0, 0, __actual_height)

				for __i, __child in pairs(__options_container:GetChildren()) do
					if not __child:IsA('TextButton') then
						continue
					end

					__child.BackgroundTransparency = 1

					local __label_child = __child:FindFirstChildOfClass('TextLabel')

					if __label_child then
						__label_child.TextTransparency = 1
					end

					task.delay(0.1 + (__i * 0.001), function()
						__create_tween(__child, {BackgroundTransparency = 0.2}, 0.2)

						if __label_child then
							__create_tween(__label_child, {TextTransparency = 0}, 0.2)
						end
					end)
				end

				__create_tween(__dropdown_container, {Size = UDim2.new(0, 145, 0, 58 + __actual_height + 6)}, 0.3)
				__create_tween(__arrow, {Rotation = 180}, 0.3)

				task.wait(0.3)

				__is_animating = false
			end)

			table.insert(self.__library.__all_elements, {name = __index.title, frame = __dropdown})

			task.spawn(function()
				while __dropdown and __dropdown.Parent do
					task.wait()

					if self.__library.__minimized and __opened then
						__close_dropdown(true)
					end
				end
			end)

self.__library:_register_config_item(self.__config_path, 'dropdown', __index.title or 'Dropdown', function()
return __selected
end, function(__value)
if __multi_selection then
if type(__value) ~= 'table' then
return
end
local __valid_selection : { string } = {}
for _, __option in ipairs(__value) do
if type(__option) == 'string' and table.find(__options_list, __option) then
table.insert(__valid_selection, __option)
end
end
__selected = __valid_selection
else
if type(__value) ~= 'string' or not table.find(__options_list, __value) then
return
end
__selected = __value
end
__selected_label.Text = __get_display_text()
__callback(__selected)
end)

			return {
				Set = function(__self, __option : string | { string })
					if __multi_selection then
						__selected = (type(__option) == 'table' and __option :: { string }) or {}
					else
						__selected = __option :: string
					end

					__selected_label.Text = __get_display_text()
					__callback(__selected)
				end
			}
		end

		for _, __method_name in ipairs({'create_button', 'create_colorpicker', 'create_slider', 'create_textbox', 'create_checkbox', 'create_dropdown'}) do
			local __original_method = __tab[__method_name]

			if __original_method then
				__tab[__method_name] = function(__self, __index, ...)
					local __elements = __self.__library.__all_elements
					local __count_before : number = #__elements
					local __result = __original_method(__self, __index, ...)
					local __description : string? = type(__index) == 'table' and __index.description or nil

					if type(__description) == 'string' and __description ~= '' and #__elements > __count_before then
						local __entry = __elements[#__elements]

						if __entry and __entry.frame and __entry.frame.Parent then
							__attach_description(__entry.frame, __description, (__self.__library.__window.width or 450) - 190)
						end
					end

					return __result
				end
			end
		end

		return __tab
	end

function Library:create_open_button(__config)
	__config = __config or {}

	local __btn_text = __config.text or "YisusHub"
	local __btn_position = __config.position or UDim2.new(0.5, -65, 0, 12)
	local __btn_size = __config.size or UDim2.new(0, 130, 0, 32)
	local __btn_draggable = __config.draggable == true

	-- Contenedor principal
	local __openBtn = Instance.new("TextButton")
	__openBtn.Name = "OpenButton"
	__openBtn.Size = __btn_size
	__openBtn.Position = __btn_position
	__openBtn.BackgroundColor3 = Color3.fromRGB(8, 8, 8)
	__openBtn.BackgroundTransparency = 0.1
	__openBtn.BorderSizePixel = 0
	__openBtn.Text = ""
	__openBtn.AutoButtonColor = false
	__openBtn.ZIndex = 100
	__openBtn.Parent = self.__window.euphoria
	__create_round(__openBtn, 16)
	__create_outline(__openBtn)

	-- Icono
	local __btnIcon = Instance.new("ImageLabel")
	__btnIcon.Size = UDim2.new(0, 18, 0, 18)
	__btnIcon.Position = UDim2.new(0, 10, 0.5, -9)
	__btnIcon.BackgroundTransparency = 1
	__btnIcon.Image = "rbxassetid://73317711159234"
	__btnIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
	__btnIcon.ZIndex = 102
	__btnIcon.Parent = __openBtn

	-- Línea separadora (como en la foto)
	local __divider = Instance.new("Frame")
	__divider.Size = UDim2.new(0, 1, 0.55, 0)
	__divider.Position = UDim2.new(0, 36, 0.225, 0)
	__divider.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	__divider.BorderSizePixel = 0
	__divider.ZIndex = 102
	__divider.Parent = __openBtn

	-- Texto
	local __btnLabel = Instance.new("TextLabel")
	__btnLabel.Size = UDim2.new(1, -50, 1, 0)
	__btnLabel.Position = UDim2.new(0, 44, 0, 0)
	__btnLabel.BackgroundTransparency = 1
	__btnLabel.Text = __btn_text
	__btnLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	__btnLabel.TextSize = 14
	__btnLabel.Font = Enum.Font.GothamMedium
	__btnLabel.TextXAlignment = Enum.TextXAlignment.Left
	__btnLabel.ZIndex = 102
	__btnLabel.Parent = __openBtn
    -- Ajustar el ancho automáticamente al texto
local TextService = game:GetService("TextService")

local textBounds = TextService:GetTextSize(
    __btn_text,
    __btnLabel.TextSize,
    __btnLabel.Font,
    Vector2.new(10000, 32)
)

local newWidth = math.max(130, textBounds.X + 60)

__openBtn.Size = UDim2.new(0, newWidth, 0, 32)
__btnLabel.Size = UDim2.new(1, -50, 1, 0)

-- Mantener centrado el botón en su posición predeterminada
if not __config.position then
    __openBtn.Position = UDim2.new(0.5, -newWidth / 2, 0, 12)
end
	-- Abrir / Cerrar (solo al hacer click en el botón, no en el icono)
	__openBtn.MouseButton1Click:Connect(function()
		local __mainFrame = self.__window.main
		if __mainFrame.Visible then
			__mainFrame.Visible = false
			return
		end
		__mainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		__mainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
		__mainFrame.Size = UDim2.new(0, self.__window.width, 0, self.__window.height)
		__mainFrame.Visible = true
	end)

	-- Hover
	__openBtn.MouseEnter:Connect(function()
		__create_tween(__openBtn, {BackgroundColor3 = Color3.fromRGB(20, 20, 20)}, 0.2)
	end)
	__openBtn.MouseLeave:Connect(function()
		__create_tween(__openBtn, {BackgroundColor3 = Color3.fromRGB(8, 8, 8)}, 0.2)
	end)

	-- Solo se arrastra desde el icono
	-- Solo se arrastra desde el icono
if __btn_draggable then
	local __dragStart, __startPos, __dragging = nil, nil, false

	local __dragArea = Instance.new("TextButton")
	__dragArea.Size = UDim2.new(0, 36, 1, 0)
	__dragArea.Position = UDim2.new(0, 0, 0, 0)
	__dragArea.BackgroundTransparency = 1
	__dragArea.Text = ""
	__dragArea.ZIndex = 103
	__dragArea.Parent = __openBtn

	__dragArea.InputBegan:Connect(function(__input)
		if __input.UserInputType == Enum.UserInputType.MouseButton1 or __input.UserInputType == Enum.UserInputType.Touch then
			__dragging = true
			__dragStart = __input.Position
			__startPos = __openBtn.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(__input)
		if not __dragging then return end
		if __input.UserInputType ~= Enum.UserInputType.MouseMovement and __input.UserInputType ~= Enum.UserInputType.Touch then return end

		local __delta = __input.Position - __dragStart
		__openBtn.Position = UDim2.new(
			__startPos.X.Scale, __startPos.X.Offset + __delta.X,
			__startPos.Y.Scale, __startPos.Y.Offset + __delta.Y
		)
	end)

	UserInputService.InputEnded:Connect(function(__input)
		if __input.UserInputType == Enum.UserInputType.MouseButton1 or __input.UserInputType == Enum.UserInputType.Touch then
			__dragging = false
		end
	end)
end

	self.__openButton = __openBtn
	return __openBtn
end
	return self
end

function Library:create_float_button(__config)
    __config = __config or {}

    local UserInputService = game:GetService("UserInputService")
    local TweenService = game:GetService("TweenService")
    local CoreGui = game:GetService("CoreGui")

    local colorOn = __config.color_on or Color3.fromRGB(46, 204, 113)
    local colorOff = __config.color_off or Color3.fromRGB(220, 50, 50)
    local callback = __config.callback
    local module = __config.module
    local active = __config.default == true
    local locked = false
    local moved = 0

    local function tween(inst, info, goals)
        if inst and inst.Parent then
            local ok, tw = pcall(TweenService.Create, TweenService, inst, info, goals)
            if ok and tw then
                tw:Play()
            end
        end
    end

    local function resolveIcon(icon)
        if typeof(icon) == "number" then
            return { Url = "rbxassetid://" .. icon }
        end
        if type(icon) ~= "string" or icon == "" then
            icon = "circle"
        end
        if icon:match("^rbxassetid://") or icon:match("^rbxasset://") or icon:match("^https?://") then
            return { Url = icon }
        end
        if icon:match("^%d+$") then
            return { Url = "rbxassetid://" .. icon }
        end
        if Library.__lucide == nil then
            local ok, lib = pcall(function()
                return loadstring(game:HttpGet("https://github.com/latte-soft/lucide-roblox/releases/latest/download/lucide-roblox.luau"))()
            end)
            Library.__lucide = ok and lib or false
        end
        if Library.__lucide then
            local ok, asset = pcall(function()
                return Library.__lucide.GetAsset(icon, 48)
            end)
            if ok and asset then
                return { Url = asset.Url, RectSize = asset.ImageRectSize, RectOffset = asset.ImageRectOffset }
            end
        end
        return nil
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = __config.name or "FloatButton"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = __config.display_order or 997
    gui.Enabled = __config.visible ~= false

    local button = Instance.new("TextButton")
    button.Name = "FloatBtn"
    button.Size = UDim2.new(0, 52, 0, 52)
    button.Position = __config.position or UDim2.new(1, -90, 1, -160)
    button.AnchorPoint = Vector2.new(0.5, 0.5)
    button.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
    button.BackgroundTransparency = 0.15
    button.BorderSizePixel = 0
    button.Text = ""
    button.AutoButtonColor = false
    button.ZIndex = 5
    button.Parent = gui

    Instance.new("UICorner", button).CornerRadius = UDim.new(0, 13)

    local stroke = Instance.new("UIStroke")
    stroke.Color = active and colorOn or colorOff
    stroke.Thickness = 1.5
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = button

    local iconObj
    local asset = resolveIcon(__config.icon)
    if asset then
        iconObj = Instance.new("ImageLabel")
        iconObj.Size = UDim2.new(0, 26, 0, 26)
        iconObj.Position = UDim2.new(0.5, -13, 0.5, -13)
        iconObj.Image = asset.Url
        if asset.RectSize then
            iconObj.ImageRectSize = asset.RectSize
            iconObj.ImageRectOffset = asset.RectOffset
        end
        iconObj.ScaleType = Enum.ScaleType.Fit
        iconObj.ImageColor3 = Color3.fromRGB(255, 255, 255)
    else
        iconObj = Instance.new("TextLabel")
        iconObj.Size = UDim2.new(1, 0, 1, 0)
        iconObj.Text = tostring(__config.icon or "")
        iconObj.TextSize = 11
        iconObj.Font = Enum.Font.GothamSemibold
        iconObj.TextColor3 = Color3.fromRGB(255, 255, 255)
    end
    iconObj.Name = "Icon"
    iconObj.BackgroundTransparency = 1
    iconObj.ZIndex = 6
    iconObj.Parent = button

    local function syncModule(state)
        if not module then
            return false
        end
        local prefix = tostring(module.__config_path) .. "/toggle/"
        for _, item in ipairs(self.__config_items or {}) do
            if type(item.id) == "string" and item.id:sub(1, #prefix) == prefix then
                return (pcall(item.set, state))
            end
        end
        return false
    end

    local function paint(state)
        active = state
        tween(stroke, TweenInfo.new(0.25), { Color = state and colorOn or colorOff })
    end

    local function set(state)
        state = state == true
        paint(state)
        local synced = syncModule(state)
        if callback and not synced then
            task.spawn(callback, state)
        end
    end

    local dragging, dragStart, startPos = false, nil, nil
    local connections = {}

    button.InputBegan:Connect(function(input)
        if locked then
            return
        end
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            moved = 0
            dragStart = input.Position
            startPos = button.Position
        end
    end)

    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if not dragging or locked then
            return
        end
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            moved = math.max(moved, delta.Magnitude)
            button.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))

    table.insert(connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end))

    button.MouseButton1Click:Connect(function()
        if moved > 6 then
            return
        end
        set(not active)
        tween(button, TweenInfo.new(0.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(0, 62, 0, 62) })
        task.delay(0.1, function()
            tween(button, TweenInfo.new(0.2, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Size = UDim2.new(0, 52, 0, 52) })
        end)
        iconObj.Rotation = 0
        tween(iconObj, TweenInfo.new(0.15, Enum.EasingStyle.Linear), { Rotation = 180 })
        task.delay(0.15, function()
            iconObj.Rotation = 180
            tween(iconObj, TweenInfo.new(0.15, Enum.EasingStyle.Linear), { Rotation = 360 })
            task.delay(0.15, function()
                iconObj.Rotation = 0
            end)
        end)
    end)

    local ok = pcall(function()
        gui.Parent = (gethui and gethui()) or CoreGui
    end)
    if not ok then
        gui.Parent = CoreGui
    end

    local api = { gui = gui, button = button }

    function api.set(state)
        set(state)
    end

    function api.setActive(state)
        paint(state == true)
    end

    function api.get()
        return active
    end

    function api.setFixed(state)
        locked = state == true
    end

    function api.setVisible(state)
        gui.Enabled = state == true
    end

    function api.setHidden(state)
        state = state == true
        button.BackgroundTransparency = state and 1 or 0.15
        stroke.Transparency = state and 1 or 0
        if iconObj:IsA("ImageLabel") then
            iconObj.ImageTransparency = state and 1 or 0
        else
            iconObj.TextTransparency = state and 1 or 0
        end
    end

    function api.destroy()
        for _, c in ipairs(connections) do
            pcall(function()
                c:Disconnect()
            end)
        end
        gui:Destroy()
    end

    if __config.save ~= false then
        local title = __config.title or __config.name or "Float Button"

        self:_register_config_item("float", "float", title, function()
            local p = button.Position
            return {
                active = active,
                x = { p.X.Scale, p.X.Offset },
                y = { p.Y.Scale, p.Y.Offset },
            }
        end, function(value)
            if type(value) ~= "table" then
                return
            end
            if type(value.x) == "table" and type(value.y) == "table" then
                button.Position = UDim2.new(value.x[1], value.x[2], value.y[1], value.y[2])
            end
            if type(value.active) == "boolean" and value.active ~= active then
                set(value.active)
            end
        end)
    end

    self.__float_buttons = self.__float_buttons or {}
    table.insert(self.__float_buttons, api)

    return api
end

function Library:on_close(__fn)
    self.__close_callbacks = self.__close_callbacks or {}
    table.insert(self.__close_callbacks, __fn)
end
--version
function Library:set_version(version)
    local header = self.__window.main:FindFirstChild("Header")
    if not header then return end

    local oldBadge = header:FindFirstChild("VersionBadge")
    if oldBadge then oldBadge:Destroy() end

    if version == nil or tostring(version) == "" then return end

    local badge = Instance.new("Frame")
    badge.Name = "VersionBadge"
    badge.Size = UDim2.new(0, 75, 0, 22)
    badge.AnchorPoint = Vector2.new(1, 0.5)
    badge.Position = UDim2.new(1, -80, 0.5, 0)
    badge.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    badge.BorderSizePixel = 0
    badge.ZIndex = 4
    badge.Parent = header

    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 5)

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(150, 150, 150)
    stroke.ZIndex = 4
    stroke.Parent = badge

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -8, 1, 0)
    label.Position = UDim2.new(0, 4, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = tostring(version)
    label.TextColor3 = Color3.fromRGB(220, 220, 220)
    label.TextSize = 10
    label.Font = Enum.Font.GothamMedium
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.ZIndex = 5
    label.Parent = badge
end


local function __lock_sanitize(__value : any) : string
	local __safe_value : string = string.gsub(tostring(__value or ''), '[^%w_%-]', '_')

	return string.sub(__safe_value, 1, 64)
end

local function __find_locked_frame(__library : any, __title : string) : Frame?
	for _, __element in ipairs(__library.__all_elements) do
		if __element.name == __title
			and __element.frame
			and __element.frame.Parent
			and __element.frame.Name ~= 'Divider'
			and __element.frame.Name ~= 'DividerItem' then
			return __element.frame
		end
	end

	return nil
end

function Library:set_lock_text(__text : string?)
	self.__lock_default_text = type(__text) == 'string' and __text or nil

	for __frame, __overlay in pairs(self.__lock_overlays or {}) do
		if __overlay and __overlay.Parent then
			local __title : string? = self.__lock_titles and self.__lock_titles[__frame]

			__overlay.Text = (__title and self.__lock_texts and self.__lock_texts[__title]) or self.__lock_default_text or 'Bloqueado'
		end
	end
end

function Library:set_locked(__title : string, __locked : boolean, __force_off : boolean?, __text : string?) : boolean
	local __frame : Frame? = __find_locked_frame(self, __title)

	if not __frame then
		return false
	end

	self.__lock_overlays = self.__lock_overlays or {}
	self.__lock_titles = self.__lock_titles or {}
	self.__lock_texts = self.__lock_texts or {}

	if type(__text) == 'string' then
		self.__lock_texts[__title] = __text
	end

	local __overlay : TextButton? = self.__lock_overlays[__frame]

	if not __overlay or not __overlay.Parent then
		__overlay = Instance.new('TextButton')
		__overlay.Name = 'LockOverlay'
		__overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		__overlay.BackgroundTransparency = 0.4
		__overlay.BorderSizePixel = 0
		__overlay.AutoButtonColor = false
		__overlay.TextColor3 = Color3.fromRGB(235, 235, 235)
		__overlay.TextSize = 15
		__overlay.Font = Enum.Font.GothamMedium
		__overlay.TextXAlignment = Enum.TextXAlignment.Center
		__overlay.TextYAlignment = Enum.TextYAlignment.Center
		__overlay.TextTruncate = Enum.TextTruncate.AtEnd
		__overlay.ZIndex = 20
		__overlay.Visible = false

		local __lock_frame : Frame = __frame

		local function __fit_overlay()
			if __lock_frame.Name == 'Module' then
				__overlay.Size = UDim2.new(1, 0, 0, 40 + (__lock_frame:GetAttribute('DescriptionExtra') or 0))
			else
				__overlay.Size = UDim2.new(1, 0, 1, 0)
			end
		end

		__fit_overlay()
		__lock_frame:GetAttributeChangedSignal('DescriptionExtra'):Connect(__fit_overlay)

		__overlay.Parent = __frame
		__create_round(__overlay, 8)

		local __overlay_padding : UIPadding = Instance.new('UIPadding')
		__overlay_padding.PaddingLeft = UDim.new(0, 10)
		__overlay_padding.PaddingRight = UDim.new(0, 10)
		__overlay_padding.Parent = __overlay

		self.__lock_overlays[__frame] = __overlay
		self.__lock_titles[__frame] = __title
	end

	__overlay.Text = self.__lock_texts[__title] or self.__lock_default_text or 'Bloqueado'
	__overlay.Visible = __locked == true

	if __locked and __force_off ~= false then
		local __safe_title : string = __lock_sanitize(__title)
		local __module_needle : string = '/module/' .. __safe_title .. '/toggle/'
		local __checkbox_needle : string = '/checkbox/' .. __safe_title .. '/'

		for _, __item in ipairs(self.__config_items) do
			if type(__item.id) == 'string'
				and (__item.id:find(__module_needle, 1, true) or __item.id:find(__checkbox_needle, 1, true)) then
				pcall(__item.set, false)
			end
		end
	end

	return true
end

function Library:is_locked(__title : string) : boolean
	local __frame : Frame? = __find_locked_frame(self, __title)
	local __overlay : TextButton? = __frame and self.__lock_overlays and self.__lock_overlays[__frame]

	return __overlay ~= nil and __overlay.Parent ~= nil and __overlay.Visible
end

local __init_without_locks = Library.init

function Library:init(...)
	local __result = __init_without_locks(self, ...)
	local __create_tab_without_locks = Library.create_tab

	if type(__create_tab_without_locks) == 'function' then
		function Library:create_tab(...)
			local __tab = __create_tab_without_locks(self, ...)

			for _, __method_name in ipairs({'create_button', 'create_colorpicker', 'create_slider', 'create_textbox', 'create_module', 'create_checkbox', 'create_dropdown'}) do
				local __original_method = __tab[__method_name]
				local __has_state : boolean = __method_name == 'create_module' or __method_name == 'create_checkbox'

				if __original_method then
					__tab[__method_name] = function(__self, __index, ...)
						if type(__index) ~= 'table' then
							return __original_method(__self, __index, ...)
						end

						local __locks : { string }? = __has_state and type(__index.locks) == 'table' and #__index.locks > 0 and __index.locks or nil
						local __start_locked : boolean = __index.locked == true
						local __lock_text : string? = type(__index.lock_text) == 'string' and __index.lock_text or nil

						if not __locks and not __start_locked and not __lock_text then
							return __original_method(__self, __index, ...)
						end

						if __lock_text and type(__index.title) == 'string' then
							self.__lock_texts = self.__lock_texts or {}
							self.__lock_texts[__index.title] = __lock_text
						end

						if __locks then
							local __original_callback = __index.callback

							__index.callback = function(__state)
								for _, __title in ipairs(__locks) do
									self:set_locked(__title, __state == true)
								end

								if __original_callback then
									__original_callback(__state)
								end
							end
						end

						local __result_method = __original_method(__self, __index, ...)

						task.defer(function()
							if __start_locked and type(__index.title) == 'string' then
								self:set_locked(__index.title, true, false)
							end

							if __locks and __index.default then
								for _, __title in ipairs(__locks) do
									self:set_locked(__title, true)
								end
							end
						end)

						return __result_method
					end
				end
			end

			return __tab
		end
	end

	return __result
end

return Library
