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
; Bot catalog: groups the farms registered in FillFarmMap() into categories and bots.
; A bot can have several variants (for example SoO and SoO Celerity), each variant is one farm.
; Rows of the same bot must stay next to each other.
; Farms missing from this table still show up, under 'Other'.
; Recorded bots and campaigns (src/utilities/RecordedBots.au3) are not in the table: their rows are given to CatalogInit().
#CE ===========================================================================

#include-once
#include <Array.au3>

; Category, bot, variant (empty when the bot has a single variant), farm name as registered in FillFarmMap()
Global Const $BOT_CATALOG_TABLE[][4] = [ _
	['Farms', 'Brightclaw', '', 'Brightclaw'], _
	['Farms', 'CoF', '', 'CoF'], _
	['Farms', 'Corsairs', '', 'Corsairs'], _
	['Farms', 'Dragon Moss', '', 'Dragon Moss'], _
	['Farms', 'Drake Flesh', '', 'Drake Flesh'], _
	['Farms', 'Eden Iris', '', 'Eden Iris'], _
	['Farms', 'Elite Tomes', 'Warrior', 'Elite Tome Warrior'], _
	['Farms', 'Elite Tomes', 'Ranger', 'Elite Tome Ranger'], _
	['Farms', 'Elite Tomes', 'Monk', 'Elite Tome Monk'], _
	['Farms', 'Elite Tomes', 'Necromancer', 'Elite Tome Necromancer'], _
	['Farms', 'Elite Tomes', 'Mesmer', 'Elite Tome Mesmer'], _
	['Farms', 'Elite Tomes', 'Elementalist', 'Elite Tome Elementalist'], _
	['Farms', 'Elite Tomes', 'Assassin', 'Elite Tome Assassin'], _
	['Farms', 'Elite Tomes', 'Ritualist', 'Elite Tome Ritualist'], _
	['Farms', 'Elite Tomes', 'Paragon', 'Elite Tome Paragon'], _
	['Farms', 'Elite Tomes', 'Dervish', 'Elite Tome Dervish'], _
	['Farms', 'Feathers', 'Standard', 'Feathers'], _
	['Farms', 'Feathers', 'Sin', 'Feathers Sin'], _
	['Farms', 'Feathers', 'Sin fast', 'Feathers Sin Fast'], _
	['Farms', 'Focus Hanaku', '', 'Focus Hanaku'], _
	['Farms', 'FoW Tower of Courage', '', 'FoW Tower of Courage'], _
	['Farms', 'Gemstones', 'Standard', 'Gemstones'], _
	['Farms', 'Gemstones', 'No builds', 'Gemstones no builds'], _
	['Farms', 'Gemstones', 'HM', 'Gemstones HM'], _
	['Farms', 'Gemstones', 'HM Grail', 'Gemstones HM Grail'], _
	['Farms', 'Gemstones', 'HM Armor', 'Gemstones HM Armor'], _
	['Farms', 'Gemstones', 'HM Essence', 'Gemstones HM Essence'], _
	['Farms', 'Gemstones', 'HM Grail nb', 'Gemstones HM Grail nb'], _
	['Farms', 'Gemstones', 'HM Armor nb', 'Gemstones HM Armor nb'], _
	['Farms', 'Gemstones', 'HM Essence nb', 'Gemstones HM Essence nb'], _
	['Farms', 'Gemstones', 'Margonite', 'Gemstone Margonite'], _
	['Farms', 'Gemstones', 'Stygian', 'Gemstone Stygian'], _
	['Farms', 'Gemstones', 'Torment', 'Gemstone Torment'], _
	['Farms', 'Jade Brotherhood', '', 'Jade Brotherhood'], _
	['Farms', 'Kappa', '', 'Kappa'], _
	['Farms', 'Kournans', '', 'Kournans'], _
	['Farms', 'Lightbringer', 'Standard', 'Lightbringer'], _
	['Farms', 'Lightbringer', 'With Sunspear', 'Lightbringer & Sunspear'], _
	['Farms', 'Mantids', '', 'Mantids'], _
	['Farms', 'Minotaurs', '', 'Minotaurs'], _
	['Farms', 'Missing Daughter', '', 'Missing Daughter'], _
	['Farms', 'Outcast Halcyon', '', 'Outcast Halcyon'], _
	['Farms', 'Raptors', '', 'Raptors'], _
	['Farms', 'Siege Golems', '', 'Siege Golems'], _
	['Farms', 'Skale Fins', '', 'Skale Fins'], _
	['Farms', 'Skrees', '', 'Skrees'], _
	['Farms', 'Spirit Slaves', 'Standard', 'Spirit Slaves'], _
	['Farms', 'Spirit Slaves', 'Sin', 'Spirit Slaves Sin'], _
	['Farms', 'UW Chamber Traps', '', 'UW Chamber Traps'], _
	['Farms', 'Vaettirs', '', 'Vaettirs'], _
	['Farms', 'Varajar Berserkers', 'Standard', 'Varajar Berserkers'], _
	['Farms', 'Varajar Berserkers', 'Path record', 'Varajar Berserkers Path Record'], _
	['Farms', 'Warden', '', 'Warden Farm'], _
	['Farms', 'Wingstorm', '', 'Wingstorm'], _
	['Farms', 'Zodiac', '', 'Zodiac'], _
	['Missions', 'Deldrimor', '', 'Deldrimor'], _
	['Missions', 'FoW', '', 'FoW'], _
	['Missions', 'Froggy', 'Standard', 'Froggy'], _
	['Missions', 'Froggy', 'No builds', 'Froggy no builds'], _
	['Missions', 'Froggy', 'Hero panels test', 'Froggy Hero Panels Test'], _
	['Missions', 'Glint Challenge', '', 'Glint Challenge'], _
	['Missions', 'Kilroy', '', 'Kilroy'], _
	['Missions', 'Ministerial Commendations', 'Standard', 'Ministerial Commendations'], _
	['Missions', 'Ministerial Commendations', 'Sin', 'Ministerial Com. Sin'], _
	['Missions', 'Ministerial Commendations', 'Sin no builds', 'Ministerial Com. Sin no builds'], _
	['Missions', 'Nexus Challenge', '', 'Nexus Challenge'], _
	['Missions', 'SoO', 'Standard', 'SoO'], _
	['Missions', 'SoO', 'No builds', 'SoO no builds'], _
	['Missions', 'SoO', 'Celerity', 'SoO Celerity'], _
	['Missions', 'SoO', 'Celerity + Armor', 'SoO Celerity + Armor'], _
	['Missions', 'SoO', 'Celerity last level', 'SoO Celerity last level'], _
	['Missions', 'SoO', 'Celerity no builds', 'SoO Celerity no builds'], _
	['Missions', 'SoO', 'Celerity + Armor no builds', 'SoO Celerity + Armor no builds'], _
	['Missions', 'SoO', 'No builds, Celerity last level', 'SoO no builds Celerity last level'], _
	['Missions', 'Sunspear Armor', '', 'Sunspear Armor'], _
	['Missions', 'Tunnels of the Forsaken', 'Standard', 'Tunnels Forsaken'], _
	['Missions', 'Tunnels of the Forsaken', 'Custom', 'Tunnels Forsaken Custom'], _
	['Missions', 'Underworld', 'Standard', 'Underworld'], _
	['Missions', 'Underworld', 'Pantheon', 'UnderworldPantheon'], _
	['Missions', 'Underworld', 'Plains trainer', 'Underworld Plains Trainer'], _
	['Missions', 'Voltaic', 'Standard', 'Voltaic'], _
	['Missions', 'Voltaic', 'No builds', 'Voltaic no builds'], _
	['Missions', 'Voltaic', 'No builds Armor', 'Voltaic no builds Armor'], _
	['Missions', 'Voltaic', 'No builds Celerity', 'Voltaic no builds Celerity'], _
	['Missions', 'Voltaic', 'No builds Grail', 'Voltaic no builds Grail'], _
	['Missions', 'VSF Perma Tank', 'Standard', 'VSF Perma Tank'], _
	['Missions', 'VSF Perma Tank', 'Thommis', 'VSF Perma Tank Thommis'], _
	['Missions', 'War Supply Keiran', '', 'War Supply Keiran'], _
	['Runs', 'Am Fah 600 Spirit Bond', '', 'Am Fah 600 Spirit Bond'], _
	['Runs', 'Barbarous Shore', 'Standard', 'Barbarous Shore'], _
	['Runs', 'Barbarous Shore', 'Full', 'Barbarous Shore Full'], _
	['Runs', 'Boreal', '', 'Boreal'], _
	['Runs', 'Bukdek Byway', '', 'Bukdek Byway'], _
	['Runs', 'NF Q8 Chest Run', '', 'NF Q8 Chest Run'], _
	['Runs', 'Pongmei', 'Standard', 'Pongmei'], _
	['Runs', 'Pongmei', 'Sin', 'Pongmei Sin'], _
	['Runs', 'Rhea''s Crater', '', 'Rhea''s Crater'], _
	['Runs', 'Tasca', '', 'Tasca'], _
	['Runs', 'Wajjun Bazaar', '', 'Wajjun Bazaar'], _
	['Auto', 'Explore (current map)', '', 'Auto Explore'], _
	['Auto', 'Vanquish (current map)', '', 'Auto Vanquish'], _
	['Vanquishes', 'Asuran', '', 'Asuran'], _
	['Vanquishes', 'Blacktide Lahtenda', '', 'Vanquish Blacktide Lahtenda'], _
	['Vanquishes', 'Jokanur Zehlon', '', 'Vanquish Jokanur Zehlon'], _
	['Vanquishes', 'Kurzick Drazach', '', 'Kurzick Drazach'], _
	['Vanquishes', 'Kurzick Ferndale', '', 'Kurzick Ferndale'], _
	['Vanquishes', 'Luxon Mount Qinkai', '', 'LuxonMQ'], _
	['Vanquishes', 'Luxon Silent Surf', '', 'LuxonSS'], _
	['Vanquishes', 'Norn', '', 'Norn'], _
	['Vanquishes', 'Vanguard', '', 'Vanguard'], _
	['Titles', 'Cartographer', 'All campaigns', 'Cartographer'], _
	['Titles', 'Cartographer', 'Prophecies', 'Cartographer Prophecies'], _
	['Titles', 'Cartographer', 'Factions', 'Cartographer Factions'], _
	['Titles', 'Cartographer', 'Nightfall', 'Cartographer Nightfall'], _
	['Titles', 'Cartographer', 'EotN', 'Cartographer EotN'], _
	['Titles', 'Cartographer + Vanquisher', 'All campaigns', 'Cartographer + Vanquish'], _
	['Titles', 'Cartographer + Vanquisher', 'Prophecies', 'Cartographer + Vanquish Prophecies'], _
	['Titles', 'Cartographer + Vanquisher', 'Factions', 'Cartographer + Vanquish Factions'], _
	['Titles', 'Cartographer + Vanquisher', 'Nightfall', 'Cartographer + Vanquish Nightfall'], _
	['Titles', 'Cartographer + Vanquisher', 'EotN', 'Cartographer + Vanquish EotN'], _
	['Titles', 'LDOA', '', 'LDOA'], _
	['Titles', 'Vanquisher', 'All campaigns', 'Vanquisher'], _
	['Titles', 'Vanquisher', 'Prophecies', 'Vanquisher Prophecies'], _
	['Titles', 'Vanquisher', 'Factions', 'Vanquisher Factions'], _
	['Titles', 'Vanquisher', 'Nightfall', 'Vanquisher Nightfall'], _
	['Titles', 'Vanquisher', 'EotN', 'Vanquisher EotN'], _
	['Utilities', 'Buying', 'All', 'Buying All'], _
	['Utilities', 'Buying', 'Bones', 'Buying Bones'], _
	['Utilities', 'Buying', 'Consets', 'Buying Consets'], _
	['Utilities', 'Buying', 'Dust', 'Buying Dust'], _
	['Utilities', 'Buying', 'Feathers', 'Buying Feathers'], _
	['Utilities', 'Buying', 'Granite', 'Buying Granite'], _
	['Utilities', 'Buying', 'Iron', 'Buying Iron'], _
	['Utilities', 'Follower', '', 'Follower'], _
	['Utilities', 'Omni Farm', '', 'Omni Farm'], _
	['Utilities', 'Path Recorder', '', 'Path Recorder'], _
	['Utilities', 'Sell, Salvage, Stash', '', 'Sell, Salvage, Stash'], _
	['Utilities', 'Storage', '', 'Storage'], _
	['Utilities', 'Tonic Spammer', '', 'Tonic Spammer'], _
	['Dev tools', 'Action Recorder', '', 'Action Recorder'], _
	['Dev tools', 'Action Playback', '', 'Action Playback'], _
	['Dev tools', 'Campaign Tests', '', 'Campaign Tests'], _
	['Dev tools', 'Manual Mode', '', 'Manual Mode'], _
	['Dev tools', 'Dump Party Builds', '', 'Dump Party Builds'], _
	['Dev tools', 'Pathing Map Dump', '', 'Pathing Map Dump'], _
	['Dev tools', 'Tests', '', 'Tests'], _
	['Dev tools', 'Test Suite', '', 'Test Suite'] _
]

; Category display order and colour of its name in the bot list:
; Dev tools first (right under the Recent farms), then alphabetical, Other last
Global Const $BOT_CATEGORIES[][2] = [ _
	['Dev tools', 0xA6ACB6], _
	['Auto', 0xD9A6F0], _
	['Campaign', 0x8EC5F0], _
	['Farms', 0xB3A6F0], _
	['Missions', 0x7FD3C6], _
	['Runs', 0xF0B27A], _
	['Titles', 0xE8D27A], _
	['Utilities', 0x8FD4A6], _
	['Vanquishes', 0xF09AA3], _
	['Other', 0xA6ACB6] _
]
Global Const $BOT_CATEGORY_OTHER = 'Other'

; Catalog rows actually available: [category, bot, variant, farm]
Global $catalog_rows[0][4]
; Bots: category, name, first row in $catalog_rows, number of variants
Global $catalog_bot_category[0], $catalog_bot_name[0], $catalog_bot_first[0], $catalog_bot_count[0]
; Farm name -> row index
Global $catalog_farm_row[]


;~ Build the catalog from the table and the extra rows [category, bot, variant, farm] (recorded bots),
;~ keeping only farms that exist in the farm map and adding unlisted farms under 'Other'
Func CatalogInit($farmMap, $extraRows)
	Local $rows[0][4]
	Local $emptyMap[]
	$catalog_farm_row = $emptyMap

	For $i = 0 To UBound($BOT_CATALOG_TABLE) - 1
		Local $farm = $BOT_CATALOG_TABLE[$i][3]
		If Not MapExists($farmMap, $farm) Then ContinueLoop
		If MapExists($catalog_farm_row, $farm) Then ContinueLoop
		CatalogAddRow($rows, $BOT_CATALOG_TABLE[$i][0], $BOT_CATALOG_TABLE[$i][1], $BOT_CATALOG_TABLE[$i][2], $farm)
	Next
	For $i = 0 To UBound($extraRows) - 1
		Local $extraFarm = $extraRows[$i][3]
		If Not MapExists($farmMap, $extraFarm) Then ContinueLoop
		If MapExists($catalog_farm_row, $extraFarm) Then ContinueLoop
		CatalogAddRow($rows, $extraRows[$i][0], $extraRows[$i][1], $extraRows[$i][2], $extraFarm)
	Next

	; Farms registered in FillFarmMap() but not listed in the table
	Local $unlisted[0]
	For $farm In MapKeys($farmMap)
		If Not MapExists($catalog_farm_row, $farm) Then _ArrayAdd($unlisted, $farm)
	Next
	_ArraySort($unlisted)
	For $i = 0 To UBound($unlisted) - 1
		CatalogAddRow($rows, $BOT_CATEGORY_OTHER, $unlisted[$i], '', $unlisted[$i])
	Next
	$catalog_rows = $rows

	; Group consecutive rows of the same bot
	ReDim $catalog_bot_category[0]
	ReDim $catalog_bot_name[0]
	ReDim $catalog_bot_first[0]
	ReDim $catalog_bot_count[0]
	For $i = 0 To UBound($catalog_rows) - 1
		Local $last = UBound($catalog_bot_name) - 1
		If $last >= 0 And $catalog_bot_name[$last] == $catalog_rows[$i][1] And $catalog_bot_category[$last] == $catalog_rows[$i][0] Then
			$catalog_bot_count[$last] += 1
		Else
			_ArrayAdd($catalog_bot_category, $catalog_rows[$i][0])
			_ArrayAdd($catalog_bot_name, $catalog_rows[$i][1])
			_ArrayAdd($catalog_bot_first, $i)
			_ArrayAdd($catalog_bot_count, 1)
		EndIf
	Next
EndFunc


;~ Append one row to the catalog being built
Func CatalogAddRow(ByRef $rows, $category, $bot, $variant, $farm)
	Local $index = UBound($rows)
	ReDim $rows[$index + 1][4]
	$rows[$index][0] = $category
	$rows[$index][1] = $bot
	$rows[$index][2] = $variant
	$rows[$index][3] = $farm
	$catalog_farm_row[$farm] = $index
EndFunc


;~ Index of the bot a farm belongs to, -1 if unknown
Func CatalogBotIndexOfFarm($farm)
	If Not MapExists($catalog_farm_row, $farm) Then Return -1
	Local $row = $catalog_farm_row[$farm]
	For $i = 0 To UBound($catalog_bot_first) - 1
		If $row >= $catalog_bot_first[$i] And $row < $catalog_bot_first[$i] + $catalog_bot_count[$i] Then Return $i
	Next
	Return -1
EndFunc


;~ Human-readable name of a farm: bot name, followed by the variant when the bot has several
Func CatalogDisplayName($farm)
	If Not MapExists($catalog_farm_row, $farm) Then Return $farm
	Local $row = $catalog_farm_row[$farm]
	If $catalog_rows[$row][2] == '' Then Return $catalog_rows[$row][1]
	Return $catalog_rows[$row][1] & ' ' & ChrW(0x00B7) & ' ' & $catalog_rows[$row][2]
EndFunc


;~ Colour used for a category name
Func CatalogCategoryColor($category)
	For $i = 0 To UBound($BOT_CATEGORIES) - 1
		If $BOT_CATEGORIES[$i][0] == $category Then Return $BOT_CATEGORIES[$i][1]
	Next
	Return 0xA6ACB6
EndFunc


;~ True if the bot or one of its variants matches the search text (case-insensitive)
Func CatalogBotMatches($botIndex, $search)
	If $search == '' Then Return True
	If StringInStr($catalog_bot_name[$botIndex], $search) Then Return True
	For $row = $catalog_bot_first[$botIndex] To $catalog_bot_first[$botIndex] + $catalog_bot_count[$botIndex] - 1
		If StringInStr($catalog_rows[$row][2], $search) Or StringInStr($catalog_rows[$row][3], $search) Then Return True
	Next
	Return False
EndFunc
