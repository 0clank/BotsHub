#CS ===========================================================================
; Author: caustic-kronos
; Copyright 2025 caustic-kronos
;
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
#CE ===========================================================================

#include-once
#include '../../lib/Utils.au3'

Global $shared_loot_keep_farmed_greens = False
Global $shared_loot_skip_green_weapons = False
Global $shared_loot_keep_bought_materials = False
Global $shared_loot_gold_value_alert = ''
Global $shared_loot_passage_scroll_inventory_character = 'A R U Intelligence'
Global Const $shared_loot_keeper_armor_structs[] = [ _
	$STRUCT_ALL_RUNES_SUPERIOR_VIGOR, _
	$STRUCT_ALL_RUNES_MAJOR_VIGOR, _
	$STRUCT_MESMER_INSIGNIAS_PRODIGYS, _
	$STRUCT_RITUALIST_INSIGNIAS_SHAMANS _
]


Func SharedLootShouldKeepItem($item)
	If Not SharedLootIsKeeper($item) Then Return False
	SharedLootFlagGoldValueKeeper($item)
	Return True
EndFunc

;~ Keys are the one drop a dungeon cannot run without, so they ignore every loot rule
Func SharedLootIsKey($item)
	Return DllStructGetData($item, 'Type') == $ID_TYPE_KEY Or IsKey(DllStructGetData($item, 'ModelID'))
EndFunc


;~ Lockpicks are keys too, so they must not count as the boss key
Func SharedLootHasDungeonKey()
	For $bagIndex = 1 To $bags_count
		Local $bagSize = DllStructGetData(GetBag($bagIndex), 'Slots')
		For $slot = 1 To $bagSize
			Local $item = GetItemBySlot($bagIndex, $slot)
			If Not SharedLootIsKey($item) Then ContinueLoop
			If DllStructGetData($item, 'ModelID') == $ID_LOCKPICK Then ContinueLoop
			Return True
		Next
	Next
	Return False
EndFunc


;~ A key can roll a step away from the kill, so walk back over the spot until it is in the bag
Func SharedLootCollectDungeonKey($x, $y, $context)
	If SharedLootHasDungeonKey() Then Return True
	Warn($context & ': no dungeon key in the bag yet, walking back over the kill spot')
	Local $deadlock = TimerInit()
	While TimerDiff($deadlock) < 20000
		If SharedLootCollectNearbyKey() Then Return True
		MoveTo($x, $y)
		PickUpItems()
		RandomSleep(500)
	WEnd
	Error($context & ': dungeon key still missing after walking back, the run will stall at the door')
	Return False
EndFunc


;~ The key drops a moment after the boss dies, so wait for it instead of trusting one sweep
Func SharedLootCollectNearbyKey()
	Local $agents = GetAgentArray($ID_AGENT_TYPE_ITEM)
	For $agent In $agents
		Local $item = GetItemByAgentID(DllStructGetData($agent, 'ID'))
		If Not SharedLootIsKey($item) Then ContinueLoop
		If DllStructGetData($item, 'ModelID') == $ID_LOCKPICK Then ContinueLoop
		Info('Walking to the dungeon key at (' & Round(DllStructGetData($agent, 'X')) & ', ' & Round(DllStructGetData($agent, 'Y')) & ')')
		PickUpItem($item)
		Return SharedLootHasDungeonKey()
	Next
	Return False
EndFunc


;~ Kept items whose merchant value is a multiple of 100 are collector material (x00 GV)
Func SharedLootFlagGoldValueKeeper($item)
	Local $value = DllStructGetData($item, 'Value')
	If $value < 100 Or Mod($value, 100) <> 0 Then Return
	Local $typeName = $WEAPON_NAMES_FROM_TYPES[DllStructGetData($item, 'Type')]
	If $typeName == Null Then $typeName = 'Item'
	$shared_loot_gold_value_alert = $value & ' GV keeper: ' & $typeName & ' q' & GetItemReq($item) & ' (model ' & DllStructGetData($item, 'ModelID') & ')'
	Info($shared_loot_gold_value_alert)
EndFunc


;~ Cockatrice staves are always old school, so 20/20 is what makes them worth a slot at every requirement
Func SharedLootIsCockatriceStaff($item)
	If DllStructGetData($item, 'Type') <> $ID_TYPE_STAFF Then Return False
	If IsInscribable($item) Then Return False
	Local $req = GetItemReq($item)
	If $req < 9 Or $req > 13 Then Return False
	If Not StringInStr(GetItemName($item), 'Cockatrice') Then Return False
	Local $modStruct = GetModStruct($item)
	If Not $modStruct Then Return False
	Local $hasHct20 = SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HCT_IDENTIFIER) Or StringInStr($modStruct, $STRUCT_MOD_HCT_20) > 0
	Local $hasHsr20 = SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HSR_IDENTIFIER) Or StringInStr($modStruct, $STRUCT_MOD_HSR_20) > 0
	If Not ($hasHct20 And $hasHsr20) Then Return False
	Info('Cockatrice staff keeper: ' & GetItemName($item) & ' req ' & $req)
	Return True
EndFunc


;~ Nightmare spears only drop from the chests the Underworld and Fissure of Woe runs open, and
;~ only the q13 ones are worth a slot
Func SharedLootIsNightmareSpear($item)
	If DllStructGetData($item, 'Type') <> $ID_TYPE_SPEAR Then Return False
	Local $req = GetItemReq($item)
	If $req <> 13 Then Return False
	If Not StringInStr(GetItemName($item), 'Nightmare Spear') Then Return False
	Info('Nightmare spear keeper: ' & GetItemName($item) & ' req ' & $req)
	Return True
EndFunc


;~ The buying farms fill the bag with materials, so storing them would empty the bag they just paid for
Func SharedLootIsBoughtMaterial($item)
	Local $modelID = DllStructGetData($item, 'ModelID')
	Return $modelID == $ID_BONE Or $modelID == $ID_PILE_OF_GLITTERING_DUST Or $modelID == $ID_FEATHER Or $modelID == $ID_GRANITE_SLAB Or $modelID == $ID_IRON_INGOT
EndFunc


;~ The Underworld and Fissure of Woe runs enter the map with UseScroll, so that character has to
;~ keep both passage scrolls in its bag
Func SharedLootKeepsPassageScroll($item)
	Local $scrollID = DllStructGetData($item, 'ModelID')
	If $scrollID <> $ID_UW_SCROLL And $scrollID <> $ID_FOW_SCROLL Then Return False
	Local $characterName = GetCharacterName()
	If $characterName == '' Then $characterName = GetPlayerName(GetMyAgent())
	Local $keep = $characterName = $shared_loot_passage_scroll_inventory_character
	Info('Passage scroll ' & $scrollID & ': character "' & $characterName & '", keeping=' & $keep)
	Return $keep
EndFunc


Func SharedLootIsKeeper($item)
	Local $itemID = DllStructGetData($item, 'ModelID')

	If IsTome($itemID) Then Return $itemID == $ID_DERVISH_ELITETOME
	If IsArmorSalvageItem($item) Then Return SharedLootIsKeepableArmor($item)
	If SharedLootIsCockatriceStaff($item) Then Return True
	If SharedLootIsNightmareSpear($item) Then Return True
	If Not IsWeapon($item) Then Return False

	Local $itemType = DllStructGetData($item, 'type')
	Local $req = GetItemReq($item)

	;~ The loot tab ticks decide which spear mods and inscriptions are worth a slot
	If $itemType == $ID_TYPE_SPEAR And ContainsValuableUpgrades($item) Then Return True

	;~ A q8 focus or shield only reveals its max stat once identified, so an unidentified one is kept instead of sold unseen
	If $req == 8 And Not IsIdentified($item) Then
		Switch $itemType
			Case $ID_TYPE_OFFHAND, $ID_TYPE_SHIELD
				Return True
		EndSwitch
	EndIf

	Local $modStruct = GetModStruct($item)
	If Not $modStruct Then Return False

	;~ Unicorn's Wrath wands share a model ID with a rare shield, so the rare weapon list would keep every one
	If $itemType == $ID_TYPE_WAND Then
		Switch $itemID
			Case $ID_UNICORNS_WRATH_DOMINATION_MAGIC, $ID_UNICORNS_WRATH_FAST_CASTING, $ID_UNICORNS_WRATH_ILLUSION_MAGIC, _
				$ID_UNICORNS_WRATH_INSPIRATION_MAGIC, $ID_UNICORNS_WRATH_SOUL_REAPING, $ID_UNICORNS_WRATH_ENERGY_STORAGE, _
				$ID_UNICORNS_WRATH_DIVINE_FAVOR, $ID_UNICORNS_WRATH_COMMUNING
				If IsInscribable($item) Then
					Return StringInStr($modStruct, $STRUCT_MOD_OF_THE_NECROMANCER) > 0 _
						And SharedLootHasInscription($modStruct, $STRUCT_INSCRIPTION_APTITUDE_NOT_ATTITUDE)
				EndIf
				Return ($req == 8 Or $req == 9) _
					And SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HCT_IDENTIFIER) _
					And SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HSR_IDENTIFIER)
		EndSwitch
	EndIf

	;~ Suntouched staffs drop far too often to be worth a slot, except the q9 Energy Storage one
	If $itemID >= $ID_SUNTOUCHED_STAFF_INSPIRATION And $itemID <= $ID_SUNTOUCHED_STAFF_SPAWNING_POWER _
			And Not ($itemID == $ID_SUNTOUCHED_STAFF_ENERGY_STORAGE And $req == 9) Then Return False

	;~ Moldavite staffs are rare but we never sell them, so they keep nothing but a slot
	If $itemID >= $ID_MOLDAVITE_STAFF_INSPIRATION And $itemID <= $ID_MOLDAVITE_STAFF_SPAWNING_POWER Then Return False

	If $MAP_ULTRA_RARE_WEAPONS[$itemID] <> Null Then Return True

	If $itemID >= $ID_BONE_DRAGON_STAFF_DOMINATION And $itemID <= $ID_BONE_DRAGON_STAFF_CHANNELING Then Return True

	;~ Green uniques are junk except on the farms that exist to farm them
	If GetRarity($item) == $RARITY_GREEN Then Return $shared_loot_keep_farmed_greens

	If ($itemID == $ID_DARKWING_DEFENDER Or $itemID == $ID_DARKWING_DEFENDER_TACTICS) And $req == 9 And GetRarity($item) == $RARITY_GOLD Then Return True

	If $itemID == $ID_SUNSPEAR Then Return True

	If $itemType == $ID_TYPE_SHIELD Then
		Local $name = GetItemName($item)
		Local $isKappaShield = StringInStr($name, 'Kappa') > 0
		If SharedLootIsKeepableOsShield($item, $isKappaShield) Then
			If $isKappaShield Then Info('Kappa shield keeper: ' & $name & ' req ' & GetItemReq($item))
			Return True
		EndIf
	EndIf

	If ($itemID == $ID_IRIDESCENT_AEGIS Or $itemID == $ID_IRIDESCENT_AEGIS_COMMAND) And ($req == 8 Or $req == 9) And HasPerfectMods($item) Then Return True

	;~ An inscribable rare skin is only worth a slot at q9, the inscription is swappable either way
	If SharedLootIsRareShieldSkin($itemID) And $req == 9 And IsInscribable($item) Then Return True

	If $req == 9 Then
		Switch $itemID
			Case $ID_HOGS_GLUTTONY_TACTICS, $ID_HOGS_GLUTTONY_STRENGTH, $ID_HOGS_GLUTTONY_LEADERSHIP, _
				$ID_SPIDERS_GLUTTONY_TACTICS, $ID_SPIDERS_GLUTTONY_STRENGTH, $ID_SPIDERS_GLUTTONY_LEADERSHIP, _
				$ID_BRONZE_GUARDIAN_TACTICS, $ID_BRONZE_GUARDIAN_STRENGTH, $ID_BRONZE_GUARDIAN_LEADERSHIP, _
				$ID_BLACK_HAWKS_LUST, $ID_SCORPIONS_LUST, $ID_SCORPION_BOW, $ID_ITHAS_BOW, $ID_DARKSTEEL_LONGBOW, _
				$ID_PEACOCKS_WRATH_DOMINATION_MAGIC, $ID_QUICKSILVER_DOMINATION_MAGIC
				Return HasPerfectMods($item)
		EndSwitch
		If $itemID >= $ID_HOURGLASS_STAFF_DOMINATION_MAGIC And $itemID <= $ID_HOURGLASS_STAFF_CHANNELING Then Return True
	EndIf

	;~ A wand or focus above q9 stays junk however many mods it carries
	If ($itemType == $ID_TYPE_WAND Or $itemType == $ID_TYPE_OFFHAND) And $req > 9 Then Return False

	;~ A q8 max stat sword, focus or shield is worth a slot when it is inscribable, or old school and gold
	If $req == 8 Then
		Local $q8Rarity = GetRarity($item)
		Local $q8Inscribable = IsInscribable($item)
		Local $q8Gold = ($q8Rarity == $RARITY_GOLD)
		Local $q8Purple = ($q8Rarity == $RARITY_PURPLE)
		Switch $itemType
			Case $ID_TYPE_SWORD
				If IsMaxStatsForReq($item) And ($q8Inscribable Or $q8Gold) Then Return True
			Case $ID_TYPE_OFFHAND
				;~ Inscribable q8 foci only pay off in blue or gold, old school ones only as gold with perfect mods
				If GetFocusEnergy($item) == 12 And (($q8Inscribable And Not $q8Purple) Or ($q8Gold And HasPerfectMods($item))) Then Return True
			Case $ID_TYPE_SHIELD
				If GetShieldArmor($item) == 16 And ($q8Inscribable Or ($q8Gold And HasPerfectMods($item))) Then Return True
		EndSwitch
	EndIf

	If ($itemType == $ID_TYPE_WAND Or $itemType == $ID_TYPE_OFFHAND) And ($req == 8 Or $req == 9) And Not IsInscribable($item) Then
		If SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HCT_IDENTIFIER) And SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HSR_IDENTIFIER) Then Return True
		If SharedLootHasInherentMod($modStruct, $STRUCT_5_ENERGY) And (SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HCT_IDENTIFIER, 20) Or SharedLootHasInherentChance($modStruct, $STRUCT_INHERENT_HSR_IDENTIFIER, 20)) Then Return True
	EndIf

	If $itemType == $ID_TYPE_STAFF And $req == 9 Then
		If SharedLootHasInherentHCTOrHSR($modStruct) Or StringInStr($modStruct, $STRUCT_MOD_HSR_20) Then Return True
	EndIf

	If $req == 9 Then
		Switch $itemType
			Case $ID_TYPE_AXE, $ID_TYPE_SWORD, $ID_TYPE_HAMMER, $ID_TYPE_BOW
				If StringInStr($modStruct, $STRUCT_15_DAMAGE) Then
					If SharedLootHasInherentMod($modStruct, $STRUCT_INHERENT_VAMPIRIC_STRENGTH) Then Return True
					If SharedLootHasInherentMod($modStruct, $STRUCT_INHERENT_ZEALOUS_STRENGTH) Then Return True
				EndIf
		EndSwitch
	EndIf

	If $itemType == $ID_TYPE_SWORD And $req == 9 And Not IsInscribable($item) And GetRarity($item) == $RARITY_GOLD Then
		If SharedLootHasInherentMod($modStruct, $STRUCT_5_ENERGY) Then Return True
	EndIf

	If ($itemID == $ID_SHINOBI_BLADE Or $itemID == $ID_KATANA Or $itemID == $ID_DADAO_SWORD) And $req == 9 And GetRarity($item) == $RARITY_GOLD Then
		If SharedLootHasInscription($modStruct, $STRUCT_INSCRIPTION_STRENGTH_AND_HONOR) Then Return True
	EndIf

	If StringInStr($modStruct, $STRUCT_MOD_OF_THE_NECROMANCER) Then
		Switch $itemType
			Case $ID_TYPE_WAND, $ID_TYPE_STAFF, $ID_TYPE_SCYTHE, $ID_TYPE_SPEAR
				Return True
		EndSwitch
	EndIf

	If SharedLootHasInscription($modStruct, $STRUCT_INSCRIPTION_APTITUDE_NOT_ATTITUDE) Then Return True
	If SharedLootHasInscription($modStruct, $STRUCT_INSCRIPTION_FORGET_ME_NOT) Then Return True

	Return False
EndFunc


;~ Armor carries its rune into the stash, so these five upgrades make a piece worth keeping
Func SharedLootIsKeepableArmor($item)
	If GetRarity($item) <> $RARITY_GOLD Then Return False
	If Not IsIdentified($item) Then Return False
	Local $modStruct = GetModStruct($item)
	For $struct In $shared_loot_keeper_armor_structs
		If StringInStr($modStruct, $struct) Then Return True
	Next
	Return False
EndFunc


;~ Old school shields are only worth keeping as gold q8/q9/q13 with two valuable mods
Func SharedLootIsKeepableOsShield($item, $anyRequirement = False)
	If IsInscribable($item) Then Return False
	If GetRarity($item) <> $RARITY_GOLD Then Return False
	Local $req = GetItemReq($item)
	If $req < 8 Or $req > 13 Then Return False
	If Not $anyRequirement And $req <> 8 And $req <> 9 And $req <> 13 Then Return False
	Return HasPerfectMods($item)
EndFunc


Func SharedLootIsRareShieldSkin($itemID)
	Switch $itemID
		Case $ID_OMINOUS_AEGIS_TACTICS, $ID_OMINOUS_AEGIS_STRENGTH, $ID_OMINOUS_AEGIS_LEADERSHIP, _
			$ID_JAPAN_1ST_ANNIVERSARY_SHIELD_STRENGTH, $ID_JAPAN_1ST_ANNIVERSARY_SHIELD_TACTICS, $ID_JAPAN_1ST_ANNIVERSARY_SHIELD_LEADERSHIP, _
			$ID_BLADED_SHIELD, $ID_BLADED_SHIELD_2, $ID_DRAGON_FANGS, $ID_OUTCAST_SHIELD, $ID_OUTCAST_SHIELD_2, _
			$ID_CELESTIAL_SHIELD, $ID_CELESTIAL_SHIELD_2, $ID_ECHOVALD_SHIELD_STRENGTH, $ID_ECHOVALD_SHIELD_TACTICS, _
			$ID_DIAMOND_AEGIS, $ID_DIAMOND_AEGIS_2, $ID_DIAMOND_AEGIS_3, $ID_ORNATE_SHIELD, _
			$ID_PLAGUEBORN_SHIELD_STRENGTH, $ID_PLAGUEBORN_SHIELD_TACTICS, $ID_GOTHIC_DEFENDER, $ID_GOTHIC_DEFENDER_2
			Return True
	EndSwitch
	Return False
EndFunc


Func SharedLootHasInscription($modStruct, $struct)
	Local $pos = StringInStr($modStruct, $struct)
	While $pos > 0
		If IsInscriptionStruct($modStruct, $pos) Then Return True
		$pos = StringInStr($modStruct, $struct, 0, 1, $pos + 1)
	WEnd
	Return False
EndFunc


Func SharedLootHasInherentMod($modStruct, $struct)
	Local $pos = StringInStr($modStruct, $struct)
	While $pos > 0
		If Not IsWeaponUpgradeStruct($modStruct, $pos) And Not IsInscriptionStruct($modStruct, $pos) Then Return True
		$pos = StringInStr($modStruct, $struct, 0, 1, $pos + 1)
	WEnd
	Return False
EndFunc


;~ Half skill recharge and half casting time mods roll 19-20% when tied to one attribute, 9-10% when tied to all spells
Func SharedLootHasInherentChance($modStruct, $identifier, $minimumChance = 19)
	Local $mods = StringTrimLeft($modStruct, 2)
	For $i = 0 To StringLen($mods) / 8 - 1
		If StringMid($mods, 8 * $i + 5, 4) <> $identifier Then ContinueLoop
		If Int('0x' & StringMid($mods, 8 * $i + 3, 2)) >= $minimumChance Then Return True
	Next
	Return False
EndFunc


Func SharedLootHasInherentHCTOrHSR($modStruct)
	Local $inherentStructs = [ _
		$STRUCT_INHERENT_FIRE_MAGIC_HCT, _
		$STRUCT_INHERENT_FIRE_MAGIC_HSR, _
		$STRUCT_INHERENT_WATER_MAGIC_HCT, _
		$STRUCT_INHERENT_WATER_MAGIC_HSR, _
		$STRUCT_INHERENT_AIR_MAGIC_HCT, _
		$STRUCT_INHERENT_AIR_MAGIC_HSR, _
		$STRUCT_INHERENT_EARTH_MAGIC_HCT, _
		$STRUCT_INHERENT_EARTH_MAGIC_HSR, _
		$STRUCT_INHERENT_ENERGY_STORAGE_HCT, _
		$STRUCT_INHERENT_ENERGY_STORAGE_HSR, _
		$STRUCT_INHERENT_SMITING_PRAYERS_HCT, _
		$STRUCT_INHERENT_SMITING_PRAYERS_HSR, _
		$STRUCT_INHERENT_DIVINE_FAVOR_HCT, _
		$STRUCT_INHERENT_DIVINE_FAVOR_HSR, _
		$STRUCT_INHERENT_HEALING_PRAYERS_HCT, _
		$STRUCT_INHERENT_HEALING_PRAYERS_HSR, _
		$STRUCT_INHERENT_PROTECTION_PRAYERS_HCT, _
		$STRUCT_INHERENT_PROTECTION_PRAYERS_HSR, _
		$STRUCT_INHERENT_CHANNELING_MAGIC_HCT, _
		$STRUCT_INHERENT_CHANNELING_MAGIC_HSR, _
		$STRUCT_INHERENT_RESTORATION_MAGIC_HCT, _
		$STRUCT_INHERENT_RESTORATION_MAGIC_HSR, _
		$STRUCT_INHERENT_COMMUNING_HCT, _
		$STRUCT_INHERENT_COMMUNING_HSR, _
		$STRUCT_INHERENT_SPAWNING_POWER_HCT, _
		$STRUCT_INHERENT_SPAWNING_POWER_HSR, _
		$STRUCT_INHERENT_ILLUSION_MAGIC_HCT, _
		$STRUCT_INHERENT_ILLUSION_MAGIC_HSR, _
		$STRUCT_INHERENT_DOMINATION_MAGIC_HCT, _
		$STRUCT_INHERENT_DOMINATION_MAGIC_HSR, _
		$STRUCT_INHERENT_INSPIRATION_MAGIC_HCT, _
		$STRUCT_INHERENT_INSPIRATION_MAGIC_HSR, _
		$STRUCT_INHERENT_DEATH_MAGIC_HCT, _
		$STRUCT_INHERENT_DEATH_MAGIC_HSR, _
		$STRUCT_INHERENT_BLOOD_MAGIC_HCT, _
		$STRUCT_INHERENT_BLOOD_MAGIC_HSR, _
		$STRUCT_INHERENT_SOUL_REAPING_HCT, _
		$STRUCT_INHERENT_SOUL_REAPING_HSR, _
		$STRUCT_INHERENT_CURSES_HCT, _
		$STRUCT_INHERENT_CURSES_HSR _
	]
	For $struct In $inherentStructs
		If StringInStr($modStruct, $struct) > 0 Then Return True
	Next
	Return False
EndFunc


Func SharedLootShouldSellItem($item)
	If DllStructGetData($item, 'Equipped') > 0 Then Return False
	If DllStructGetData($item, 'Customized') <> 0 Then Return False

	Local $itemID = DllStructGetData($item, 'ModelID')
	If $itemID == $ID_BONE Or $itemID == $ID_IRON_INGOT Then Return False
	;~ Stone Summit Emblems are worth no gold, so the default value guard would keep them forever
	If $itemID == $ID_STONE_SUMMIT_EMBLEM Then Return True
	;~ Phantom Residue is a dust trophy and a Nicholas item, both of which the default filter keeps
	If $itemID == $ID_PHANTOM_RESIDUE Then Return True
	;~ Ettin's Pauldrons are missing from the trophy lists, so the default filter keeps them forever
	If StringInStr(GetItemName($item), 'Ettin''s Pauldron') Then Return DllStructGetData($item, 'Value') > 0
	If IsKey($itemID) And $itemID <> $ID_ZAISHEN_KEY Then Return DllStructGetData($item, 'Value') > 0
	Switch $itemID
		Case $ID_UNDEAD_BONE, $ID_KRAIT_SKIN, $ID_SENTIENT_VINE, $ID_SKELK_FANG, $ID_SKELK_CLAW, _
			$ID_SAURIAN_BONE, $ID_BEETLE_EGG, $ID_AMPHIBIAN_TONGUE, $ID_BERSERKER_HORN, $ID_DRAGON_ROOT, _
			$ID_INCUBUS_WING, $ID_FUNGAL_ROOT, $ID_CHROMATIC_SCALE, $ID_SPIRITWOOD_PLANK, $ID_PLANT_FIBER, _
			$ID_SKREE_WING, $ID_BOLT_OF_CLOTH, $ID_JADE_BRACELET, $ID_BOLT_OF_SILK, $ID_PLAGUE_IDOL, _
			$ID_KOURNAN_PENDANT, $ID_STOLEN_GOODS, $ID_SILVER_BULLION_COIN, $ID_DEMONIC_REMAINS, _
			$ID_TANNED_HIDE_SQUARE, $ID_CHITIN_FRAGMENT, $ID_VAETTIR_ESSENCE
			Return DllStructGetData($item, 'Value') > 0
	EndSwitch
	If IsBlueScroll($itemID) Then Return DllStructGetData($item, 'Value') > 0
	If IsGoldScroll($itemID) Then Return $itemID <> $ID_UW_SCROLL And $itemID <> $ID_FOW_SCROLL And DllStructGetData($item, 'Value') > 0
	If IsWeapon($item) Then Return Not SharedLootShouldKeepItem($item)
	If SharedLootShouldKeepItem($item) Then Return False
	Return DefaultShouldSellItem($item)
EndFunc


;~ Green items stay lootable on the farms that exist to farm them
Func SharedLootShouldPickItem($item)
	If $shared_loot_keep_farmed_greens And GetRarity($item) == $RARITY_GREEN Then Return True
	Return DefaultShouldPickItem($item)
EndFunc


Func SharedLootShouldStoreItem($item)
	If DllStructGetData($item, 'Equipped') > 0 Then Return False
	If DllStructGetData($item, 'Customized') <> 0 Then Return False
	If SharedLootKeepsPassageScroll($item) Then Return False
	If $shared_loot_keep_bought_materials And SharedLootIsBoughtMaterial($item) Then Return False
	If SharedLootShouldKeepItem($item) Then Return True
	If IsWeapon($item) Then Return False
	;~ Anything the filter would sell must not end up in the chest before the next sell
	If SharedLootShouldSellItem($item) Then Return False
	Return DefaultShouldStoreItem($item)
EndFunc


Func SharedLootIdentifyAndSellLoot()
	Info('Inventory full - identifying and selling loot')
	TravelToOutpost($trade_town, $district_name)
	IdentifyAllLootItems()
	SellItemsToMerchant(SharedLootShouldSellItem)
	StoreItemsInXunlaiStorage(SharedLootShouldStoreItem)
EndFunc


Func SharedLootForceInventoryClear()
	Return InventoryManagementBeforeRun(SharedLootShouldSellItem, SharedLootShouldStoreItem, True)
EndFunc
