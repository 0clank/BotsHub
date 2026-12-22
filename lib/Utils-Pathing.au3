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
; Walkable area of the current map, read from the game memory, and pathfinding on it.
;
; The game keeps the walkable ground of a map as trapezoids, one list per plane (ground, bridges, stairs,
; upper levels...). Layout taken from GWCA (GameEntities/Pathing.h, Context/MapContext.h):
;   GameContext +0x14 -> MapContext, MapContext +0x74 -> PathContext, PathContext +0x00 -> MapStaticData,
;   MapStaticData +0x18 -> Array<PathingMap> (buffer, capacity, size, param)
;   PathingMap (0x54 bytes): +0x14 trapezoid count, +0x18 trapezoids, +0x3C portal count, +0x40 portals
;   PathingTrapezoid (0x30 bytes): +0x04 4 neighbours (2 above, 2 below, same plane),
;     +0x18 XTL, XTR, YT, XBL, XBR, YB (floats). Its left and right sides are walls, or portals to other planes.
;   Portal (0x14 bytes): +0x00 its plane (16 bits) and the neighbour plane (16 bits), +0x04 flags (0x4: not
;     used for pathfinding), +0x08 paired portal of the neighbour plane, +0x0C trapezoid count, +0x10 trapezoids
; A plane is only entered from another one through a portal: a roof or a bridge drawn over a street is not
; connected to the street, even though they cover the same spot of the map.
;
; The trapezoids are drawn on a grid of squares. A square gets one cell per plane covering its centre, so a
; square under a bridge has two cells. Cells are linked to the cells of the 4 squares around (and of their
; own square) when the player can walk from one to the other: a chain of trapezoids (neighbours on a plane,
; portals between planes) joins them in the area of the two squares. Paths are searched over the links, cells next to
; walls costing more so paths keep to the middle of corridors,
; and straightened into a few waypoints, each with its plane; the game's own pathing handles the short legs.
; Cells can be blocked for a while (value 2 instead of 1), where the player got stuck: the searches then go
; around them, until PathingUnblockAll.
;
; Cell ids below width * height are the first plane found on each square (0 in $pathing_walkable when the
; square has none), the cells of the other planes of a square come after them.
#CE ===========================================================================

#include-once
#include <FileConstants.au3>

#include 'GWA2.au3'
#include 'Utils.au3'

Global Const $PATHING_CELL_SIZE = 200
; Grid size limit: a search takes about 1 to 2 s when 70000 cells are walkable (maps are mostly walls)
Global Const $PATHING_MAX_CELLS = 90000
Global Const $PATHING_MAX_PLANES = 512
Global Const $PATHING_MAX_TRAPEZOIDS = 200000
Global Const $PATHING_MAX_PORTALS = 50000
Global Const $PATHING_MAX_PORTAL_TRAPEZOIDS = 5000
Global Const $PATHING_MAX_COORDINATE = 150000
; Longest straight leg of a path
Global Const $PATHING_MAX_LEG = 2000
; Links of a cell: 4 squares around, corners in narrow passages, more where planes overlap
Global Const $PATHING_LINK_SLOTS = 16
; Cells this close to a map exit (travel portal) are never walked to, so the player stays on the map
Global Const $PATHING_EXIT_RADIUS = 800
; Exits closer than this to each other are one exit
Global Const $PATHING_SAME_EXIT = 600
; Model file ids of the travel portal props (from GWToolbox, Pathing.cpp IsTravelPortal)
Global Const $PATHING_TRAVEL_PORTAL_MODELS[] = [0x4E6B2, 0x3C5AC, 0xA825, 0xE723, 0x858B, 0x28DA0, 0x1C533, 0x5E77A]
Global Const $PATHING_MAX_PROPS = 100000
; While a map loads, the walkable area in memory is still the one of the map left, or half of it: it is only used once it
; stayed the same for this long, and it is waited for at most this long
Global Const $PATHING_STABLE_MS = 1500
Global Const $PATHING_READ_TIMEOUT_MS = 20000
; Times the grid is built again because the walkable area changed in the meantime
Global Const $PATHING_MAX_BUILDS = 3

Global $pathing_map_id = -1
; Mission outposts have the same map ID as their mission: the map type tells them apart
Global $pathing_map_type = -1
; What the grid was built from, see PathingSignature
Global $pathing_signature = ''
; False when parts of the walkable area could not be read, or when none of its planes are joined
Global $pathing_read_complete = False
Global $pathing_cell = $PATHING_CELL_SIZE
Global $pathing_min_x = 0
Global $pathing_min_y = 0
Global $pathing_width = 0
Global $pathing_height = 0
; Map exits: [n][2] x, y
Global $pathing_exits[0][2]
Global $pathing_exit_cell_count = 0
; Cells: 0 not walkable (no cell), 1 walkable, 2 blocked, 3 next to a map exit (never walked to); square, plane, next cell of the same square (0: none),
; trapezoid containing the centre (or a thin trapezoid only touching the square when not exact)
Global $pathing_cell_count = 0
Global $pathing_walkable[1]
Global $pathing_cell_square[1]
Global $pathing_cell_plane[1]
Global $pathing_cell_next[1]
Global $pathing_cell_trapezoid[1]
Global $pathing_cell_exact[1]
; Cost of walking through a cell (higher next to walls), cell next to a wall or an edge of its plane
Global $pathing_cell_cost[1]
Global $pathing_cell_edge[1]
Global Const $PATHING_COST_EDGE = 4
Global Const $PATHING_COST_NEAR_EDGE = 2
Global Const $PATHING_BUCKETS = 5
; Cells of the chain of the last PathingPathTo carry its stamp
Global $pathing_chain_stamp[1]
Global $pathing_chain_value = 0
; Linked cells of cell c: $pathing_links[c * $PATHING_LINK_SLOTS + k], k below $pathing_degree[c]
Global $pathing_degree[1]
Global $pathing_links[1]
Global $pathing_walkable_count = 0
Global $pathing_link_count = 0
Global $pathing_overlap_count = 0
Global $pathing_planes = 0
Global $pathing_trapezoid_count = 0
Global $pathing_portal_count = 0
; Trapezoids: bottom (lowest y) and top edges, plane, usable; linked trapezoids (neighbours and through portals)
; of trapezoid t: $pathing_trapezoid_links[$pathing_trapezoid_first[t] to $pathing_trapezoid_first[t + 1] - 1]
Global $pathing_trapezoid_lo_y[1], $pathing_trapezoid_lo_left[1], $pathing_trapezoid_lo_right[1]
Global $pathing_trapezoid_hi_y[1], $pathing_trapezoid_hi_left[1], $pathing_trapezoid_hi_right[1]
Global $pathing_trapezoid_plane[1], $pathing_trapezoid_valid[1], $pathing_trapezoid_min_x[1], $pathing_trapezoid_max_x[1]
; Trapezoids met by the last PathingTrapezoidChain carry its stamp
Global $pathing_trapezoid_stamp[1]
Global $pathing_trapezoid_stamp_value = 0
; Trapezoids looked at by one PathingTrapezoidChain at most
Global Const $PATHING_CHAIN_LIMIT = 48
Global $pathing_trapezoid_first[1], $pathing_trapezoid_links[1]
; Last search: cost from the start + 1 (empty or 0: not reached), previous cell, cells in search order
Global $pathing_distance[1]
Global $pathing_parent[1]
Global $pathing_order[1]
Global $pathing_order_count = 0
Global $pathing_search_start = -1
; Cells met by the last PathingCellsWithin carry its stamp
Global $pathing_stamp[1]
Global $pathing_stamp_value = 0


;~ Loads the walkable grid of the current map, unless it is already loaded. Returns True on success.
Func PathingLoadMap($force = False)
	Local $mapID = GetMapID(), $mapType = GetMapType()
	If Not $force And $pathing_map_id == $mapID And $pathing_map_type == $mapType And $pathing_walkable_count > 0 Then Return True
	$pathing_map_id = -1
	$pathing_walkable_count = 0

	Local $trapezoids, $planes, $links, $timer
	For $build = 1 To $PATHING_MAX_BUILDS
		If Not PathingReadLoadedMap($trapezoids, $planes, $links) Then
			Error('Could not read the walkable area of ' & PathingMapName(GetMapID()))
			Return False
		EndIf
		$mapID = GetMapID()
		$mapType = GetMapType()
		$timer = TimerInit()
		PathingBuildGrid($trapezoids, $planes, $links)
		PathingMarkExits(PathingReadExits())
		; Building takes seconds: the map may have finished loading only now
		If PathingSignature() == $pathing_signature Then ExitLoop
		If $build < $PATHING_MAX_BUILDS Then Info('The map was still loading, reading its walkable area again')
	Next
	$pathing_map_id = $mapID
	$pathing_map_type = $mapType
	Info('Walkable area of ' & PathingMapName($mapID) & ': ' & $pathing_trapezoid_count & ' trapezoids on ' & $pathing_planes & ' plane(s), ' _
		& $pathing_portal_count & ' portal(s) between planes, ' & $pathing_width & 'x' & $pathing_height & ' squares of ' & $pathing_cell & ', ' _
		& $pathing_walkable_count & ' walkable cells (' & $pathing_overlap_count & ' over or under another plane), ' & UBound($pathing_exits) _
		& ' map exit(s) kept away from, built in ' & Round(TimerDiff($timer)) & ' ms')
	Return True
EndFunc


;~ Reads the walkable area once the map is loaded: when it no longer changes and is complete. Uses what there is when the
;~ time is up. Returns False when nothing could be read.
Func PathingReadLoadedMap(ByRef $trapezoids, ByRef $planes, ByRef $links)
	Local $timer = TimerInit(), $stableTimer = TimerInit()
	Local $signature = PathingSignature()
	While TimerDiff($timer) < $PATHING_READ_TIMEOUT_MS
		Sleep(250)
		Local $current = PathingSignature()
		If $current == '' Or $current <> $signature Then
			$signature = $current
			$stableTimer = TimerInit()
			ContinueLoop
		EndIf
		If TimerDiff($stableTimer) < $PATHING_STABLE_MS Then ContinueLoop
		$pathing_signature = $signature
		If PathingReadMap($trapezoids, $planes, $links) And $pathing_read_complete Then Return True
		$stableTimer = TimerInit()
	WEnd
	$pathing_signature = PathingSignature()
	If Not PathingReadMap($trapezoids, $planes, $links) Then Return False
	Warn('The walkable area of the map is not complete, some places may not be reached')
	Return True
EndFunc


;~ Tells walkable areas apart: the map, and where the trapezoids and portals of each plane are in memory. Empty while there is none
Func PathingSignature()
	If GetMapType() == $ID_LOADING Then Return ''
	Local $processHandle = GetProcessHandle()
	Local $offset[] = [0, 0x18, 0x14, 0x74, 0, 0x18]
	Local $result = MemoryReadPtr($processHandle, $base_address_ptr, $offset, 'ptr')
	Local $address = Number($result[1])
	$offset[5] = 0x20
	$result = MemoryReadPtr($processHandle, $base_address_ptr, $offset)
	Local $count = Number($result[1])
	If $address == 0 Or $count <= 0 Or $count > $PATHING_MAX_PLANES Then Return ''
	Local $headers = DllStructCreate('dword[' & ($count * 21) & ']')
	If Not PathingReadMemory($processHandle, $address, $headers) Then Return ''
	Local $signature = GetMapID() & '|' & GetMapType() & '|' & $address & '|' & $count
	For $i = 0 To $count - 1
		For $field In StringSplit('6,7,16,17', ',', 2)
			$signature &= '|' & DllStructGetData($headers, 1, $i * 21 + Number($field))
		Next
	Next
	Return $signature
EndFunc


;~ Positions of the map exits (travel portal props): [n][2] x, y. Empty when they cannot be read.
;~ MapContext +0x7C -> PropsContext, +0x194 -> Array<MapProp*>; MapProp +0x20 position, +0x54 -> model info,
;~ model info +0x04 -> model file name (hashed: 2 or 3 wide characters)
Func PathingReadExits()
	Local $empty[0][2]
	Local $processHandle = GetProcessHandle()
	Local $offset[] = [0, 0x18, 0x14, 0x7C, 0x194]
	Local $result = MemoryReadPtr($processHandle, $base_address_ptr, $offset, 'ptr')
	Local $arrayAddress = Number($result[1])
	$offset[4] = 0x19C
	$result = MemoryReadPtr($processHandle, $base_address_ptr, $offset)
	Local $count = Number($result[1])
	If $arrayAddress == 0 Or $count <= 0 Or $count > $PATHING_MAX_PROPS Then
		Debug('Map props not found (address ' & $arrayAddress & ', count ' & $count & '), map exits unknown')
		Return $empty
	EndIf
	Local $pointers = DllStructCreate('dword[' & $count & ']')
	If Not PathingReadMemory($processHandle, $arrayAddress, $pointers) Then Return $empty

	Local $exits[$count][2], $exitCount = 0
	; Model id of each model info, many props share one
	Local $models[]
	Local $prop = DllStructCreate('dword[22]')
	Local $propFloats = DllStructCreate('float[22]', DllStructGetPtr($prop))
	Local $name = DllStructCreate('ushort[4]')
	For $i = 1 To $count
		Local $propAddress = DllStructGetData($pointers, 1, $i)
		If $propAddress == 0 Then ContinueLoop
		If Not PathingReadMemory($processHandle, $propAddress, $prop) Then ContinueLoop
		Local $modelInfo = DllStructGetData($prop, 1, 22)
		If $modelInfo == 0 Then ContinueLoop
		Local $key = String($modelInfo)
		If Not MapExists($models, $key) Then
			$models[$key] = 0
			Local $nameAddress = MemoryRead($processHandle, $modelInfo + 4, 'dword')
			If $nameAddress <> 0 And PathingReadMemory($processHandle, $nameAddress, $name) Then
				$models[$key] = PathingFileHashToId(DllStructGetData($name, 1, 1), DllStructGetData($name, 1, 2), DllStructGetData($name, 1, 3), DllStructGetData($name, 1, 4))
			EndIf
		EndIf
		If Not PathingIsTravelPortalModel($models[$key]) Then ContinueLoop
		$exits[$exitCount][0] = DllStructGetData($propFloats, 1, 9)
		$exits[$exitCount][1] = DllStructGetData($propFloats, 1, 10)
		$exitCount += 1
	Next
	ReDim $exits[$exitCount][2]
	Return $exits
EndFunc


;~ File id of a hashed file name (GWToolbox FileHashToFileId), 0 when it is not one
Func PathingFileHashToId($c0, $c1, $c2, $c3)
	If $c0 <= 0xFF Or $c1 <= 0xFF Then Return 0
	If Not ($c2 == 0 Or ($c2 > 0xFF And $c3 == 0)) Then Return 0
	Return Mod($c0 - 0xFF00FF + $c1 * 0xFF00 + 0x100000000, 0x100000000)
EndFunc


Func PathingIsTravelPortalModel($modelID)
	For $model In $PATHING_TRAVEL_PORTAL_MODELS
		If $model == $modelID Then Return True
	Next
	Return False
EndFunc


;~ Cells around map exits ([n][2] x, y) are made unreachable for good (value 3)
Func PathingMarkExits($exits)
	$pathing_exits = $exits
	$pathing_exit_cell_count = 0
	Local $radius = Ceiling($PATHING_EXIT_RADIUS / $pathing_cell)
	For $i = 0 To UBound($exits) - 1
		Local $x = $exits[$i][0], $y = $exits[$i][1]
		Local $column = Floor(($x - $pathing_min_x) / $pathing_cell), $row = Floor(($y - $pathing_min_y) / $pathing_cell)
		For $r = _Max(0, $row - $radius) To _Min($pathing_height - 1, $row + $radius)
			For $c = _Max(0, $column - $radius) To _Min($pathing_width - 1, $column + $radius)
				Local $square = $r * $pathing_width + $c
				If Not $pathing_walkable[$square] Then ContinueLoop
				Local $cell = $square
				If ComputeDistance($x, $y, PathingCellX($cell), PathingCellY($cell)) > $PATHING_EXIT_RADIUS Then ContinueLoop
				While True
					If $pathing_walkable[$cell] <> 3 Then
						$pathing_walkable[$cell] = 3
						$pathing_exit_cell_count += 1
						$pathing_walkable_count -= 1
					EndIf
					$cell = $pathing_cell_next[$cell]
					If Not $cell Then ExitLoop
				WEnd
			Next
		Next
	Next
EndFunc


;~ Makes the ground around one map exit walkable, to leave the map through it: the exits less than $PATHING_SAME_EXIT away
;~ from the position are no longer avoided. PathingLoadMap(True) closes it again.
Func PathingOpenExit($x, $y)
	Local $closed[UBound($pathing_exits)][2], $count = 0
	For $i = 0 To UBound($pathing_exits) - 1
		If ComputeDistance($x, $y, $pathing_exits[$i][0], $pathing_exits[$i][1]) < $PATHING_SAME_EXIT Then ContinueLoop
		$closed[$count][0] = $pathing_exits[$i][0]
		$closed[$count][1] = $pathing_exits[$i][1]
		$count += 1
	Next
	ReDim $closed[$count][2]
	For $cell = 0 To $pathing_cell_count - 1
		If $pathing_walkable[$cell] == 3 Then
			$pathing_walkable[$cell] = 1
			$pathing_walkable_count += 1
		EndIf
	Next
	PathingMarkExits($closed)
EndFunc


;~ True when a straight walk between two positions passes close to a map exit
Func PathingSegmentNearExit($x0, $y0, $x1, $y1)
	Local $length = ComputeDistance($x0, $y0, $x1, $y1)
	For $i = 0 To UBound($pathing_exits) - 1
		Local $ex = $pathing_exits[$i][0], $ey = $pathing_exits[$i][1]
		Local $ratio = 0
		If $length > 0 Then $ratio = _Max(0, _Min(1, (($ex - $x0) * ($x1 - $x0) + ($ey - $y0) * ($y1 - $y0)) / ($length * $length)))
		If ComputeDistance($ex, $ey, $x0 + ($x1 - $x0) * $ratio, $y0 + ($y1 - $y0) * $ratio) < $PATHING_EXIT_RADIUS Then Return True
	Next
	Return False
EndFunc


;~ Reads the trapezoids of every plane of the current map and how they connect.
;~ $trapezoids: [n][6] XTL, XTR, YT, XBL, XBR, YB; $planes: [n] plane of each; $links: [2 * m] pairs of linked trapezoids.
;~ Returns False when the pathing data cannot be read.
Func PathingReadMap(ByRef $trapezoids, ByRef $planes, ByRef $links)
	$pathing_planes = 0
	$pathing_portal_count = 0
	$pathing_read_complete = False
	Local $processHandle = GetProcessHandle()
	; GameContext -> MapContext -> PathContext -> MapStaticData -> pathing maps array
	Local $offset[] = [0, 0x18, 0x14, 0x74, 0, 0x18]
	Local $result = MemoryReadPtr($processHandle, $base_address_ptr, $offset, 'ptr')
	Local $planesAddress = Number($result[1])
	$offset[5] = 0x20
	$result = MemoryReadPtr($processHandle, $base_address_ptr, $offset)
	Local $planeCount = Number($result[1])
	If $planesAddress == 0 Or $planeCount <= 0 Or $planeCount > $PATHING_MAX_PLANES Then
		Debug('Pathing maps array not found (address ' & $planesAddress & ', count ' & $planeCount & ')')
		Return False
	EndIf

	; Headers of the planes (0x54 bytes = 21 dwords each)
	Local $headers = DllStructCreate('dword[' & ($planeCount * 21) & ']')
	If Not PathingReadMemory($processHandle, $planesAddress, $headers) Then
		Debug('Pathing maps unreadable at ' & $planesAddress)
		Return False
	EndIf
	Local $trapezoidAddress[$planeCount], $trapezoidCount[$planeCount], $firstTrapezoid[$planeCount]
	Local $portalAddress[$planeCount], $portalCount[$planeCount], $firstPortal[$planeCount]
	Local $total = 0, $totalPortals = 0
	For $i = 0 To $planeCount - 1
		Local $header = $i * 21
		$trapezoidCount[$i] = DllStructGetData($headers, 1, $header + 6)
		$trapezoidAddress[$i] = DllStructGetData($headers, 1, $header + 7)
		$portalCount[$i] = DllStructGetData($headers, 1, $header + 16)
		$portalAddress[$i] = DllStructGetData($headers, 1, $header + 17)
		If $trapezoidAddress[$i] == 0 Or $trapezoidCount[$i] > $PATHING_MAX_TRAPEZOIDS Then $trapezoidCount[$i] = 0
		If $portalAddress[$i] == 0 Or $portalCount[$i] > $PATHING_MAX_PORTALS Then $portalCount[$i] = 0
		$firstTrapezoid[$i] = $total
		$firstPortal[$i] = $totalPortals
		$total += $trapezoidCount[$i]
		$totalPortals += $portalCount[$i]
	Next
	If $total == 0 Or $total > $PATHING_MAX_TRAPEZOIDS Then
		Debug('Unexpected trapezoid count: ' & $total)
		Return False
	EndIf
	If $totalPortals > $PATHING_MAX_PORTALS Then
		Debug('Unexpected portal count: ' & $totalPortals & ', planes are not joined')
		For $i = 0 To $planeCount - 1
			$portalCount[$i] = 0
		Next
		$totalPortals = 0
	EndIf

	Local $complete = True
	; Trapezoids and their neighbours on the same plane
	Local $coordinates[$total][6], $plane[$total]
	Local $pairs[4096], $pairCount = 0
	For $i = 0 To $planeCount - 1
		Local $count = $trapezoidCount[$i]
		If $count == 0 Then ContinueLoop
		For $t = 0 To $count - 1
			$plane[$firstTrapezoid[$i] + $t] = $i
		Next
		Local $buffer = DllStructCreate('dword[' & ($count * 12) & ']')
		If Not PathingReadMemory($processHandle, $trapezoidAddress[$i], $buffer) Then
			; Not usable
			$complete = False
			For $t = 0 To $count - 1
				$coordinates[$firstTrapezoid[$i] + $t][0] = $PATHING_MAX_COORDINATE
			Next
			ContinueLoop
		EndIf
		Local $floats = DllStructCreate('float[' & ($count * 12) & ']', DllStructGetPtr($buffer))
		$pathing_planes += 1
		For $t = 0 To $count - 1
			Local $trapezoid = $firstTrapezoid[$i] + $t
			Local $base = $t * 12
			For $j = 0 To 5
				$coordinates[$trapezoid][$j] = DllStructGetData($floats, 1, $base + 7 + $j)
			Next
			For $k = 2 To 5
				Local $neighbour = PathingTrapezoidIndex(DllStructGetData($buffer, 1, $base + $k), $trapezoidAddress[$i], $count)
				If $neighbour > $t Then PathingAddPair($pairs, $pairCount, $trapezoid, $firstTrapezoid[$i] + $neighbour)
			Next
		Next
	Next

	; Portals: the trapezoids along each, and the paired portal on the neighbour plane
	If $totalPortals > 0 Then
		Local $portalTrapezoids[$totalPortals], $portalPair[$totalPortals], $portalUsable[$totalPortals]
		For $i = 0 To $totalPortals - 1
			$portalPair[$i] = -1
			$portalUsable[$i] = False
		Next
		For $i = 0 To $planeCount - 1
			If $portalCount[$i] == 0 Or $trapezoidCount[$i] == 0 Then ContinueLoop
			Local $portals = DllStructCreate('dword[' & ($portalCount[$i] * 5) & ']')
			If Not PathingReadMemory($processHandle, $portalAddress[$i], $portals) Then ContinueLoop
			For $p = 0 To $portalCount[$i] - 1
				Local $portal = $firstPortal[$i] + $p
				Local $field = $p * 5
				If BitAND(DllStructGetData($portals, 1, $field + 2), 0x4) Then ContinueLoop
				Local $neighbourPlane = BitAND(BitShift(DllStructGetData($portals, 1, $field + 1), 16), 0xFFFF)
				Local $pairAddress = DllStructGetData($portals, 1, $field + 3)
				Local $listCount = DllStructGetData($portals, 1, $field + 4)
				Local $listAddress = DllStructGetData($portals, 1, $field + 5)
				If $neighbourPlane < $planeCount And $portalCount[$neighbourPlane] > 0 Then
					Local $pairOffset = $pairAddress - $portalAddress[$neighbourPlane]
					If $pairOffset >= 0 And Mod($pairOffset, 20) == 0 And $pairOffset / 20 < $portalCount[$neighbourPlane] Then
						$portalPair[$portal] = $firstPortal[$neighbourPlane] + $pairOffset / 20
					EndIf
				EndIf
				If $listCount <= 0 Or $listCount > $PATHING_MAX_PORTAL_TRAPEZOIDS Or $listAddress == 0 Then ContinueLoop
				Local $list = DllStructCreate('dword[' & $listCount & ']')
				If Not PathingReadMemory($processHandle, $listAddress, $list) Then ContinueLoop
				Local $own[$listCount], $ownCount = 0
				For $k = 1 To $listCount
					Local $index = PathingTrapezoidIndex(DllStructGetData($list, 1, $k), $trapezoidAddress[$i], $trapezoidCount[$i])
					If $index < 0 Then ContinueLoop
					$own[$ownCount] = $firstTrapezoid[$i] + $index
					$ownCount += 1
				Next
				If $ownCount == 0 Then ContinueLoop
				ReDim $own[$ownCount]
				$portalTrapezoids[$portal] = $own
				$portalUsable[$portal] = True
			Next
		Next
		; Every trapezoid along a portal is linked to every trapezoid along its pair, once per pair of portals
		For $portal = 0 To $totalPortals - 1
			Local $pair = $portalPair[$portal]
			If Not $portalUsable[$portal] Or $pair < 0 Then ContinueLoop
			If Not $portalUsable[$pair] Then ContinueLoop
			If $pair < $portal And $portalPair[$pair] == $portal Then ContinueLoop
			Local $sideA = $portalTrapezoids[$portal], $sideB = $portalTrapezoids[$pair]
			For $a = 0 To UBound($sideA) - 1
				For $b = 0 To UBound($sideB) - 1
					PathingAddPair($pairs, $pairCount, $sideA[$a], $sideB[$b])
				Next
			Next
			$pathing_portal_count += 1
		Next
	EndIf

	If $totalPortals > 0 And $pathing_portal_count == 0 Then $complete = False
	$pathing_read_complete = $complete
	ReDim $pairs[$pairCount]
	$trapezoids = $coordinates
	$planes = $plane
	$links = $pairs
	Return True
EndFunc


;~ Reads process memory into a struct, True on success
Func PathingReadMemory($processHandle, $address, $buffer)
	Local $read = SafeDllCall13($kernel_handle, 'bool', 'ReadProcessMemory', 'handle', $processHandle, 'ptr', $address, 'struct*', $buffer, 'ulong_ptr', DllStructGetSize($buffer), 'ulong_ptr*', 0)
	If @error Or Not IsArray($read) Then Return False
	Return $read[0] <> 0
EndFunc


;~ Index of a trapezoid in a plane's trapezoid array from its address, -1 when it is not in it
Func PathingTrapezoidIndex($address, $arrayAddress, $count)
	If $address == 0 Then Return -1
	Local $offset = $address - $arrayAddress
	If $offset < 0 Or Mod($offset, 0x30) <> 0 Then Return -1
	Local $index = $offset / 0x30
	If $index >= $count Then Return -1
	Return $index
EndFunc


Func PathingAddPair(ByRef $pairs, ByRef $count, $a, $b)
	If $count + 2 > UBound($pairs) Then ReDim $pairs[UBound($pairs) * 2]
	$pairs[$count] = $a
	$pairs[$count + 1] = $b
	$count += 2
EndFunc


;~ Builds the walkable grid from trapezoids ([n][6] array of XTL, XTR, YT, XBL, XBR, YB), their planes ([n], default
;~ all on one plane) and the pairs of linked trapezoids ([2 * m], default: same plane trapezoids sharing a top or bottom edge)
Func PathingBuildGrid(ByRef $trapezoids, $planes = Default, $links = Default)
	Local $count = UBound($trapezoids)
	Local $noExits[0][2]
	$pathing_exits = $noExits
	$pathing_exit_cell_count = 0
	If IsKeyword($planes) Then
		Local $zeros[$count]
		For $i = 0 To $count - 1
			$zeros[$i] = 0
		Next
		$planes = $zeros
	EndIf
	PathingSetTrapezoids($trapezoids, $planes)
	If IsKeyword($links) Then $links = PathingLinkTrapezoids()
	PathingSetTrapezoidLinks($links)

	; Bounds of the walkable area
	Local $minX = 0, $maxX = 0, $minY = 0, $maxY = 0, $first = True
	For $t = 0 To $count - 1
		If Not $pathing_trapezoid_valid[$t] Then ContinueLoop
		Local $left = _Min($pathing_trapezoid_lo_left[$t], $pathing_trapezoid_hi_left[$t])
		Local $right = _Max($pathing_trapezoid_lo_right[$t], $pathing_trapezoid_hi_right[$t])
		If $first Or $left < $minX Then $minX = $left
		If $first Or $right > $maxX Then $maxX = $right
		If $first Or $pathing_trapezoid_lo_y[$t] < $minY Then $minY = $pathing_trapezoid_lo_y[$t]
		If $first Or $pathing_trapezoid_hi_y[$t] > $maxY Then $maxY = $pathing_trapezoid_hi_y[$t]
		$first = False
	Next

	; Bigger squares on big maps, to keep the searches fast
	Local $cell = $PATHING_CELL_SIZE
	While (Floor(($maxX - $minX) / $cell) + 1) * (Floor(($maxY - $minY) / $cell) + 1) > $PATHING_MAX_CELLS
		$cell += 25
	WEnd
	Local $width = Floor(($maxX - $minX) / $cell) + 1
	Local $height = Floor(($maxY - $minY) / $cell) + 1
	Local $squares = $width * $height
	$pathing_cell = $cell
	$pathing_min_x = $minX
	$pathing_min_y = $minY
	$pathing_width = $width
	$pathing_height = $height

	; Cells: one per square and plane covering the square's centre
	Local $capacity = $squares + Ceiling($squares / 8) + 16
	Local $walkable[$capacity], $square[$capacity], $plane[$capacity], $next[$capacity], $trapezoid[$capacity], $exact[$capacity]
	For $s = 0 To $squares - 1
		$walkable[$s] = 0
		$square[$s] = $s
		$next[$s] = 0
	Next
	Local $cellCount = $squares
	For $t = 0 To $count - 1
		If Not $pathing_trapezoid_valid[$t] Then ContinueLoop
		Local $loY = $pathing_trapezoid_lo_y[$t], $hiY = $pathing_trapezoid_hi_y[$t]
		; Flat trapezoids only join the trapezoids around them
		If $hiY - $loY < 0.01 Then ContinueLoop
		Local $loL = $pathing_trapezoid_lo_left[$t], $loR = $pathing_trapezoid_lo_right[$t]
		Local $hiL = $pathing_trapezoid_hi_left[$t], $hiR = $pathing_trapezoid_hi_right[$t]
		Local $p = $pathing_trapezoid_plane[$t]
		Local $marked = 0
		; Rows whose centre line crosses the trapezoid
		Local $firstRow = _Max(0, Ceiling(($loY - $minY) / $cell - 0.5))
		Local $lastRow = _Min($height - 1, Floor(($hiY - $minY) / $cell - 0.5))
		For $row = $firstRow To $lastRow
			Local $y = $minY + ($row + 0.5) * $cell
			Local $ratio = ($y - $loY) / ($hiY - $loY)
			Local $rowLeft = $loL + ($hiL - $loL) * $ratio
			Local $rowRight = $loR + ($hiR - $loR) * $ratio
			Local $firstColumn = _Max(0, Ceiling(($rowLeft - $minX) / $cell - 0.5))
			Local $lastColumn = _Min($width - 1, Floor(($rowRight - $minX) / $cell - 0.5))
			For $column = $firstColumn To $lastColumn
				$marked += 1
				Local $s = $row * $width + $column
				Local $c = PathingFindCell($walkable, $plane, $next, $s, $p)
				If $c == -1 Then
					$c = PathingNewCell($walkable, $square, $plane, $next, $trapezoid, $exact, $cellCount, $s, $p)
				ElseIf $exact[$c] Then
					ContinueLoop
				EndIf
				$trapezoid[$c] = $t
				$exact[$c] = True
			Next
		Next
		; Trapezoids thinner than a square still get the cell of their centre
		If $marked == 0 Then
			Local $centreColumn = _Min($width - 1, _Max(0, Floor((($loL + $loR + $hiL + $hiR) / 4 - $minX) / $cell)))
			Local $centreRow = _Min($height - 1, _Max(0, Floor((($loY + $hiY) / 2 - $minY) / $cell)))
			Local $centre = $centreRow * $width + $centreColumn
			If PathingFindCell($walkable, $plane, $next, $centre, $p) == -1 Then
				Local $thin = PathingNewCell($walkable, $square, $plane, $next, $trapezoid, $exact, $cellCount, $centre, $p)
				$trapezoid[$thin] = $t
				$exact[$thin] = False
			EndIf
		EndIf
	Next
	ReDim $walkable[$cellCount], $square[$cellCount], $plane[$cellCount], $next[$cellCount], $trapezoid[$cellCount], $exact[$cellCount]
	$pathing_cell_count = $cellCount
	$pathing_walkable = $walkable
	$pathing_cell_square = $square
	$pathing_cell_plane = $plane
	$pathing_cell_next = $next
	$pathing_cell_trapezoid = $trapezoid
	$pathing_cell_exact = $exact

	; Links between the cells where the player can walk from one to the other
	Local $degree[$cellCount], $cellLinks[$cellCount * $PATHING_LINK_SLOTS]
	For $c = 0 To $cellCount - 1
		$degree[$c] = 0
	Next
	$pathing_degree = $degree
	$pathing_links = $cellLinks
	$pathing_link_count = 0
	For $s = 0 To $squares - 1
		If Not $walkable[$s] Then ContinueLoop
		Local $column = Mod($s, $width), $row = Floor($s / $width)
		Local $a = $s
		While True
			; Other planes of the same square
			Local $b = $next[$a]
			While $b
				If PathingCellsJoin($a, $b, 0) Then PathingLink($a, $b)
				$b = $next[$b]
			WEnd
			; Square on the right, square above
			For $direction = 1 To 2
				Local $other = $direction == 1 ? $s + 1 : $s + $width
				If $direction == 1 And $column >= $width - 1 Then ContinueLoop
				If $direction == 2 And $row >= $height - 1 Then ContinueLoop
				If Not $walkable[$other] Then ContinueLoop
				$b = $other
				While $b
					If PathingCellsJoin($a, $b, $direction) Then PathingLink($a, $b)
					$b = $next[$b]
				WEnd
			Next
			$a = $next[$a]
			If Not $a Then ExitLoop
		WEnd
	Next

	; Narrow passages
	For $c = 0 To $cellCount - 1
		If $walkable[$c] Then PathingLinkDiagonals($c, False)
	Next
	PathingBridgeGaps()
	$cellCount = $pathing_cell_count
	$walkable = $pathing_walkable

	PathingSetCosts()

	Local $walkableCount = 0
	For $c = 0 To $cellCount - 1
		If $walkable[$c] Then $walkableCount += 1
	Next
	$pathing_walkable_count = $walkableCount
	$pathing_overlap_count = $cellCount - $squares
	Local $stamp[$cellCount], $chainStamp[$cellCount]
	$pathing_stamp = $stamp
	$pathing_chain_stamp = $chainStamp
	$pathing_chain_value = 0
	$pathing_stamp_value = 0
	$pathing_trapezoid_count = $count
	$pathing_search_start = -1
	$pathing_order_count = 0
EndFunc


;~ Cells with less than the 4 squares around linked are next to a wall (or the edge of the map): they cost
;~ $PATHING_COST_EDGE, their linked cells $PATHING_COST_NEAR_EDGE, the others 1
Func PathingSetCosts()
	Local $n = $pathing_cell_count
	Local $edge[$n], $cost[$n]
	For $c = 0 To $n - 1
		$edge[$c] = False
		If Not $pathing_walkable[$c] Then ContinueLoop
		Local $squares = 0, $seen = ''
		Local $base = $c * $PATHING_LINK_SLOTS
		For $k = $base To $base + $pathing_degree[$c] - 1
			Local $square = $pathing_cell_square[$pathing_links[$k]]
			If $square == $pathing_cell_square[$c] Or StringInStr($seen, '|' & $square & '|') Then ContinueLoop
			; The 4 squares around only, not the corners
			If Abs($square - $pathing_cell_square[$c]) <> 1 And Abs($square - $pathing_cell_square[$c]) <> $pathing_width Then ContinueLoop
			$seen &= '|' & $square & '|'
			$squares += 1
		Next
		$edge[$c] = $squares < 4
	Next
	For $c = 0 To $n - 1
		If $edge[$c] Then
			$cost[$c] = $PATHING_COST_EDGE
			ContinueLoop
		EndIf
		$cost[$c] = 1
		$base = $c * $PATHING_LINK_SLOTS
		For $k = $base To $base + $pathing_degree[$c] - 1
			If $edge[$pathing_links[$k]] Then
				$cost[$c] = $PATHING_COST_NEAR_EDGE
				ExitLoop
			EndIf
		Next
	Next
	$pathing_cell_edge = $edge
	$pathing_cell_cost = $cost
EndFunc


;~ Normalised trapezoids: bottom edge at the lowest y, edges from left to right
Func PathingSetTrapezoids(ByRef $trapezoids, ByRef $planes)
	Local $count = UBound($trapezoids)
	Local $loY[$count], $loLeft[$count], $loRight[$count], $hiY[$count], $hiLeft[$count], $hiRight[$count], $plane[$count], $valid[$count]
	For $t = 0 To $count - 1
		$plane[$t] = Number($planes[$t])
		$valid[$t] = True
		For $j = 0 To 5
			; NaN fails the comparison
			If Not (Abs($trapezoids[$t][$j]) < $PATHING_MAX_COORDINATE) Then $valid[$t] = False
		Next
		If Not $valid[$t] Then ContinueLoop
		If $trapezoids[$t][2] >= $trapezoids[$t][5] Then
			$loY[$t] = $trapezoids[$t][5]
			$loLeft[$t] = $trapezoids[$t][3]
			$loRight[$t] = $trapezoids[$t][4]
			$hiY[$t] = $trapezoids[$t][2]
			$hiLeft[$t] = $trapezoids[$t][0]
			$hiRight[$t] = $trapezoids[$t][1]
		Else
			$loY[$t] = $trapezoids[$t][2]
			$loLeft[$t] = $trapezoids[$t][0]
			$loRight[$t] = $trapezoids[$t][1]
			$hiY[$t] = $trapezoids[$t][5]
			$hiLeft[$t] = $trapezoids[$t][3]
			$hiRight[$t] = $trapezoids[$t][4]
		EndIf
		If $loLeft[$t] > $loRight[$t] Then PathingSwap($loLeft[$t], $loRight[$t])
		If $hiLeft[$t] > $hiRight[$t] Then PathingSwap($hiLeft[$t], $hiRight[$t])
	Next
	$pathing_trapezoid_lo_y = $loY
	$pathing_trapezoid_lo_left = $loLeft
	$pathing_trapezoid_lo_right = $loRight
	$pathing_trapezoid_hi_y = $hiY
	$pathing_trapezoid_hi_left = $hiLeft
	$pathing_trapezoid_hi_right = $hiRight
	$pathing_trapezoid_plane = $plane
	$pathing_trapezoid_valid = $valid
	Local $minX[$count], $maxX[$count], $stamp[$count]
	For $t = 0 To $count - 1
		If Not $valid[$t] Then ContinueLoop
		$minX[$t] = _Min($loLeft[$t], $hiLeft[$t])
		$maxX[$t] = _Max($loRight[$t], $hiRight[$t])
	Next
	$pathing_trapezoid_min_x = $minX
	$pathing_trapezoid_max_x = $maxX
	$pathing_trapezoid_stamp = $stamp
	$pathing_trapezoid_stamp_value = 0
EndFunc


;~ Pairs of trapezoids of the same plane sharing a part of a top or bottom edge (for maps not read from the game)
Func PathingLinkTrapezoids()
	Local $count = UBound($pathing_trapezoid_plane)
	Local $pairs[64], $pairCount = 0
	For $a = 0 To $count - 1
		If Not $pathing_trapezoid_valid[$a] Then ContinueLoop
		For $b = 0 To $count - 1
			If $a == $b Or Not $pathing_trapezoid_valid[$b] Or $pathing_trapezoid_plane[$a] <> $pathing_trapezoid_plane[$b] Then ContinueLoop
			If Abs($pathing_trapezoid_hi_y[$a] - $pathing_trapezoid_lo_y[$b]) > 0.5 Then ContinueLoop
			If _Max($pathing_trapezoid_hi_left[$a], $pathing_trapezoid_lo_left[$b]) < _Min($pathing_trapezoid_hi_right[$a], $pathing_trapezoid_lo_right[$b]) - 1 Then
				PathingAddPair($pairs, $pairCount, $a, $b)
			EndIf
		Next
	Next
	ReDim $pairs[$pairCount]
	Return $pairs
EndFunc


;~ Linked trapezoids, both ways, from pairs ([2 * m])
Func PathingSetTrapezoidLinks(ByRef $pairs)
	Local $count = UBound($pathing_trapezoid_plane)
	Local $pairCount = Floor(UBound($pairs) / 2)
	Local $first[$count + 1], $fill[$count + 1]
	For $t = 0 To $count
		$first[$t] = 0
	Next
	For $k = 0 To $pairCount - 1
		Local $a = $pairs[2 * $k], $b = $pairs[2 * $k + 1]
		If $a == $b Or $a < 0 Or $b < 0 Or $a >= $count Or $b >= $count Then ContinueLoop
		$first[$a + 1] += 1
		$first[$b + 1] += 1
	Next
	For $t = 1 To $count
		$first[$t] += $first[$t - 1]
	Next
	Local $list[_Max(1, $first[$count])]
	For $t = 0 To $count
		$fill[$t] = $first[$t]
	Next
	For $k = 0 To $pairCount - 1
		$a = $pairs[2 * $k]
		$b = $pairs[2 * $k + 1]
		If $a == $b Or $a < 0 Or $b < 0 Or $a >= $count Or $b >= $count Then ContinueLoop
		$list[$fill[$a]] = $b
		$fill[$a] += 1
		$list[$fill[$b]] = $a
		$fill[$b] += 1
	Next
	$pathing_trapezoid_first = $first
	$pathing_trapezoid_links = $list
EndFunc


;~ Cell of a square on a plane during the build, -1 when there is none
Func PathingFindCell(ByRef $walkable, ByRef $plane, ByRef $next, $square, $p)
	If Not $walkable[$square] Then Return -1
	Local $c = $square
	While True
		If $plane[$c] == $p Then Return $c
		$c = $next[$c]
		If Not $c Then Return -1
	WEnd
EndFunc


;~ New walkable cell of a square on a plane during the build: the square's first cell, or one chained after it
Func PathingNewCell(ByRef $walkable, ByRef $square, ByRef $plane, ByRef $next, ByRef $trapezoid, ByRef $exact, ByRef $cellCount, $s, $p)
	Local $c = $s
	If $walkable[$s] Then
		If $cellCount >= UBound($walkable) Then
			Local $size = Ceiling($cellCount * 1.5)
			ReDim $walkable[$size], $square[$size], $plane[$size], $next[$size], $trapezoid[$size], $exact[$size]
		EndIf
		$c = $cellCount
		$cellCount += 1
		$next[$c] = $next[$s]
		$next[$s] = $c
	EndIf
	$walkable[$c] = 1
	$square[$c] = $s
	$plane[$c] = $p
	Return $c
EndFunc


Func PathingLink($a, $b)
	If $pathing_degree[$a] >= $PATHING_LINK_SLOTS Or $pathing_degree[$b] >= $PATHING_LINK_SLOTS Then Return
	$pathing_links[$a * $PATHING_LINK_SLOTS + $pathing_degree[$a]] = $b
	$pathing_degree[$a] += 1
	$pathing_links[$b * $PATHING_LINK_SLOTS + $pathing_degree[$b]] = $a
	$pathing_degree[$b] += 1
	$pathing_link_count += 1
EndFunc


;~ True when the player can walk between two cells of the same square ($direction 0) or of the square on the right (1)
;~ or above (2): a chain of linked trapezoids (neighbours on a plane, portals between planes) goes from one centre's
;~ trapezoid to the other's, crossing only edges in the area of the two squares. Walls between the squares, and planes
;~ only joined somewhere else (a bridge over a street), have no such chain; doorways, steps and thresholds thinner
;~ than a square do.
Func PathingCellsJoin($a, $b, $direction)
	Local $ta = $pathing_cell_trapezoid[$a], $tb = $pathing_cell_trapezoid[$b]
	If $ta == $tb Then Return $direction <> 0
	Return PathingSquaresJoin($pathing_cell_square[$a], $ta, $pathing_cell_square[$b], $tb)
EndFunc


;~ True when linked trapezoids lead from a trapezoid in a square to a trapezoid in the same square or one next to it
;~ (corners included), without going further than half a square out of the two squares (not at all for corners)
Func PathingSquaresJoin($squareA, $ta, $squareB, $tb)
	If $ta == $tb Then Return True
	Local $columnA = Mod($squareA, $pathing_width), $rowA = Floor($squareA / $pathing_width)
	Local $columnB = Mod($squareB, $pathing_width), $rowB = Floor($squareB / $pathing_width)
	Local $margin = ($columnA <> $columnB And $rowA <> $rowB) ? 0 : 0.5
	Return PathingTrapezoidChain($ta, $tb, _
		$pathing_min_x + (_Min($columnA, $columnB) - $margin) * $pathing_cell, _
		$pathing_min_y + (_Min($rowA, $rowB) - $margin) * $pathing_cell, _
		$pathing_min_x + (_Max($columnA, $columnB) + 1 + $margin) * $pathing_cell, _
		$pathing_min_y + (_Max($rowA, $rowB) + 1 + $margin) * $pathing_cell)
EndFunc


Func PathingAreLinked($a, $b)
	Local $base = $a * $PATHING_LINK_SLOTS
	For $k = $base To $base + $pathing_degree[$a] - 1
		If $pathing_links[$k] == $b Then Return True
	Next
	Return False
EndFunc


;~ Square next to a square, -1 out of the grid
Func PathingSquareBeside($square, $dx, $dy)
	Local $column = Mod($square, $pathing_width) + $dx, $row = Floor($square / $pathing_width) + $dy
	If $column < 0 Or $row < 0 Or $column >= $pathing_width Or $row >= $pathing_height Then Return -1
	Return $row * $pathing_width + $column
EndFunc


;~ Links a cell with those at the corners of its square when no cell beside both leads there: in a narrow diagonal passage
;~ the walkable squares only touch at their corners. $below: the corners below too, not only those above.
Func PathingLinkDiagonals($a, $below)
	For $dy = ($below ? -1 : 1) To 1 Step 2
		For $dx = -1 To 1 Step 2
			Local $square = PathingSquareBeside($pathing_cell_square[$a], $dx, $dy)
			If $square == -1 Or Not $pathing_walkable[$square] Then ContinueLoop
			Local $b = $square
			While True
				If Not PathingAreLinked($a, $b) Then
					Local $around = False
					For $k = $a * $PATHING_LINK_SLOTS To $a * $PATHING_LINK_SLOTS + $pathing_degree[$a] - 1
						If PathingAreLinked($pathing_links[$k], $b) Then
							$around = True
							ExitLoop
						EndIf
					Next
					If Not $around And PathingSquaresJoin($pathing_cell_square[$a], $pathing_cell_trapezoid[$a], $square, $pathing_cell_trapezoid[$b]) Then PathingLink($a, $b)
				EndIf
				$b = $pathing_cell_next[$b]
				If Not $b Then ExitLoop
			WEnd
		Next
	Next
EndFunc


;~ Passages narrower than a square can miss the centres of all the squares they go through, which cuts off what is
;~ behind them. The squares along the middle of the trapezoids are candidates: the shortest rows of them that join parts
;~ of the grid not joined yet become cells. The others do not, they would only be edges of walls.
Func PathingBridgeGaps()
	; Parts of the grid
	Local $n = $pathing_cell_count
	Local $part[$n], $queue[$n], $parts = 0
	For $c = 0 To $n - 1
		$part[$c] = -1
	Next
	For $c = 0 To $n - 1
		If Not $pathing_walkable[$c] Or $part[$c] <> -1 Then ContinueLoop
		Local $head = 0, $tail = 1
		$queue[0] = $c
		$part[$c] = $parts
		While $head < $tail
			Local $cell = $queue[$head]
			$head += 1
			For $k = $cell * $PATHING_LINK_SLOTS To $cell * $PATHING_LINK_SLOTS + $pathing_degree[$cell] - 1
				If $part[$pathing_links[$k]] <> -1 Then ContinueLoop
				$part[$pathing_links[$k]] = $parts
				$queue[$tail] = $pathing_links[$k]
				$tail += 1
			Next
		WEnd
		$parts += 1
	Next
	If $parts < 2 Then Return 0
	Local $root[$parts]
	For $i = 0 To $parts - 1
		$root[$i] = $i
	Next

	; Candidates: square, trapezoid, next one in the square
	Local $candidates[256][3], $count = 0
	Local $first[$pathing_width * $pathing_height]
	For $s = 0 To UBound($first) - 1
		$first[$s] = -1
	Next
	For $t = 0 To UBound($pathing_trapezoid_plane) - 1
		If Not $pathing_trapezoid_valid[$t] Then ContinueLoop
		Local $loY = $pathing_trapezoid_lo_y[$t], $hiY = $pathing_trapezoid_hi_y[$t]
		If $hiY - $loY < 0.01 Then ContinueLoop
		Local $loX = ($pathing_trapezoid_lo_left[$t] + $pathing_trapezoid_lo_right[$t]) / 2
		Local $hiX = ($pathing_trapezoid_hi_left[$t] + $pathing_trapezoid_hi_right[$t]) / 2
		PathingAddCandidates($candidates, $count, $first, $t, $loX, $loY, $hiX, $hiY)
		If $hiY - $loY < $pathing_cell Then PathingAddCandidates($candidates, $count, $first, $t, _
			($pathing_trapezoid_lo_left[$t] + $pathing_trapezoid_hi_left[$t]) / 2, ($loY + $hiY) / 2, _
			($pathing_trapezoid_lo_right[$t] + $pathing_trapezoid_hi_right[$t]) / 2, ($loY + $hiY) / 2)
	Next
	If $count == 0 Then Return 0

	; From the parts outwards through the candidates: where two parts meet, the candidates in between are kept
	Local $owner[$count], $parent[$count], $keep[$count], $order[$count]
	$head = 0
	$tail = 0
	For $i = 0 To $count - 1
		$owner[$i] = -1
		$parent[$i] = -1
		$keep[$i] = False
		For $dy = -1 To 1
			For $dx = -1 To 1
				Local $square = PathingSquareBeside($candidates[$i][0], $dx, $dy)
				If $square == -1 Or Not $pathing_walkable[$square] Then ContinueLoop
				$cell = $square
				While True
					If $owner[$i] == -1 Or PathingRoot($root, $part[$cell]) <> PathingRoot($root, $owner[$i]) Then
						If PathingSquaresJoin($candidates[$i][0], $candidates[$i][1], $square, $pathing_cell_trapezoid[$cell]) Then
							If $owner[$i] == -1 Then
								$owner[$i] = $part[$cell]
								$order[$tail] = $i
								$tail += 1
							Else
								$root[PathingRoot($root, $part[$cell])] = PathingRoot($root, $owner[$i])
								$keep[$i] = True
							EndIf
						EndIf
					EndIf
					$cell = $pathing_cell_next[$cell]
					If Not $cell Then ExitLoop
				WEnd
			Next
		Next
	Next
	While $head < $tail
		$i = $order[$head]
		$head += 1
		For $dy = -1 To 1
			For $dx = -1 To 1
				$square = PathingSquareBeside($candidates[$i][0], $dx, $dy)
				If $square == -1 Then ContinueLoop
				Local $j = $first[$square]
				While $j <> -1
					If $j <> $i And ($owner[$j] == -1 Or PathingRoot($root, $owner[$j]) <> PathingRoot($root, $owner[$i])) Then
						If PathingSquaresJoin($candidates[$i][0], $candidates[$i][1], $square, $candidates[$j][1]) Then
							If $owner[$j] == -1 Then
								$owner[$j] = $owner[$i]
								$parent[$j] = $i
								$order[$tail] = $j
								$tail += 1
							Else
								$root[PathingRoot($root, $owner[$j])] = PathingRoot($root, $owner[$i])
								Local $ends[2] = [$i, $j]
								For $e = 0 To 1
									Local $end = $ends[$e]
									While $end <> -1
										If $keep[$end] Then ExitLoop
										$keep[$end] = True
										$end = $parent[$end]
									WEnd
								Next
							EndIf
						EndIf
					EndIf
					$j = $candidates[$j][2]
				WEnd
			Next
		Next
	WEnd

	; The kept candidates become cells
	Local $added[$count], $addedCount = 0
	For $i = 0 To $count - 1
		If Not $keep[$i] Then ContinueLoop
		$cell = PathingNewCell($pathing_walkable, $pathing_cell_square, $pathing_cell_plane, $pathing_cell_next, $pathing_cell_trapezoid, _
			$pathing_cell_exact, $pathing_cell_count, $candidates[$i][0], $pathing_trapezoid_plane[$candidates[$i][1]])
		$pathing_cell_trapezoid[$cell] = $candidates[$i][1]
		$pathing_cell_exact[$cell] = False
		$added[$addedCount] = $cell
		$addedCount += 1
	Next
	If $addedCount == 0 Then Return 0
	$n = $pathing_cell_count
	ReDim $pathing_walkable[$n], $pathing_cell_square[$n], $pathing_cell_plane[$n], $pathing_cell_next[$n], $pathing_cell_trapezoid[$n], $pathing_cell_exact[$n]
	Local $oldCount = UBound($pathing_degree)
	ReDim $pathing_degree[$n], $pathing_links[$n * $PATHING_LINK_SLOTS]
	For $c = $oldCount To $n - 1
		$pathing_degree[$c] = 0
	Next
	Local $sides[5][2] = [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]
	For $i = 0 To $addedCount - 1
		For $side = 0 To 4
			$square = PathingSquareBeside($pathing_cell_square[$added[$i]], $sides[$side][0], $sides[$side][1])
			If $square == -1 Or Not $pathing_walkable[$square] Then ContinueLoop
			$cell = $square
			While True
				If $cell <> $added[$i] And Not PathingAreLinked($added[$i], $cell) And PathingCellsJoin($added[$i], $cell, $side) Then PathingLink($added[$i], $cell)
				$cell = $pathing_cell_next[$cell]
				If Not $cell Then ExitLoop
			WEnd
		Next
	Next
	For $i = 0 To $addedCount - 1
		PathingLinkDiagonals($added[$i], True)
	Next
	Return $addedCount
EndFunc


;~ Adds the squares a line inside of a trapezoid goes through, when they have no cell on its plane
Func PathingAddCandidates(ByRef $candidates, ByRef $count, ByRef $first, $t, $x0, $y0, $x1, $y1)
	Local $steps = Ceiling(_Max(Abs($x1 - $x0), Abs($y1 - $y0)) / ($pathing_cell / 4))
	Local $plane = $pathing_trapezoid_plane[$t], $last = -1
	For $i = 0 To $steps
		Local $ratio = $steps == 0 ? 0.5 : $i / $steps
		Local $column = _Min($pathing_width - 1, _Max(0, Floor(($x0 + ($x1 - $x0) * $ratio - $pathing_min_x) / $pathing_cell)))
		Local $row = _Min($pathing_height - 1, _Max(0, Floor(($y0 + ($y1 - $y0) * $ratio - $pathing_min_y) / $pathing_cell)))
		Local $square = $row * $pathing_width + $column
		If $square == $last Then ContinueLoop
		$last = $square
		If PathingFindCell($pathing_walkable, $pathing_cell_plane, $pathing_cell_next, $square, $plane) <> -1 Then ContinueLoop
		Local $known = $first[$square]
		While $known <> -1
			If $pathing_trapezoid_plane[$candidates[$known][1]] == $plane Then ExitLoop
			$known = $candidates[$known][2]
		WEnd
		If $known <> -1 Then ContinueLoop
		If $count >= UBound($candidates) Then ReDim $candidates[2 * $count][3]
		$candidates[$count][0] = $square
		$candidates[$count][1] = $t
		$candidates[$count][2] = $first[$square]
		$first[$square] = $count
		$count += 1
	Next
EndFunc


;~ Part of the grid a part has been joined to
Func PathingRoot(ByRef $root, $i)
	While $root[$i] <> $i
		$root[$i] = $root[$root[$i]]
		$i = $root[$i]
	WEnd
	Return $i
EndFunc


;~ Position to walk to for a cell: [x, y], the centre of its square, or the point of its trapezoid closest to it when the
;~ centre is in a wall (narrow passages)
Func PathingCellPoint($cell)
	Local $x = PathingCellX($cell), $y = PathingCellY($cell)
	Local $point[2] = [$x, $y]
	If $pathing_cell_exact[$cell] Then Return $point
	Local $t = $pathing_cell_trapezoid[$cell]
	Local $loY = $pathing_trapezoid_lo_y[$t], $hiY = $pathing_trapezoid_hi_y[$t]
	If $hiY - $loY < 0.01 Then Return $point
	Local $bestDistance = -1
	For $i = 0 To 8
		Local $py = _Max($loY, _Min($hiY, $y + ($i - 4) * $pathing_cell / 8))
		Local $ratio = ($py - $loY) / ($hiY - $loY)
		Local $left = $pathing_trapezoid_lo_left[$t] + ($pathing_trapezoid_hi_left[$t] - $pathing_trapezoid_lo_left[$t]) * $ratio
		Local $right = $pathing_trapezoid_lo_right[$t] + ($pathing_trapezoid_hi_right[$t] - $pathing_trapezoid_lo_right[$t]) * $ratio
		; A bit off the walls
		Local $margin = _Min(40, ($right - $left) / 2)
		Local $px = _Max($left + $margin, _Min($right - $margin, $x))
		Local $distance = ($px - $x) ^ 2 + ($py - $y) ^ 2
		If $bestDistance >= 0 And $distance >= $bestDistance Then ContinueLoop
		$bestDistance = $distance
		$point[0] = $px
		$point[1] = $py
	Next
	Return $point
EndFunc


;~ True when linked trapezoids lead from $from to $to, each step crossing the edge two trapezoids share (the overlap of
;~ their bounding boxes) inside the rectangle x0..x1, y0..y1
Func PathingTrapezoidChain($from, $to, $x0, $y0, $x1, $y1)
	$pathing_trapezoid_stamp_value += 1
	Local $stamp = $pathing_trapezoid_stamp_value
	Local $queue[$PATHING_CHAIN_LIMIT]
	Local $head = 0, $tail = 1
	$queue[0] = $from
	$pathing_trapezoid_stamp[$from] = $stamp
	While $head < $tail
		Local $t = $queue[$head]
		$head += 1
		For $k = $pathing_trapezoid_first[$t] To $pathing_trapezoid_first[$t + 1] - 1
			Local $n = $pathing_trapezoid_links[$k]
			If $pathing_trapezoid_stamp[$n] == $stamp Or Not $pathing_trapezoid_valid[$n] Then ContinueLoop
			; Shared edge: overlap of the bounding boxes, inside the rectangle
			Local $ex0 = _Max($pathing_trapezoid_min_x[$t], $pathing_trapezoid_min_x[$n])
			Local $ex1 = _Min($pathing_trapezoid_max_x[$t], $pathing_trapezoid_max_x[$n])
			Local $ey0 = _Max($pathing_trapezoid_lo_y[$t], $pathing_trapezoid_lo_y[$n])
			Local $ey1 = _Min($pathing_trapezoid_hi_y[$t], $pathing_trapezoid_hi_y[$n])
			If $ex0 > $ex1 + 1 Or $ey0 > $ey1 + 1 Then ContinueLoop
			If $ex0 > $x1 Or $ex1 < $x0 Or $ey0 > $y1 Or $ey1 < $y0 Then ContinueLoop
			If $n == $to Then Return True
			$pathing_trapezoid_stamp[$n] = $stamp
			If $tail >= $PATHING_CHAIN_LIMIT Then Return False
			$queue[$tail] = $n
			$tail += 1
		Next
	WEnd
	Return False
EndFunc


Func PathingSwap(ByRef $a, ByRef $b)
	Local $temp = $a
	$a = $b
	$b = $temp
EndFunc


Func PathingMapName($mapID)
	If IsMap($MAP_NAMES_FROM_IDS) And MapExists($MAP_NAMES_FROM_IDS, $mapID) Then Return $MAP_NAMES_FROM_IDS[$mapID]
	Return 'map ' & $mapID
EndFunc


;~ Number of cells (squares and their other planes): size of arrays indexed by cell
Func PathingCellCount()
	Return $pathing_cell_count
EndFunc


;~ Cell of a position: the square's first cell when $plane is -1, otherwise its cell on that plane. -1 when there is none.
Func PathingCellAt($x, $y, $plane = -1)
	Local $column = Floor(($x - $pathing_min_x) / $pathing_cell)
	Local $row = Floor(($y - $pathing_min_y) / $pathing_cell)
	If $column < 0 Or $row < 0 Or $column >= $pathing_width Or $row >= $pathing_height Then Return -1
	Local $square = $row * $pathing_width + $column
	If $plane < 0 Then Return $square
	Return PathingCellOnPlane($square, $plane)
EndFunc


;~ Walkable or blocked cell of a square on a plane, -1 when there is none
Func PathingCellOnPlane($square, $plane)
	If $square < 0 Or $square >= $pathing_width * $pathing_height Or Not $pathing_walkable[$square] Then Return -1
	Local $c = $square
	While True
		If $pathing_cell_plane[$c] == $plane Then Return $c
		$c = $pathing_cell_next[$c]
		If Not $c Then Return -1
	WEnd
EndFunc


Func PathingCellSquare($cell)
	Return $pathing_cell_square[$cell]
EndFunc


Func PathingCellPlane($cell)
	Return $pathing_cell_plane[$cell]
EndFunc


Func PathingCellX($cell)
	Return $pathing_min_x + (Mod($pathing_cell_square[$cell], $pathing_width) + 0.5) * $pathing_cell
EndFunc


Func PathingCellY($cell)
	Return $pathing_min_y + (Floor($pathing_cell_square[$cell] / $pathing_width) + 0.5) * $pathing_cell
EndFunc


Func PathingIsWalkable($cell)
	If $cell < 0 Or $cell >= $pathing_cell_count Then Return False
	Return $pathing_walkable[$cell] == 1
EndFunc


;~ Nearest walkable cell of a position, looking up to $maxRadius squares around it, -1 when there is none.
;~ With a plane, cells of that plane first, then any.
Func PathingNearestWalkableCell($x, $y, $maxRadius = 6, $plane = -1)
	Local $best = PathingNearestCellOnPlane($x, $y, $maxRadius, $plane)
	If $best == -1 And $plane >= 0 Then $best = PathingNearestCellOnPlane($x, $y, $maxRadius, -1)
	Return $best
EndFunc


Func PathingNearestCellOnPlane($x, $y, $maxRadius, $plane)
	Local $column = Floor(($x - $pathing_min_x) / $pathing_cell)
	Local $row = Floor(($y - $pathing_min_y) / $pathing_cell)
	Local $best = -1, $bestDistance = 0
	For $radius = 0 To $maxRadius
		For $r = $row - $radius To $row + $radius
			If $r < 0 Or $r >= $pathing_height Then ContinueLoop
			For $c = $column - $radius To $column + $radius
				If $c < 0 Or $c >= $pathing_width Then ContinueLoop
				; Only the ring of this radius
				If Abs($r - $row) <> $radius And Abs($c - $column) <> $radius Then ContinueLoop
				Local $square = $r * $pathing_width + $c
				If Not $pathing_walkable[$square] Then ContinueLoop
				Local $cell = $square
				While True
					If $pathing_walkable[$cell] == 1 And ($plane < 0 Or $pathing_cell_plane[$cell] == $plane) Then
						Local $distance = ComputeDistance($x, $y, PathingCellX($cell), PathingCellY($cell))
						If $best == -1 Or $distance < $bestDistance Then
							$best = $cell
							$bestDistance = $distance
						EndIf
					EndIf
					$cell = $pathing_cell_next[$cell]
					If Not $cell Then ExitLoop
				WEnd
			Next
		Next
		If $best <> -1 Then Return $best
	Next
	Return -1
EndFunc


;~ Walkable cells at most $maxSteps steps away from a start cell along the links, and closer than $maxDistance
;~ in a straight line: what is around the start without going through walls or to other levels
Func PathingCellsWithin($start, $maxSteps, $maxDistance)
	Local $empty[0]
	If Not PathingIsWalkable($start) Then Return $empty
	$pathing_stamp_value += 1
	Local $stamp = $pathing_stamp_value
	Local $width = $pathing_width
	Local $startSquare = $pathing_cell_square[$start]
	Local $startColumn = Mod($startSquare, $width), $startRow = Floor($startSquare / $width)
	Local $radius = $maxDistance / $pathing_cell
	Local $size = 64
	Local $queue[$size], $steps[$size]
	Local $head = 0, $tail = 1
	$queue[0] = $start
	$steps[0] = 0
	$pathing_stamp[$start] = $stamp
	While $head < $tail
		Local $cell = $queue[$head]
		Local $nextSteps = $steps[$head] + 1
		$head += 1
		If $nextSteps > $maxSteps Then ContinueLoop
		Local $base = $cell * $PATHING_LINK_SLOTS
		For $k = $base To $base + $pathing_degree[$cell] - 1
			Local $neighbour = $pathing_links[$k]
			If $pathing_walkable[$neighbour] <> 1 Or $pathing_stamp[$neighbour] == $stamp Then ContinueLoop
			Local $square = $pathing_cell_square[$neighbour]
			If (Mod($square, $width) - $startColumn) ^ 2 + (Floor($square / $width) - $startRow) ^ 2 > $radius * $radius Then ContinueLoop
			$pathing_stamp[$neighbour] = $stamp
			If $tail >= $size Then
				$size *= 2
				ReDim $queue[$size], $steps[$size]
			EndIf
			$queue[$tail] = $neighbour
			$steps[$tail] = $nextSteps
			$tail += 1
		Next
	WEnd
	ReDim $queue[$tail]
	Return $queue
EndFunc


;~ Cells linked to a cell, directly or not, blocked ones included
Func PathingConnectedCells($start)
	Local $empty[0]
	If $start < 0 Or $start >= $pathing_cell_count Or Not $pathing_walkable[$start] Then Return $empty
	Local $n = $pathing_cell_count
	Local $queue[$n], $met[$n]
	Local $head = 0, $tail = 1
	$queue[0] = $start
	$met[$start] = 1
	While $head < $tail
		Local $cell = $queue[$head]
		$head += 1
		Local $base = $cell * $PATHING_LINK_SLOTS
		For $k = $base To $base + $pathing_degree[$cell] - 1
			Local $neighbour = $pathing_links[$k]
			If $met[$neighbour] Then ContinueLoop
			$met[$neighbour] = 1
			$queue[$tail] = $neighbour
			$tail += 1
		Next
	WEnd
	ReDim $queue[$tail]
	Return $queue
EndFunc


;~ Cells of the same plane as a cell, in the squares up to $radius squares around it
Func PathingCellsAround($cell, $radius)
	Local $plane = $pathing_cell_plane[$cell]
	Local $square = $pathing_cell_square[$cell]
	Local $centreColumn = Mod($square, $pathing_width), $centreRow = Floor($square / $pathing_width)
	Local $cells[(2 * $radius + 1) ^ 2], $count = 0
	For $row = _Max(0, $centreRow - $radius) To _Min($pathing_height - 1, $centreRow + $radius)
		For $column = _Max(0, $centreColumn - $radius) To _Min($pathing_width - 1, $centreColumn + $radius)
			Local $c = PathingCellOnPlane($row * $pathing_width + $column, $plane)
			If $c == -1 Then ContinueLoop
			$cells[$count] = $c
			$count += 1
		Next
	Next
	ReDim $cells[$count]
	Return $cells
EndFunc


;~ Blocks a walkable cell: searches no longer go through it, until PathingUnblockAll
Func PathingBlockCell($cell)
	If $cell < 0 Or $cell >= $pathing_cell_count Then Return
	If $pathing_walkable[$cell] == 1 Then $pathing_walkable[$cell] = 2
EndFunc


;~ Makes the blocked cells walkable again, returns how many there were
Func PathingUnblockAll()
	Local $count = 0
	For $i = 0 To $pathing_cell_count - 1
		If $pathing_walkable[$i] == 2 Then
			$pathing_walkable[$i] = 1
			$count += 1
		EndIf
	Next
	Return $count
EndFunc


;~ Search from a cell over the links of walkable cells, cheapest first (Dial's buckets: cells next to walls cost
;~ more, so paths keep to the middle of corridors): fills $pathing_distance (cost + 1), $pathing_parent, $pathing_order
Func PathingSearchFrom($start)
	Local $n = $pathing_cell_count
	Local $distance[$n], $parent[$n], $order[$n], $done[$n]
	Local $count = 0
	; Pushed cells: one chain per bucket (cost modulo $PATHING_BUCKETS), lazily dropped when already done
	Local $size = $n + 16
	Local $entryCell[$size], $entryNext[$size], $entries = 0, $pending = 0
	Local $bucketHead[$PATHING_BUCKETS], $bucketTail[$PATHING_BUCKETS]
	For $b = 0 To $PATHING_BUCKETS - 1
		$bucketHead[$b] = -1
		$bucketTail[$b] = -1
	Next
	If $start >= 0 And $start < $n And $pathing_walkable[$start] == 1 Then
		$distance[$start] = 1
		$parent[$start] = -1
		$entryCell[0] = $start
		$entryNext[0] = -1
		$bucketHead[1] = 0
		$bucketTail[1] = 0
		$entries = 1
		$pending = 1
	EndIf
	Local $current = 1
	While $pending > 0
		Local $bucket = Mod($current, $PATHING_BUCKETS)
		While $bucketHead[$bucket] <> -1
			Local $entry = $bucketHead[$bucket]
			$bucketHead[$bucket] = $entryNext[$entry]
			If $bucketHead[$bucket] == -1 Then $bucketTail[$bucket] = -1
			$pending -= 1
			Local $cell = $entryCell[$entry]
			If $done[$cell] Or $distance[$cell] <> $current Then ContinueLoop
			$done[$cell] = 1
			$order[$count] = $cell
			$count += 1
			Local $base = $cell * $PATHING_LINK_SLOTS
			For $k = $base To $base + $pathing_degree[$cell] - 1
				Local $neighbour = $pathing_links[$k]
				If $pathing_walkable[$neighbour] <> 1 Or $done[$neighbour] Then ContinueLoop
				Local $cost = $current + $pathing_cell_cost[$neighbour]
				If $distance[$neighbour] And $distance[$neighbour] <= $cost Then ContinueLoop
				$distance[$neighbour] = $cost
				$parent[$neighbour] = $cell
				If $entries >= $size Then
					$size *= 2
					ReDim $entryCell[$size], $entryNext[$size]
				EndIf
				Local $target = Mod($cost, $PATHING_BUCKETS)
				$entryCell[$entries] = $neighbour
				$entryNext[$entries] = -1
				If $bucketTail[$target] == -1 Then
					$bucketHead[$target] = $entries
				Else
					$entryNext[$bucketTail[$target]] = $entries
				EndIf
				$bucketTail[$target] = $entries
				$entries += 1
				$pending += 1
			Next
		WEnd
		$current += 1
	WEnd
	$pathing_distance = $distance
	$pathing_parent = $parent
	$pathing_order = $order
	$pathing_order_count = $count
	$pathing_search_start = $start
EndFunc


;~ True when the last search reached the cell
Func PathingIsReached($cell)
	If $cell < 0 Or $cell >= UBound($pathing_distance) Then Return False
	Return $pathing_distance[$cell] > 0
EndFunc


;~ Number of steps from the start of the last search to a reached cell, -1 when not reached
Func PathingStepsTo($cell)
	If Not PathingIsReached($cell) Then Return -1
	Local $steps = 0
	While $pathing_parent[$cell] <> -1
		$steps += 1
		$cell = $pathing_parent[$cell]
	WEnd
	Return $steps
EndFunc


;~ Waypoints from the start of the last search to a reached cell: [n][3] array of x, y, plane (start excluded). Empty when not reached.
Func PathingPathTo($target)
	Local $empty[0][3]
	If Not PathingIsReached($target) Then Return $empty
	; Cells from the start to the target
	Local $length = 0
	Local $cell = $target
	While $cell <> -1
		$length += 1
		$cell = $pathing_parent[$cell]
	WEnd
	Local $chain[$length]
	$cell = $target
	For $i = $length - 1 To 0 Step -1
		$chain[$i] = $cell
		$cell = $pathing_parent[$cell]
	Next
	; Cells of the chain may be next to walls, other cells on a straight leg may not
	$pathing_chain_value += 1
	For $i = 0 To $length - 1
		$pathing_chain_stamp[$chain[$i]] = $pathing_chain_value
	Next
	If $length < 2 Then
		Local $point = PathingCellPoint($target)
		Local $single[1][3] = [[$point[0], $point[1], $pathing_cell_plane[$target]]]
		Return $single
	EndIf

	; Straighten: from each waypoint, go to the furthest cell of the chain in a straight walkable line on the same plane
	Local $points[$length][3], $count = 0
	Local $anchor = 0
	Local $maxLegCells = $PATHING_MAX_LEG / $pathing_cell
	While $anchor < $length - 1
		Local $furthest = $anchor + 1
		While $furthest + 1 < $length
			Local $candidate = $chain[$furthest + 1]
			If PathingCellsDistance($chain[$anchor], $candidate) > $maxLegCells Then ExitLoop
			If Not PathingIsLineWalkable($chain[$anchor], $candidate, True) Then ExitLoop
			$furthest += 1
		WEnd
		Local $point = PathingCellPoint($chain[$furthest])
		$points[$count][0] = $point[0]
		$points[$count][1] = $point[1]
		$points[$count][2] = $pathing_cell_plane[$chain[$furthest]]
		$count += 1
		$anchor = $furthest
	WEnd
	ReDim $points[$count][3]
	Return $points
EndFunc


;~ Distance between two cells, in squares
Func PathingCellsDistance($a, $b)
	Local $squareA = $pathing_cell_square[$a], $squareB = $pathing_cell_square[$b]
	Local $dx = Mod($squareA, $pathing_width) - Mod($squareB, $pathing_width)
	Local $dy = Floor($squareA / $pathing_width) - Floor($squareB / $pathing_width)
	Return Sqrt($dx * $dx + $dy * $dy)
EndFunc


;~ True when the straight line between two cells of the same plane goes through linked walkable cells of that plane.
;~ $offWalls: cells next to a wall are only allowed on the chain of the last PathingPathTo, or next to either end.
Func PathingIsLineWalkable($a, $b, $offWalls = False)
	If $a < 0 Or $b < 0 Or $pathing_cell_plane[$a] <> $pathing_cell_plane[$b] Then Return False
	Local $squareA = $pathing_cell_square[$a], $squareB = $pathing_cell_square[$b]
	Local $x = Mod($squareA, $pathing_width), $y = Floor($squareA / $pathing_width)
	Local $dx = Mod($squareB, $pathing_width) - $x, $dy = Floor($squareB / $pathing_width) - $y
	Local $nx = Abs($dx), $ny = Abs($dy)
	Local $stepX = $dx > 0 ? 1 : -1, $stepY = $dy > 0 ? 1 : -1
	Local $ix = 0, $iy = 0
	Local $cell = $a
	; Square by square, sideways or up/down, whichever line of squares the line crosses first
	While $ix < $nx Or $iy < $ny
		Local $sideways
		If $iy >= $ny Then
			$sideways = True
		ElseIf $ix >= $nx Then
			$sideways = False
		Else
			$sideways = (0.5 + $ix) / $nx < (0.5 + $iy) / $ny
		EndIf
		If $sideways Then
			$x += $stepX
			$ix += 1
		Else
			$y += $stepY
			$iy += 1
		EndIf
		$cell = PathingLinkedCellOn($cell, $y * $pathing_width + $x)
		If $cell == -1 Then Return False
		; Leaving or reaching a cell by a wall goes by the wall
		If $offWalls And $pathing_cell_edge[$cell] And $pathing_chain_stamp[$cell] <> $pathing_chain_value _
			And $ix + $iy > 1 And $ix + $iy < $nx + $ny - 1 Then Return False
	WEnd
	Return $cell == $b
EndFunc


;~ Walkable cell of a square, on the same plane as a cell and linked to it, -1 when there is none
Func PathingLinkedCellOn($cell, $square)
	Local $plane = $pathing_cell_plane[$cell]
	Local $base = $cell * $PATHING_LINK_SLOTS
	For $k = $base To $base + $pathing_degree[$cell] - 1
		Local $neighbour = $pathing_links[$k]
		If $pathing_cell_square[$neighbour] == $square And $pathing_cell_plane[$neighbour] == $plane And $pathing_walkable[$neighbour] == 1 Then Return $neighbour
	Next
	Return -1
EndFunc


;~ Moves to a position on a plane (Move() always aims at the first plane, which on maps with several levels
;~ can be a spot the player cannot get to)
Func PathingMove($x, $y, $plane = 0)
	If Not GetAgentExists(GetMyID()) Then Return False
	DllStructSetData($MOVE_STRUCT, 2, $x)
	DllStructSetData($MOVE_STRUCT, 3, $y)
	DllStructSetData($MOVE_STRUCT, 4, $plane)
	Enqueue($MOVE_STRUCT_PTR, 16)
	; Enqueue copied it: other moves aim at the first plane again
	DllStructSetData($MOVE_STRUCT, 4, 0)
	Return True
EndFunc


;~ Writes the grid as text, north at the top: # walkable, = walkable on several levels, . not walkable, x blocked,
;~ E next to a map exit, @ player. Returns the file path.
Func PathingDumpMap($filePath = '')
	If $filePath == '' Then $filePath = @ScriptDir & '\logs\pathing-' & $pathing_map_id & '.txt'
	Local $me = GetMyAgent()
	Local $playerSquare = PathingCellAt(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'))
	Local $file = FileOpen($filePath, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8_NOBOM)
	If $file == -1 Then
		Error('Could not write ' & $filePath)
		Return ''
	EndIf
	FileWriteLine($file, PathingMapName($pathing_map_id) & ': ' & $pathing_trapezoid_count & ' trapezoids, ' & $pathing_planes & ' plane(s), ' _
		& $pathing_portal_count & ' portal(s), ' & $pathing_width & 'x' & $pathing_height & ' squares of ' & $pathing_cell & ', origin (' _
		& Round($pathing_min_x) & ', ' & Round($pathing_min_y) & '), ' & $pathing_walkable_count & ' cells, ' & $pathing_link_count & ' links, ' _
		& UBound($pathing_exits) & ' map exit(s)')
	For $row = $pathing_height - 1 To 0 Step -1
		Local $line = ''
		For $column = 0 To $pathing_width - 1
			Local $square = $row * $pathing_width + $column
			If $square == $playerSquare Then
				$line &= '@'
				ContinueLoop
			EndIf
			If Not $pathing_walkable[$square] Then
				$line &= '.'
				ContinueLoop
			EndIf
			Local $blocked = False, $exit = False
			Local $levels = 0
			Local $cell = $square
			While True
				$levels += 1
				If $pathing_walkable[$cell] == 2 Then $blocked = True
				If $pathing_walkable[$cell] == 3 Then $exit = True
				$cell = $pathing_cell_next[$cell]
				If Not $cell Then ExitLoop
			WEnd
			If $exit Then
				$line &= 'E'
			ElseIf $blocked Then
				$line &= 'x'
			ElseIf $levels > 1 Then
				$line &= '='
			Else
				$line &= '#'
			EndIf
		Next
		FileWriteLine($file, $line)
	Next
	FileClose($file)
	Return $filePath
EndFunc
