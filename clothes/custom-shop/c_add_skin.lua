-- "Add new custom skin" in Melina's shop, only for scripters. The server checks everything again.

local WIDTH, HEIGHT = 420, 330
local LABEL_WIDTH, FIELD_LEFT = 100, 115
local YELLOW, RED = { 255, 210, 90 }, { 255, 110, 110 }

local dialog -- while the window is open

local function setMessage(text, color)
	guiSetText(dialog.message, text)
	guiLabelSetColor(dialog.message, unpack(color))
end

local function setBusy(isBusy)
	guiSetEnabled(dialog.add, not isBusy)
	guiSetText(dialog.add, isBusy and "Please wait..." or "Add")
end

local function createField(y, name, maxLength)
	local label = guiCreateLabel(12, y + 4, LABEL_WIDTH, 18, name, false, dialog.window)
	guiSetFont(label, "default-bold-small")
	local field = guiCreateEdit(FIELD_LEFT, y, WIDTH - FIELD_LEFT - 90, 24, "", false, dialog.window)
	guiEditSetMaxLength(field, maxLength)
	return field
end

-- The small picture next to the fields shows the normal skin of this ID.
local function showGameSkin()
	local path = (":account/img/%03d.png"):format(tonumber(guiGetText(dialog.model)) or 999)
	guiStaticImageLoadImage(dialog.image, fileExists(path) and path or ":account/img/nil.png")
end

local function showOwnerField()
	guiSetEnabled(dialog.owner, guiRadioButtonGetSelected(dialog.private))
end

local function submit()
	local isPrivate = guiRadioButtonGetSelected(dialog.private)
	local name, url, owner = guiGetText(dialog.name), guiGetText(dialog.url), guiGetText(dialog.owner)
	local model = tonumber(guiGetText(dialog.model))

	if not name:find("%S") then
		return setMessage("Type a name for the skin.", RED)
	elseif not model then
		return setMessage("Type the ID of the skin that wears this picture, for example 299.", RED)
	elseif not url:find("^%s*https?://.") then
		return setMessage("Paste the link to the picture. It starts with http:// or https://", RED)
	elseif isPrivate and not owner:find("%S") then
		return setMessage("Type the name of the character who can buy it.", RED)
	end

	setBusy(true)
	setMessage("The server downloads the picture...", YELLOW)
	triggerServerEvent("clothes:shop:add", resourceRoot, name, model, url, isPrivate and owner or false)
end

function closeAddSkin()
	if dialog then
		destroyElement(dialog.window)
		dialog = nil
		guiSetInputMode("allow_binds")
		setCustomShopEnabled(true)
	end
end

function openAddSkin()
	closeAddSkin()
	setCustomShopEnabled(false)

	dialog = {}
	dialog.window = guiCreateWindow(0, 0, WIDTH, HEIGHT, "Add new custom skin", false)
	guiWindowSetSizable(dialog.window, false)
	exports.global:centerWindow(dialog.window)

	dialog.name = createField(30, "Name", CustomShop.MAX_NAME_LENGTH)
	dialog.model = createField(62, "Skin ID", 3)
	dialog.url = createField(94, "Picture (URL)", CustomShop.MAX_URL_LENGTH)
	dialog.image = guiCreateStaticImage(WIDTH - 80, 30, 68, 88, ":account/img/nil.png", false, dialog.window)

	local hint = guiCreateLabel(FIELD_LEFT, 121, WIDTH - FIELD_LEFT - 12, 32,
		("PNG or JPG, up to %d x %d and %d MB. It replaces\nthe game's own picture of that skin."):format(CustomShop.MAX_PICTURE_SIDE, CustomShop.MAX_PICTURE_SIDE, CustomShop.MAX_FILE_SIZE / 1024 / 1024), false, dialog.window)
	guiSetFont(hint, "default-small")
	guiLabelSetColor(hint, 170, 170, 170)

	local label = guiCreateLabel(12, 164, LABEL_WIDTH, 18, "Who can buy it", false, dialog.window)
	guiSetFont(label, "default-bold-small")
	dialog.public = guiCreateRadioButton(FIELD_LEFT, 162, 290, 20, ("Everyone, for $%d"):format(CustomShop.PUBLIC_PRICE), false, dialog.window)
	dialog.private = guiCreateRadioButton(FIELD_LEFT, 186, 290, 20, ("Only one player, for $%d. Character name:"):format(CustomShop.PRIVATE_PRICE), false, dialog.window)
	guiRadioButtonSetSelected(dialog.public, true)
	dialog.owner = guiCreateEdit(FIELD_LEFT, 210, WIDTH - FIELD_LEFT - 90, 24, "", false, dialog.window)
	guiEditSetMaxLength(dialog.owner, CustomShop.MAX_NAME_LENGTH)
	guiSetEnabled(dialog.owner, false)

	dialog.message = guiCreateLabel(12, 243, WIDTH - 24, 34, "", false, dialog.window)
	guiLabelSetHorizontalAlign(dialog.message, "center", true)
	guiLabelSetVerticalAlign(dialog.message, "center")

	dialog.add = guiCreateButton(12, 284, 194, 32, "Add", false, dialog.window)
	dialog.cancel = guiCreateButton(214, 284, 194, 32, "Cancel", false, dialog.window)

	addEventHandler("onClientGUIChanged", dialog.model, showGameSkin, false)
	addEventHandler("onClientGUIClick", dialog.public, showOwnerField, false)
	addEventHandler("onClientGUIClick", dialog.private, showOwnerField, false)
	addEventHandler("onClientGUIClick", dialog.add, submit, false)
	addEventHandler("onClientGUIClick", dialog.cancel, closeAddSkin, false)
	guiSetInputMode("no_binds_when_editing")
end

addEvent("clothes:shop:added", true)
addEventHandler("clothes:shop:added", resourceRoot, function(isDone, text)
	if isDone then
		outputChatBox(text, 0, 255, 0)
		return closeAddSkin()
	end
	if not dialog then
		return outputChatBox(text, 255, 0, 0)
	end
	setBusy(false)
	setMessage(text, RED)
end, false)
