--[[
Sifter.lua
Author: Michael Joseph Murray aka Starinnia of Lothar(US) aka Lyte of Lothar(US)
Please see license.txt for details.
$Revision: 14 $
$Date: 2009-08-05 04:28:13 +0000 (Wed, 05 Aug 2009) $
1.1.2
contact: codemaster2010 AT gmail DOT com

Copyright (c) 2007-2009 Michael J. Murray aka Starinnia of Lothar
All rights reserved unless otherwise explicitly stated.
]]

--upvalue some often used stuff
local strformat = string.format
local strfind = string.find
local strsplit = strsplit
local tconcat = table.concat

--localization stuff
local warning1 = "Your item cache appears out of date, this is normal if there was a patch recently."
local warning2 = "Type /sifter to query the server for the items."

if GetLocale() == "zhTW" then
	warning1 = "你的暫存物品連結已過期，如果遊戲最近曾經更新，這是正常的。"
	warning2 = "輸入 /sifter 向伺服器查詢物品連結。"	
elseif GetLocale() == "ruRU" then
	warning1 = "Ваш кэш предметов устарел. Это нормально, если недавно был установлен патч."
	warning2 = "Введите /sifter для запроса предметов с сервера."
elseif GetLocale() == "koKR" then
	warning1 = "당신의 아이템 저장소가 만료되었으며, 이것은 최근 패치로 인해 정상적입니다."
	warning2 = "/sifter를 입력하면 아이템에 대해 서버에 요청합니다."
elseif GetLocale() == "zhCN" then
	warning1 = "你的物品缓存已过期,如果最新有游戏补丁这个是正常的."
	warning2 = "输入/sifter向服务器端查询这个物品."
elseif GetLocale() == "deDE" then
	warning1 = "Dein Itemcache scheint nicht aktuell zu sein, dies kommt vor wenn Du einen aktuellen patch eingespielt hast!"
	warning2 = "Gebe /sifter ein, um den Server nach den Items abzufragen!"
end

--function to warn the user of an outdated or nonexistant cache
--this way we can hide tooltip info without the user freaking out
--and without causing an nasty error to appear on the screen
local announcedCache = nil
local function warnCache()
	if not announcedCache then
		if SIFTER_QUERY_FRAME and SIFTER_QUERY_FRAME:IsVisible() then
			return
		else
			announcedCache = true
			ChatFrame1:AddMessage("|cff1eff00Sifter|r: " .. warning1)
			ChatFrame1:AddMessage("|cff1eff00Sifter|r: " .. warning2)
		end
	end
end

--tables relating products to sources and vice-versa
--ore to gems listing
--gems are listed in drop rate order and comma deliminated
local products = {
	--copper ore = malachite, tigerseye, shadowgem
	["2770"] = "774,818,1210",
	--tin ore = moss agate, lesser moonstone, shadowgem, citrine,  jade, aquamarine
	["2771"] = "1206,1705,1210,3864,1529,7909",
	--iron ore = jade, lesser moonstone, citrine, aquamarine, star ruby
	["2772"] = "1529,1705,3864,7909,7910",
	-- mithril ore = star ruby, aquamarine, citrine, blue sapphire, large opal, azerothian diamond, huge emerald
	["3858"] = "7910,7909,3864,12361,12799,12800,12364",
	--thorium ore = star ruby, large opal, huge emerald, azerothian diamond, blue sapphire
	["10620"] = "7910,12799,12364,12800,12361",
	--fel iron ore = flame spessarite, deep peridot, golden draenite, blood garnet, shadow draenite, azure moonstone, noble topaz, living ruby, talasite, star of elune, dawnstone, nightseye
	["23424"] = "21929,23079,23112,23077,23107,23117,23439,23436,23437,23438,23440,23441",
	--adamantite ore = deep peridot, flame spessarite, golden draenite, blood garnet, shadow draenite, azure moonstone, talasite, noble topaz, dawnstone, living ruby, star of elune, nightseye
	["23425"] = "23079,21929,23112,23077,23107,23117,23437,23439,23440,23436,23438,23441",
}

--gem to ore listing
--ores are listed in drop chance order and comma deliminated when needed
local sources = {
	["774"] = "2770",				--malachite from copper ore
	["818"] = "2770",				--tigerseye from copper ore
	["1210"] = "2770,2771",			--shadowgem from copper, tin ore
	["1206"] = "2771",				--moss agate from tin ore
	["1529"] = "2772,2771",			--jade from iron, tin ore
	["1705"] = "2771,2772",			-- lesser moonstone from tin, iron ore
	["3864"] = "2772,3858,2771",	--citrine from iron, mithril, tin ore
	["7909"] = "3858,2771,2772",	--aquamarine from mithril, tin, iron ore
	["7910"] = "3858,10620,2772",	--star ruby from mithril, thorium, iron ore
	["12799"] = "10620,3858",		--large opal from thorium, mithril ore
	["12364"] = "10620,3858",		--huge emerald from thorium, mithril ore
	["12800"] = "10620,3858",		--azerothian diamond from thorium, mithril ore
	["12361"] = "10620,3858",		--blue sapphrie from thorium, mithril ore
	["23079"] = "23424,23425",		--deep peridot from fel iron, adamantite ore
	["21929"] = "23424,23425",		--flame spessarite from fel iron, adamantite ore
	["23112"] = "23424,23425",		--golden draenite from fel iron, adamantite ore
	["23077"] = "23424,23425",		--blood garnet from fel iron, adamantite ore
	["23107"] = "23424,23425",		--shadow draenite from fel iron, adamantite ore
	["23117"] = "23424,23425",		--azure moonstone from fel iron, adamantite ore
	["23437"] = "23425,23424",		--talasite from adamantite, fel iron ore
	["23439"] = "23425,23424",		--noble topaz from adamantite, fel iron ore
	["23440"] = "23425,23424",		--dawnstone from adamantite, fel iron ore
	["23436"] = "23425,23424",		--living ruby from adamantite, fel iron ore
	["23438"] = "23425,23424",		--star of elune from adamantite, fel iron ore
	["23441"] = "23425,23424",		--nightseye from adamantite, fel iron ore
}

local strtable = {}
local function srcHelper(...)
	local name, link, rarity, color
	for i = 1, select("#", ...) do
		local current = select(i, ...)
		if GetItemInfo(current) then --make sure we get a return, otherwise warn out of date cache
			--get the name and rarity for color
			name, link, rarity = GetItemInfo(current)
			color = ITEM_QUALITY_COLORS[rarity].hex
			
			--save the colored name in the table
			strtable[i] = color .. name .. "|r"
		else
			warnCache()
			wipe(strtable)
			return nil
		end
	end
	
	return tconcat(strtable, ", ")
end

local function prdctHelper(...)
	local name, link, rarity, color
	for i = 1, select("#", ...) do
		local current = select(i, ...)
		if GetItemInfo(current) then
			--get the name and rarity for color
			name, link, rarity = GetItemInfo(current)
			color = ITEM_QUALITY_COLORS[rarity].hex
			
			--if the last item then nothing trailing
			--if divisible by 3 then appent a newline char
			--otherwise append a comma and space
			if i == select("#", ...) then
				strtable[i] = color .. name .. "|r"
			elseif i % 3 == 0 then
				strtable[i] = color .. name .. "|r\n"
			else
				strtable[i] = color .. name .. "|r, "
			end
		else
			warnCache()
			wipe(strtable)
			return nil
		end
	end
	
	return tconcat(strtable, "")
end

local getProspectingInfo = setmetatable({}, {
	__index = function(t, k)
		local src = sources[k]
		local prdct = products[k]
		
		if src then
			t[k] = srcHelper(strsplit(",", src))
		else --prdct results delt with here
			--some product lists are 12 items long, far too long for a single line
			--split it up with some \n tokens to make a nicer tooltip
			t[k] = prdctHelper(strsplit(",", prdct))
		end
		
		wipe(strtable)
		return t[k]
	end
})

local function AddProspectingInfo(frame, itemLink)
	local _, _, itemString = strfind(itemLink, "^|c%x+|H(.+)|h%[.+%]")
	if itemString then
		local _, itemID = strsplit(":", itemString)
		if itemID then
			if products[itemID] or sources[itemID] then
				frame:AddLine(getProspectingInfo[itemID])
			end
		end
	end
	
	frame:Show()
end

local function HookIt(tt)
	tt:HookScript("OnTooltipSetItem", function(self, ...)
		local itemLink = select(2, self:GetItem())
		if itemLink and GetItemInfo(itemLink) then
			AddProspectingInfo(self, itemLink)
		end
	end)
end

HookIt(GameTooltip)
HookIt(ItemRefTooltip)
