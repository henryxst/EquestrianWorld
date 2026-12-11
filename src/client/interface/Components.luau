--!strict

local Theme = require(script.Parent.Theme)
local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Model = require(Shared.interface.InterfaceModel)
local handlers: { [GuiButton]: (() -> ())? } = setmetatable({}, { __mode = "k" })

local function surface(parent: Instance, name: string, color: Color3?, rounded: number?): Frame
	local box = Instance.new("Frame")
	box.Name = name
	box.BackgroundTransparency = if color then 0 else 1
	box.BackgroundColor3 = color or Theme.paper
	box.BorderSizePixel = 0
	box.Parent = parent
	if rounded then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, rounded)
		corner.Parent = box
	end
	return box
end

local function border(target: GuiObject, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.line
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 1
	stroke.Parent = target
end

local function padding(target: Instance, all: number, vertical: number?)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, all), UDim.new(0, all)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, vertical or all), UDim.new(0, vertical or all)
	pad.Parent = target
end

local function list(target: Instance, horizontal: boolean?, gap: number?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, gap or Theme.space.sm)
	layout.Parent = target
	return layout
end

local function label(
	parent: Instance, text: string, size: number?, color: Color3?, font: Enum.Font?, wrap: boolean?
): TextLabel
	local caption = Instance.new("TextLabel")
	caption.Name = "Texto"
	caption.Text = text
	caption.BackgroundTransparency = 1
	caption.Font = font or Theme.body
	caption.TextColor3 = color or Theme.ink
	caption.TextSize = size or Theme.size.body
	caption.TextXAlignment = Enum.TextXAlignment.Left
	caption.TextYAlignment = Enum.TextYAlignment.Center
	caption.TextWrapped = wrap ~= false
	caption.TextTruncate = if wrap == false then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None
	caption.AutomaticSize = Enum.AutomaticSize.Y
	caption.Size = UDim2.new(1, 0, 0, 0)
	caption.Parent = parent
	return caption
end

local function button(
	parent: Instance, name: string, text: string, callback: (() -> ())?, style: string?, width: number?, size: number?
): TextButton
	local item = Instance.new("TextButton")
	item.Name = name
	local enabled = callback ~= nil
	item.BackgroundColor3 = if not enabled then Theme.muted
		elseif style == "primary" then Theme.dark elseif style == "active" then Theme.sage else Theme.paper
	item.TextColor3 = if not enabled then Theme.subtle elseif style == "primary" then Theme.onDark elseif style == "active" then Theme.onSage else Theme.ink
	item.Font = Theme.strong
	item.Text = text
	item.TextSize = size or Theme.size.navigation
	item.TextWrapped = true
	item.Size = if width then UDim2.fromOffset(width, Theme.hit) else UDim2.new(1, 0, 0, Theme.hit)
	item.AutoButtonColor = enabled
	item.Active, item.Selectable = enabled, enabled
	item.Interactable = enabled
	item.BorderSizePixel = 0
	item.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = item
	padding(item, 8, 2)
	if style ~= "primary" and style ~= "active" then border(item) end
	if callback then
		handlers[item] = callback
		item.Activated:Connect(function() callback() end)
		item.Destroying:Connect(function() handlers[item] = nil end)
	end
	return item
end

local function scroll(parent: Instance, name: string, horizontal: boolean?): ScrollingFrame
	local frame = Instance.new("ScrollingFrame")
	frame.Name = name
	frame.AutomaticCanvasSize = if horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
	frame.CanvasSize = UDim2.fromOffset(0, 0)
	frame.ScrollingDirection = if horizontal then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y
	frame.ScrollBarThickness = if horizontal then 3 else 6
	frame.ScrollBarImageColor3 = Theme.sage
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Selectable = false
	frame.Parent = parent
	return frame
end

local function panel(parent: Instance, name: string, gap: number?, color: Color3?): Frame
	local card = surface(parent, name, color or Theme.paper, 12)
	card.Size = UDim2.new(1, -2, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	border(card)
	padding(card, Theme.space.md)
	list(card, false, gap)
	return card
end

local function field(parent: Instance, data: Model.Field, size: number)
	local entry = surface(parent, "Campo")
	entry.Size = UDim2.new(1, 0, 0, 0)
	entry.AutomaticSize = Enum.AutomaticSize.Y
	list(entry, false, 3)
	label(entry, data.label, math.max(12, size - 2), Theme.subtle, Theme.strong)
	label(entry, data.value, size, Theme.ink, Theme.body)
	if data.progress ~= nil then
		local track = surface(entry, "Escala", Theme.panel, 4)
		track.Size = UDim2.new(1, 0, 0, 7)
		local bar = surface(track, "Progresso", Theme.dark, 4)
		bar.Size = UDim2.fromScale(data.progress, 1)
	end
end

local function input(parent: Instance, name: string, placeholder: string, text: string): TextBox
	local entry = Instance.new("TextBox")
	entry.Name = name
	entry.Font = Theme.body
	entry.TextSize = Theme.size.body
	entry.TextColor3 = Theme.ink
	entry.PlaceholderColor3 = Theme.subtle
	entry.PlaceholderText = placeholder
	entry.Text = text
	entry.TextXAlignment = Enum.TextXAlignment.Left
	entry.TextTruncate = Enum.TextTruncate.AtEnd
	entry.ClearTextOnFocus = false
	entry.MultiLine = false
	entry.BackgroundColor3 = Theme.paper
	entry.Size = UDim2.new(1, 0, 0, Theme.hit)
	entry.BorderSizePixel = 0
	entry.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = entry
	border(entry)
	padding(entry, Theme.space.sm, 0)
	return entry
end

local function message(parent: Instance, title: string, body: string?, size: number): Frame
	local card = panel(parent, "Mensagem", 8, Theme.panel)
	label(card, title, size + 2, Theme.ink, Theme.strong)
	if body and body ~= "" then label(card, body, size, Theme.subtle) end
	return card
end

local function tabs(parent: Instance, descriptions: { { title: string, fields: { Model.Field } } }, size: number)
	if #descriptions == 0 then return end
	local bar = scroll(parent, "Abas", true)
	bar.Size = UDim2.new(1, 0, 0, Theme.hit + 8)
	list(bar, true, 8)
	local content = surface(parent, "Conteúdo da aba")
	content.AutomaticSize = Enum.AutomaticSize.Y
	content.Size = UDim2.new(1, 0, 0, 0)
	local selectors: { TextButton } = {}
	local function select(index: number)
		for _, child in ipairs(content:GetChildren()) do child:Destroy() end
		list(content, false, 8)
		local description = descriptions[index]
		for _, data in ipairs(description.fields) do field(content, data, size) end
		if #description.fields == 0 then label(content, "Sem dados registrados.", size, Theme.subtle) end
		for i, item in ipairs(selectors) do
			item.BackgroundColor3 = if i == index then Theme.sage else Theme.paper
			item.TextColor3 = if i == index then Theme.onSage else Theme.ink
		end
	end
	for index, item in ipairs(descriptions) do
		local width = math.clamp(#item.title * 8 + 26, 94, 172)
		selectors[index] = button(bar, "Aba" .. index, item.title, function() select(index) end, "secondary", width)
	end
	select(1)
end

return table.freeze({ surface = surface, padding = padding, border = border, list = list, label = label, button = button,
	scroll = scroll, panel = panel, input = input, message = message, field = field, tabs = tabs,
	activate = function(item: GuiButton)
		local handler = handlers[item]
		if handler and item.Interactable then handler() end
	end,
})
