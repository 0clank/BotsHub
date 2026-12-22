#CS ===========================================================================
; Licensed under the Apache License, Version 2.0 (the 'License');
; you may not use this file except in compliance with the License.
; You may obtain a copy of the License at
; http://www.apache.org/licenses/LICENSE-2.0
;
; Unless required by applicable law or agreed to in writing, software
; distributed under the License is distributed on an 'AS IS' BASIS,
; WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
; See the License for the specific language governing permissions and
; limitations under the License.
;
; Completion: what the character has done, read from the game memory (offsets from GWCA):
;
; - WorldContext holds arrays of bits indexed by map ID: areas vanquished, maps unlocked, missions done.
; - WorldContext also holds the explored part of the world map of the current continent, one bit per square
;   of 32 x 32 world map units (3072 x 3072 in game units). Standing in a square uncovers it and the 8
;   squares around it, up to one square outside of the rectangle of the map the player is in.
; - Cartography-Data.au3 tells which squares can be uncovered at all.
#CE ===========================================================================

#include-once
#RequireAdmin

#include 'GWA2.au3'
#include 'Utils.au3'
#include 'Cartography-Data.au3'

Opt('MustDeclareVars', True)

; Arrays of bits of WorldContext, indexed by map ID
Global Const $COMPLETION_MISSIONS			= 0x5CC
Global Const $COMPLETION_MISSIONS_BONUS		= 0x5DC
Global Const $COMPLETION_MISSIONS_HM		= 0x5EC
Global Const $COMPLETION_MISSIONS_BONUS_HM	= 0x5FC
Global Const $COMPLETION_UNLOCKED_MAPS		= 0x60C
Global Const $COMPLETION_VANQUISHED			= 0x83C

; Flags of the area info of a map
Global Const $AREA_FLAG_PVP				= 0x40001
Global Const $AREA_FLAG_NOT_ON_WORLD_MAP	= 0x20
Global Const $AREA_FLAG_VANQUISHABLE		= 0x10000000

; Size of a square of the world map, in world map units, and of a world map unit, in game units
Global Const $CARTOGRAPHY_SQUARE = 32
Global Const $WORLD_MAP_UNIT = 96

; Explored part of the world map, as of the last CartographyRead
Global $cartography_bits = Null
Global $cartography_width = 0
Global $cartography_height = 0
Global $cartography_words = 0
; Continent of the loaded mask and the mask: squares that can be uncovered
Global $cartography_mask_continent = -1
Global $cartography_mask = Null
Global $cartography_mask_x = 0, $cartography_mask_y = 0, $cartography_mask_width = 0, $cartography_mask_height = 0


#Region Bits by map ID
;~ Array of bits of WorldContext, as a struct of dwords; Null when it is empty or cannot be read. @extended: number of dwords
Func CompletionReadBits($arrayOffset, $maxWords = 1024)
	Local $processHandle = GetProcessHandle()
	Local $offset[] = [0, 0x18, 0x2C, $arrayOffset]
	Local $result = MemoryReadPtr($processHandle, $base_address_ptr, $offset)
	Local $address = Number($result[1])
	$offset[3] = $arrayOffset + 8
	$result = MemoryReadPtr($processHandle, $base_address_ptr, $offset)
	Local $words = Number($result[1])
	If $address == 0 Or $words <= 0 Or $words > $maxWords Then Return SetExtended(0, Null)
	Local $bits = DllStructCreate('dword[' & $words & ']')
	Local $read = SafeDllCall13($kernel_handle, 'bool', 'ReadProcessMemory', 'handle', $processHandle, 'ptr', $address, 'struct*', $bits, 'ulong_ptr', DllStructGetSize($bits), 'ulong_ptr*', 0)
	If @error Or Not IsArray($read) Or Not $read[0] Then Return SetExtended(0, Null)
	Return SetExtended($words, $bits)
EndFunc


;~ Bit of a struct of dwords
Func CompletionBit(ByRef $bits, $index)
	If Not IsDllStruct($bits) Or $index < 0 Then Return False
	Local $word = BitShift($index, 5) + 1
	If $word > DllStructGetSize($bits) / 4 Then Return False
	Return BitAND(DllStructGetData($bits, 1, $word), BitShift(1, -BitAND($index, 31))) <> 0
EndFunc


;~ True when the character has vanquished the area
Func IsMapVanquished($mapID)
	Local $bits = CompletionReadBits($COMPLETION_VANQUISHED)
	Return CompletionBit($bits, $mapID)
EndFunc


;~ True when the character can travel to the town or outpost
Func IsMapUnlocked($mapID)
	Local $bits = CompletionReadBits($COMPLETION_UNLOCKED_MAPS)
	Return CompletionBit($bits, $mapID)
EndFunc


;~ True when the mission of the map is done, in normal or hard mode, with its bonus if asked
Func IsMissionCompleted($mapID, $hardMode = False, $bonus = False)
	Local $bits = CompletionReadBits($hardMode ? $COMPLETION_MISSIONS_HM : $COMPLETION_MISSIONS)
	If Not CompletionBit($bits, $mapID) Then Return False
	If Not $bonus Then Return True
	$bits = CompletionReadBits($hardMode ? $COMPLETION_MISSIONS_BONUS_HM : $COMPLETION_MISSIONS_BONUS)
	Return CompletionBit($bits, $mapID)
EndFunc


;~ True when the title is at its last tier
Func IsTitleMaxed($titleIndex)
	Local $tier = GetTitleProgress($titleIndex * 0x2C + 0x08)
	Local $maxTier = GetTitleProgress($titleIndex * 0x2C + 0x20)
	Return $maxTier > 0 And $tier == $maxTier
EndFunc
#EndRegion Bits by map ID


#Region Cartography
;~ Reads the explored part of the world map of the continent the player is on, True on success
Func CartographyRead()
	$cartography_words = 0
	Local $bits = CompletionReadBits(0x5A4, 65536)
	Local $words = @extended
	If $words == 0 Then Return False
	Local $processHandle = GetProcessHandle()
	Local $offset[] = [0, 0x18, 0x2C, 0x5B4]
	Local $result = MemoryReadPtr($processHandle, $base_address_ptr, $offset)
	$cartography_width = Number($result[1])
	$offset[3] = 0x5B8
	$result = MemoryReadPtr($processHandle, $base_address_ptr, $offset)
	$cartography_height = Number($result[1])
	If $cartography_width <= 0 Or $cartography_width > 4096 Or Mod($cartography_width, 32) <> 0 Or $cartography_height <= 0 Or $cartography_height > 4096 Then Return False
	$cartography_bits = $bits
	$cartography_words = $words
	Return True
EndFunc


;~ True when a square of the world map is explored, as of the last CartographyRead
Func CartographyIsExplored($column, $row)
	If $column < 0 Or $row < 0 Or $column >= $cartography_width Or $row >= $cartography_height Then Return False
	Local $word = $row * ($cartography_width / 32) + BitShift($column, 5)
	If $word >= $cartography_words Then Return False
	Return BitAND(DllStructGetData($cartography_bits, 1, $word + 1), BitShift(1, -BitAND($column, 31))) <> 0
EndFunc


;~ Loads the squares of a continent that can be uncovered, False when they are not known
Func CartographyLoadMask($continent)
	If $cartography_mask_continent == $continent Then Return True
	Local $data = CartographyMaskData($continent)
	If Not IsArray($data) Then Return False
	$cartography_mask = DllStructCreate('byte[' & BinaryLen($data[4]) & ']')
	DllStructSetData($cartography_mask, 1, $data[4])
	$cartography_mask_x = $data[0]
	$cartography_mask_y = $data[1]
	$cartography_mask_width = $data[2]
	$cartography_mask_height = $data[3]
	$cartography_mask_continent = $continent
	Return True
EndFunc


;~ True when a square can be uncovered, from the loaded mask
Func CartographyCanUncover($column, $row)
	$column -= $cartography_mask_x
	$row -= $cartography_mask_y
	If $column < 0 Or $row < 0 Or $column >= $cartography_mask_width Or $row >= $cartography_mask_height Then Return False
	Local $bit = $row * $cartography_mask_width + $column
	Return BitAND(DllStructGetData($cartography_mask, 1, BitShift($bit, 3) + 1), BitShift(1, -BitAND($bit, 7))) <> 0
EndFunc


;~ Column of the square a world map position is in
Func CartographyColumn($worldX)
	Return Floor(($worldX + 1 / 64) / $CARTOGRAPHY_SQUARE)
EndFunc


;~ Row of the square a world map position is in
Func CartographyRow($worldY)
	Return Ceiling(($worldY - 1 / 64) / $CARTOGRAPHY_SQUARE) - 1
EndFunc


;~ Rectangle of a map on the world map from its area info: [left, top, right, bottom], zeros when it has none
Func WorldMapRectangle($areaInfo)
	Local $suffix = DllStructGetData($areaInfo, 'icon_start_x') == 0 ? '_dupe' : ''
	Local $rectangle[] = [DllStructGetData($areaInfo, 'icon_start_x' & $suffix), DllStructGetData($areaInfo, 'icon_start_y' & $suffix), _
		DllStructGetData($areaInfo, 'icon_end_x' & $suffix), DllStructGetData($areaInfo, 'icon_end_y' & $suffix)]
	Return $rectangle
EndFunc


;~ Where the origin of the current map is on the world map: [x, y], Null when it cannot be told.
;~ World map position of a game position: x + gameX / 96, y - gameY / 96
Func WorldMapAnchor()
	Local $rectangle = WorldMapRectangle(GetAreaInfoByID(GetMapID()))
	If $rectangle[2] <= $rectangle[0] Or $rectangle[3] <= $rectangle[1] Then Return Null
	Local $processHandle = GetProcessHandle()
	; MapContext +0x04: smallest x, y of the map, +0x0C: largest x, y
	Local $offset[] = [0, 0x18, 0x14, 0x04]
	Local $minX = MemoryReadPtr($processHandle, $base_address_ptr, $offset, 'float')
	$offset[3] = 0x10
	Local $maxY = MemoryReadPtr($processHandle, $base_address_ptr, $offset, 'float')
	If $minX[0] == 0 Or $maxY[0] == 0 Then Return Null
	Local $anchor[] = [$rectangle[0] - $minX[1] / $WORLD_MAP_UNIT, $rectangle[1] + $maxY[1] / $WORLD_MAP_UNIT + 1]
	Return $anchor
EndFunc
#EndRegion Cartography
