local ADDON_NAME = ...

local MAX_SWAP_ATTEMPTS = 12
local pending = {}
local pendingBagItem
local retryScheduled = false
local originalClick
local originalContainerClick
local containerHooked = false
local actionHooked = false
local FlushQueuedSwaps

local Cn = C_Container or {}
local getContainerItemLink = Cn.GetContainerItemLink or GetContainerItemLink
local getInventoryItemLink = GetInventoryItemLink
local getInventoryItemID = GetInventoryItemID
local useContainerItem = Cn.UseContainerItem or UseContainerItem
local getContainerItemInfo = Cn.GetContainerItemInfo or GetContainerItemInfo

local function Print(message)
    local text = "|cff2fd5c5Easy Swap|r " .. message
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(text)
    else
        print(text)
    end
end

local function ItemName(itemID)
    if not itemID then return "item" end
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    return getInfo and getInfo(itemID) or ("item " .. tostring(itemID))
end

local function IsInCombat()
    return (InCombatLockdown and InCombatLockdown())
        or (UnitAffectingCombat and UnitAffectingCombat("player"))
end

local function CanEquipInCombat(slotID)
    return INVSLOTS_EQUIPABLE_IN_COMBAT and INVSLOTS_EQUIPABLE_IN_COMBAT[slotID]
end

local WEAPON_EQUIP_LOCATIONS = {
    INVTYPE_2HWEAPON = true,
    INVTYPE_HOLDABLE = true,
    INVTYPE_RANGED = true,
    INVTYPE_RANGEDRIGHT = true,
    INVTYPE_SHIELD = true,
    INVTYPE_THROWN = true,
    INVTYPE_WEAPON = true,
    INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true,
}

local function LinkForLocation(location)
    if type(location) == "table" then
        local ok, bag, slot = pcall(location.GetBagAndSlot, location)
        if ok and bag ~= nil and slot ~= nil then
            return getContainerItemLink and getContainerItemLink(bag, slot)
        end

        local equipmentOK, equipmentSlot = pcall(location.GetEquipmentSlot, location)
        if equipmentOK and equipmentSlot then
            return getInventoryItemLink and getInventoryItemLink("player", equipmentSlot)
        end
    end

    if EquipmentManager_GetLocationData then
        local ok, data = pcall(EquipmentManager_GetLocationData, location)
        if ok and type(data) == "table" then
            if data.isBags and data.bag ~= nil and data.slot ~= nil then
                return getContainerItemLink and getContainerItemLink(data.bag, data.slot)
            elseif data.isPlayer and data.slot then
                return getInventoryItemLink and getInventoryItemLink("player", data.slot)
            end
        end
    end

    if EquipmentManager_UnpackLocation then
        local ok, player, _, bags, voidStorage, slot, bag =
            pcall(EquipmentManager_UnpackLocation, location)
        if ok then
            if type(voidStorage) ~= "boolean" then
                slot, bag = voidStorage, slot
            end
            if bags and bag ~= nil and slot then
                return getContainerItemLink and getContainerItemLink(bag, slot)
            elseif player and slot then
                return getInventoryItemLink and getInventoryItemLink("player", slot)
            end
        end
    end
end

local function ItemIDForLocation(location)
    if EquipmentManager_GetItemInfoByLocation then
        local ok, itemID = pcall(EquipmentManager_GetItemInfoByLocation, location)
        if ok then return itemID end
    end

    if type(location) == "table" and C_Item and C_Item.GetItemID then
        local ok, itemID = pcall(C_Item.GetItemID, location)
        if ok then return itemID end
    end
end

local function ContainerItemInfo(bagID, slotID)
    if not getContainerItemInfo then return end
    local info = getContainerItemInfo(bagID, slotID)
    if type(info) == "table" then return info end
    if info then
        return {
            itemID = select(10, getContainerItemInfo(bagID, slotID)),
            hyperlink = select(7, getContainerItemInfo(bagID, slotID)),
        }
    end
end

local function IsVisible(frame)
    return frame and frame.IsShown and frame:IsShown()
end

local function IsNormalBagUseContext()
    if IsVisible(MerchantFrame)
        or IsVisible(BankFrame)
        or IsVisible(GuildBankFrame)
        or IsVisible(MailFrame)
        or IsVisible(AuctionFrame)
        or IsVisible(AuctionHouseFrame)
        or IsVisible(TradeFrame)
        or IsVisible(ItemUpgradeFrame)
        or IsVisible(ObliterumForgeFrame)
        or IsVisible(ChallengesKeystoneFrame) then
        return false
    end
    return true
end

local function QueueBagLocation(bagID, slotID)
    local info = ContainerItemInfo(bagID, slotID)
    if not info or not info.itemID or not info.hyperlink then return false end

    local getInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    local equipLoc
    if getInstant then
        equipLoc = select(4, getInstant(info.hyperlink))
    end
    if not equipLoc or equipLoc == "" or WEAPON_EQUIP_LOCATIONS[equipLoc] then
        return false
    end

    pendingBagItem = {
        bagID = bagID,
        slotID = slotID,
        itemID = info.itemID,
        link = info.hyperlink,
        name = ItemName(info.itemID),
        attempts = 0,
        fromBag = true,
    }
    Print(("Queued %s; it will equip when combat ends."):format(pendingBagItem.name))
    return true
end

local function QueueBagItem(button)
    if not IsNormalBagUseContext() or not button.GetBagID or not button.GetID then
        return false
    end
    return QueueBagLocation(button:GetBagID(), button:GetID())
end

local function QueueItemID(itemID)
    if not itemID then return false end

    local getInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    local equipLoc
    if getInstant then
        equipLoc = select(4, getInstant(itemID))
    end
    if not equipLoc or equipLoc == "" or WEAPON_EQUIP_LOCATIONS[equipLoc] then
        return false
    end
    if getInventoryItemID then
        for slotID = 1, 19 do
            if getInventoryItemID("player", slotID) == itemID then
                return false
            end
        end
    end

    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    local fullItemLink = getInfo and select(2, getInfo(itemID))
    if pendingBagItem and (pendingBagItem.link == fullItemLink
        or pendingBagItem.itemID == itemID) then
        return true
    end

    pendingBagItem = {
        itemID = itemID,
        link = fullItemLink,
        name = ItemName(itemID),
        attempts = 0,
    }
    Print(("Queued %s; it will equip when combat ends."):format(pendingBagItem.name))
    return true
end

local function QueueItem(button)
    local flyout = EquipmentFlyoutFrame
    local slotButton = flyout and flyout.button
    if not slotButton or not button or not button.location then return false end

    local slotID = slotButton:GetID()
    if CanEquipInCombat(slotID) then return false end

    local location = button.location
    local specialLocation = EQUIPMENTFLYOUT_FIRST_SPECIAL_LOCATION
    local isUnequip = EQUIPMENTFLYOUT_PLACEINBAGS_LOCATION
        and location == EQUIPMENTFLYOUT_PLACEINBAGS_LOCATION

    if not isUnequip and specialLocation and type(location) == "number"
        and location >= specialLocation then
        return false
    end

    local itemID = not isUnequip and ItemIDForLocation(location) or nil
    pending[slotID] = {
        slotID = slotID,
        location = location,
        link = not isUnequip and LinkForLocation(location) or nil,
        itemID = itemID,
        unequip = isUnequip,
        name = isUnequip and "equipped item" or ItemName(itemID),
        attempts = 0,
    }

    local slotName = slotButton.GetName and slotButton:GetName() or "that slot"
    slotName = slotName:gsub("^Character", ""):gsub("Slot$", ""):gsub("(%l)(%u)", "%1 %2")
    Print(("Queued %s for %s; it will swap when combat ends."):format(
        pending[slotID].name,
        slotName
    ))
    return true
end

local function CurrentSlotMatches(request)
    if request.unequip then
        return getInventoryItemID and not getInventoryItemID("player", request.slotID)
    end

    local currentLink = getInventoryItemLink and getInventoryItemLink("player", request.slotID)
    if request.link and currentLink == request.link then return true end
    if request.link then return false end
    local currentID = getInventoryItemID and getInventoryItemID("player", request.slotID)
    return request.itemID and currentID == request.itemID
end

local function FindCurrentLocation(request)
    if not GetInventoryItemsForSlot then
        return request.location
    end

    local candidates = {}
    GetInventoryItemsForSlot(request.slotID, candidates)

    local firstMatchingID
    for location in pairs(candidates) do
        if location == request.location then
            return location
        end
        local link = LinkForLocation(location)
        if request.link and link == request.link then
            return location
        end
        if not request.link and request.itemID and ItemIDForLocation(location) == request.itemID then
            firstMatchingID = firstMatchingID or location
        end
    end
    return firstMatchingID
end

local function HandsAreBusy()
    if CursorHasItem and CursorHasItem() then return true end
    if UnitCastingInfo and UnitCastingInfo("player") then return true end
    if UnitChannelInfo and UnitChannelInfo("player") then return true end
    return SpellIsTargeting and SpellIsTargeting() and true or false
end

local function LastBagID()
    return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

local function FindPendingBagItem()
    if not pendingBagItem then return end

    local function matches(bagID, slotID)
        local info = ContainerItemInfo(bagID, slotID)
        if not info then return false end
        if pendingBagItem.link and info.hyperlink == pendingBagItem.link then return true end
        return not pendingBagItem.link and info.itemID == pendingBagItem.itemID
    end

    if pendingBagItem.bagID
        and pendingBagItem.slotID
        and matches(pendingBagItem.bagID, pendingBagItem.slotID) then
        return pendingBagItem.bagID, pendingBagItem.slotID
    end

    for bagID = 0, LastBagID() do
        local getNumSlots = Cn.GetContainerNumSlots or GetContainerNumSlots
        local slots = getNumSlots and getNumSlots(bagID) or 0
        for slotID = 1, slots do
            if matches(bagID, slotID) then
                return bagID, slotID
            end
        end
    end
end

local function PendingBagItemIsEquipped()
    if not pendingBagItem or not getInventoryItemID then return false end
    for slotID = 1, 19 do
        if getInventoryItemID("player", slotID) == pendingBagItem.itemID then
            local link = getInventoryItemLink
                and getInventoryItemLink("player", slotID)
            if not pendingBagItem.link or not link or link == pendingBagItem.link then
                return true
            end
        end
    end
    return false
end

local function ScheduleRetry(delay)
    if retryScheduled or not next(pending) and not pendingBagItem then return end
    retryScheduled = true
    C_Timer.After(delay or 0.15, function()
        retryScheduled = false
        FlushQueuedSwaps()
    end)
end

function FlushQueuedSwaps()
    if IsInCombat() or UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    if not next(pending) and not pendingBagItem then return end
    if HandsAreBusy() then
        ScheduleRetry(0.2)
        return
    end

    if pendingBagItem then
        if PendingBagItemIsEquipped()
            and (not pendingBagItem.fromBag or pendingBagItem.attempts > 0) then
            Print(("Equipped %s."):format(pendingBagItem.name))
            pendingBagItem = nil
            ScheduleRetry(0)
            return
        end

        if pendingBagItem.attempts >= MAX_SWAP_ATTEMPTS then
            pendingBagItem = nil
            Print("Stopped retrying the queued bag item because the game did not complete the swap.")
            ScheduleRetry(0)
            return
        end

        local bagID, slotID = FindPendingBagItem()
        if not bagID then
            pendingBagItem = nil
            Print("Could not equip the queued item because it is no longer in your bags.")
            ScheduleRetry(0)
            return
        end

        local info = ContainerItemInfo(bagID, slotID)
        if info and info.isLocked then
            ScheduleRetry(0.2)
            return
        end

        if useContainerItem then
            pendingBagItem.attempts = pendingBagItem.attempts + 1
            useContainerItem(bagID, slotID)
            ScheduleRetry(0.2)
            return
        end

        pendingBagItem = nil
        Print("The native container item API is unavailable; the queued bag swap was cancelled.")
        ScheduleRetry(0)
        return
    end

    local slotID, request = next(pending)
    if slotID then
        if CurrentSlotMatches(request) then
            pending[slotID] = nil
            Print(("%s %s."):format(
                request.unequip and "Unequipped" or "Equipped",
                request.name
            ))
            ScheduleRetry(0)
            return
        end

        if request.attempts >= MAX_SWAP_ATTEMPTS then
            pending[slotID] = nil
            Print(("Stopped retrying %s because the game did not complete the swap."):format(request.name))
            ScheduleRetry(0)
            return
        end

        if IsInventoryItemLocked and IsInventoryItemLocked(slotID) then
            ScheduleRetry(0.2)
            return
        end

        local action
        if request.unequip then
            action = EquipmentManager_UnequipItemInSlot
                and EquipmentManager_UnequipItemInSlot(slotID)
        else
            local location = FindCurrentLocation(request)
            if not location then
                pending[slotID] = nil
                Print(("Could not finish swapping %s because it is no longer available."):format(request.name))
                ScheduleRetry(0)
                return
            end
            if EquipmentManager_EquipItemByLocation then
                action = EquipmentManager_EquipItemByLocation(location, slotID)
            end
        end

        if action and EquipmentManager_RunAction then
            request.attempts = request.attempts + 1
            EquipmentManager_RunAction(action)
            ScheduleRetry(0.2)
            return
        end

        pending[slotID] = nil
        Print("The native equipment API is unavailable; the queued swap was cancelled.")
        ScheduleRetry(0)
        return
    end
end

local function InstallHook()
    local settings = PaperDollItemsFrame and PaperDollItemsFrame.flyoutSettings
    if settings and settings.onClickFunc ~= nil and not settings.EasySwapForeverHooked then
        originalClick = settings.onClickFunc
        settings.onClickFunc = function(button, ...)
            if IsInCombat() and QueueItem(button) then
                return
            end
            return originalClick(button, ...)
        end
        settings.EasySwapForeverHooked = true
    end

    if ContainerFrameItemButton_OnClick and not containerHooked then
        originalContainerClick = ContainerFrameItemButton_OnClick
        ContainerFrameItemButton_OnClick = function(button, mouseButton, ...)
            if IsInCombat()
                and mouseButton == "RightButton"
                and QueueBagItem(button) then
                return
            end
            return originalContainerClick(button, mouseButton, ...)
        end
        containerHooked = true
    end

    if SecureActionButton_OnClick
        and hooksecurefunc
        and not actionHooked then
        actionHooked = true
        hooksecurefunc("SecureActionButton_OnClick", function(button, mouseButton)
            if not IsInCombat()
                or not GetActionInfo
                or not button
                or not (button.action or button.CalculateAction) then
                return
            end

            local action = button.action
            if button.CalculateAction then
                action = button:CalculateAction(mouseButton or "LeftButton") or action
            end
            local actionType, itemID = GetActionInfo(action)
            if actionType == "item" then
                QueueItemID(itemID)
            end
        end)
    end
end

SLASH_EASYSWAPFOREVER1 = "/easyswap"
SLASH_EASYSWAPFOREVER2 = "/esf"
SlashCmdList.EASYSWAPFOREVER = function(message)
    message = (message or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if message == "clear" or message == "cancel" then
        wipe(pending)
        pendingBagItem = nil
        Print("Cleared queued swaps.")
    elseif message == "now" then
        FlushQueuedSwaps()
    elseif next(pending) or pendingBagItem then
        local count = 0
        for _ in pairs(pending) do count = count + 1 end
        if pendingBagItem then count = count + 1 end
        Print(("%d equipment swap%s queued. /esf clear cancels them."):format(
            count, count == 1 and " is" or "s are"
        ))
    else
        Print("No equipment swaps queued. Use /esf clear to cancel a queue.")
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_ALIVE")
frame:RegisterEvent("PLAYER_UNGHOST")
frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:SetScript("OnEvent", function(_, event, addonName)
    if event == "PLAYER_REGEN_ENABLED"
        or event == "PLAYER_ALIVE"
        or event == "PLAYER_UNGHOST"
        or event == "PLAYER_EQUIPMENT_CHANGED"
        or event == "BAG_UPDATE_DELAYED" then
        FlushQueuedSwaps()
        return
    end

    InstallHook()
    if event == "ADDON_LOADED" and addonName == ADDON_NAME then
        frame:UnregisterEvent("ADDON_LOADED")
    end
end)
