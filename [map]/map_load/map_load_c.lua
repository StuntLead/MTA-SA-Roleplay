--[[
* ***********************************************************************************************************************
* Copyright (c) 2016 OwlGaming Community - All Rights Reserved
* All rights reserved. This program and the accompanying materials are private property belongs to OwlGaming Community
* Unauthorized copying of this file, via any medium is strictly prohibited
* Proprietary and confidential
* ***********************************************************************************************************************
]]

local loaded = { removals = { }, objects = { }, blips = { } }

local held_maps = { } -- maps this player has open in the map editor, which shows its own version of them
local edited_removals = { } -- the buildings the map editor has removed for this player, by the editor's own key

local function doRemovalsOverlap( a, b )
	return a[1] == b[1] and getDistanceBetweenPoints3D( a[3], a[4], a[5], b[3], b[4], b[5] ) <= a[2] + b[2]
end

-- Brings buildings back, except those that another map has removed too. The game forgets every removal it finds around
-- a restored building, no matter which map it is from, so those are undone as well and then made again.
local function restoreRemovals( removals )
	local others = { }
	for _, map in pairs( loaded_maps ) do
		for _, removal in pairs( map.removals ) do
			others[ removal ] = true
		end
	end
	for _, edited in pairs( edited_removals ) do
		for _, removal in pairs( edited ) do
			others[ removal ] = true
		end
	end

	local queue, restored = { }, 0
	for _, removal in pairs( removals ) do
		others[ removal ] = nil
		table.insert( queue, removal )
	end
	local count = #queue
	local index = 1
	while queue[ index ] do
		local removal = queue[ index ]
		if restoreWorldModel( unpack( removal ) ) and index <= count then
			restored = restored + 1
		end
		for other in pairs( others ) do
			if doRemovalsOverlap( removal, other ) then
				others[ other ] = nil
				table.insert( queue, other )
			end
		end
		index = index + 1
	end
	for again = count + 1, #queue do
		removeWorldModel( unpack( queue[ again ] ) )
	end
	return restored
end

-- For the map editor: removes buildings for this player only, or brings them back without a list. Each removal has the
-- arguments of removeWorldModel.
function setEditedRemovals( key, removals )
	local before = edited_removals[ key ]
	edited_removals[ key ] = nil
	if before then
		restoreRemovals( before )
	end
	if removals then
		edited_removals[ key ] = removals
		for _, removal in ipairs( removals ) do
			removeWorldModel( unpack( removal ) )
		end
	end
	return true
end

function loadOneObject( obj, loaded, is_test )
	if obj.radius then -- world object removal
		if removeWorldModel ( obj.model, obj.radius, obj.posX, obj.posY, obj.posZ , obj.interior ) then
			if obj.lodModel and tonumber( obj.lodModel ) and obj.lodModel ~= obj.model then
				if removeWorldModel ( obj.lodModel, obj.radius, obj.posX, obj.posY, obj.posZ , obj.interior ) then
					table.insert( loaded.removals, { obj.lodModel, obj.radius, obj.posX, obj.posY, obj.posZ , obj.interior } )
				end
			end
			table.insert( loaded.removals, { obj.model, obj.radius, obj.posX, obj.posY, obj.posZ , obj.interior } )
			if is_test then
				local blip = createBlip ( obj.posX, obj.posY, obj.posZ, 0, 1 )
				if blip then
					table.insert( loaded.blips, blip )
				end
			end
		end
	else
		local created_object = createObject ( obj.model, obj.posX, obj.posY, obj.posZ , obj.rotX, obj.rotY, obj.rotZ )
		if created_object then
			setElementInterior( created_object, obj.interior )
			setElementDimension( created_object, obj.dimension )
			setObjectBreakable( created_object, obj.breakable == 1 )
			setElementCollisionsEnabled ( created_object, obj.collisions ~= 0 )
			if obj.scale and tonumber( obj.scale ) then
				setObjectScale( created_object, obj.scale )
			end
			setElementDoubleSided ( created_object, obj.doublesided == 1 )
			if obj.alpha and tonumber( obj.alpha ) then
				setElementAlpha ( created_object, obj.alpha )
			end
			table.insert( loaded.objects, created_object )
			if is_test then
				local blip = createBlip ( obj.posX, obj.posY, obj.posZ, 0, 1 )
				if blip then
					if obj.interior and obj.interior ~= 0 then
						setElementInterior( blip )
					end
					if obj.dimension and obj.dimension ~= 0 then
						setElementDimension( blip )
					end
					table.insert( loaded.blips, blip )
				end
			end
		end
	end
end

function loadMap( contents, map_id, is_test )
	loaded = { removals = { }, objects = { }, blips = { } }
	if held_maps[ map_id ] then
		return loaded
	end
	
	-- if map is loaded, unload it first.
	if isMapLoaded( map_id ) then
		unloadMap( map_id )
	end
	-- then load it again.
	if contents then
		for _, obj in pairs( contents ) do
			loadOneObject( obj, loaded, is_test )
		end
	end
	loaded_maps[ map_id ] = loaded
	return loaded
end
addEvent( 'maps:loadMap', true )
addEventHandler( 'maps:loadMap', root, loadMap )

function unloadMap( map_id )
	local result = { objects = 0, removals = 0, blips = 0 }
	local loaded_map = isMapLoaded( map_id )
	if loaded_map then
		-- destroy all loaded map objects.
		for index, obj in pairs( loaded_map.objects ) do
			if destroyElement( obj ) then
				result.objects = result.objects + 1
			end
		end
		-- restore all removed world models.
		loaded_maps[ map_id ] = nil
		result.removals = restoreRemovals( loaded_map.removals )
		-- destroy all blips if any.
		for index, blip in pairs( loaded_map.blips ) do
			if destroyElement( blip ) then
				result.blips = result.blips + 1
			end
		end
	end
	return result
end
addEvent( 'maps:unloadMap', true )
addEventHandler( 'maps:unloadMap', root, unloadMap )
	
function isMapLoaded( map_id, is_temp ) 
	if loaded_maps[ map_id ] then
		if is_temp then
			return #loaded_maps[ map_id ].blips > 0 and loaded_maps[ map_id ] or false
		else
			return loaded_maps[ map_id ]
		end
	else
		return false
	end
end

function unloadAllMaps( is_test )
	local result = { }
	for map_id, map in pairs( loaded_maps ) do
		local res = { objects = 0, removals = 0, blips = 0 }
		if is_test then -- only unload testing maps.
			if #map.blips > 0 then -- is a testing map.
				res = unloadMap( map_id )
			end
		else
			res = unloadMap( map_id )
		end
		if res.objects > 0 or res.removals > 0 or res.blips > 0 then
			table.insert( result, res )
		end
	end
	return result
end

function requestServerMaps()
	triggerServerEvent( 'maps:requestServerMaps', localPlayer )
end
addEvent( 'maps:requestServerMaps', true )
addEventHandler( 'maps:requestServerMaps', root, requestServerMaps)

addCommandHandler('loadmaps', function()
	requestServerMaps()
end)

addEventHandler ( "onClientElementDataChange", resourceRoot,
function ( dataName, oldValue )
	if dataName == settings.element_data_name then
		local queue = getElementData( resourceRoot, settings.element_data_name )
		if queue and queue ~= oldValue then
			syncMaps()
		end
	end
end)

function syncMaps()
	local synced_maps = getElementData( resourceRoot, settings.element_data_name )
	if synced_maps then
		-- unload maps first.
		for map_id, _ in pairs( loaded_maps ) do
			if not synced_maps[ map_id ] and isMapLoaded( map_id ) then
				unloadMap( map_id )
			end
		end
		-- load map.
		for map_id, _ in pairs( synced_maps ) do
			if not isMapLoaded( map_id ) and not held_maps[ map_id ] then
				triggerLatentServerEvent( 'maps:requestServerMaps', localPlayer, map_id )
			end
		end
	end
end
addEventHandler( 'onClientResourceStart', resourceRoot, syncMaps )
addEventHandler( 'onClientResourceStop', resourceRoot, function()
	unloadAllMaps(false)
	for key in pairs( edited_removals ) do
		setEditedRemovals( key )
	end
end )

-- For the map editor: hides a map from this player until it is released again.
function holdMap( map_id )
	held_maps[ map_id ] = true
	unloadMap( map_id )
	return true
end

function releaseMap( map_id )
	held_maps[ map_id ] = nil
	syncMaps()
	return true
end

-- Which map an object is from, or nil if it is not from a map.
function getMapOfObject( object )
	for map_id, map in pairs( loaded_maps ) do
		for _, map_object in pairs( map.objects ) do
			if map_object == object then
				return map_id
			end
		end
	end
end
