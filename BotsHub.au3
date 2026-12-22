#CS ===========================================================================
; Author: caustic-kronos (aka Kronos, Night, Svarog)
; Contributor: Gahais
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

; TODO :
; - after salvage, get material ID and write in file salvaged material
; - add true locking mechanism to prevent trying to run several bots on the same account at the same time

; Night tips and tricks
; - Always refresh agents before getting data from them (agent = snapshot)
;		(so only use $me if you are sure nothing important changes between $me definition and $me usage)
; - AdlibRegister('NotifyHangingBot', 120000) can be used to simulate multithreading
#CE ===========================================================================

#RequireAdmin
#NoTrayIcon

Opt('MustDeclareVars', True)
;Opt('ExpandEnvStrings', 1)

#Region Includes
#include-once
#include <Math.au3>

#include 'lib/BotsHub-GUI.au3'
#include 'lib/GWA2.au3'
#include 'lib/GWA2_Assembly.au3'
#include 'lib/GWA2_Assembly_Chatlog.au3'
#include 'lib/GWA2_ID.au3'
#include 'lib/GWA2_ID_Maps.au3'
#include 'lib/GWA2_ID_Skills.au3'
#include 'lib/JSON.au3'
#include 'lib/Utils.au3'
#include 'lib/Utils-Console.au3'
#include 'lib/Utils-Debugger.au3'
#include 'lib/Utils-Items_Modstructs.au3'
#include 'lib/Utils-Shared_Memory.au3'
#include 'lib/Utils-Storage.au3'
#include 'lib/Utils-Party.au3'
#include 'lib/Build_PW_Heroic-Refrain.au3'

#include 'src/farms/Brightclaw.au3'
#include 'src/farms/CoF.au3'
#include 'src/farms/Corsairs.au3'
#include 'src/farms/DragonMoss.au3'
#include 'src/farms/DrakeFlesh.au3'
#include 'src/farms/EdenIris.au3'
#include 'src/farms/Feathers.au3'
#include 'src/farms/FeathersSin.au3'
#include 'src/farms/FeathersSinFast.au3'
#include 'src/farms/FoWTowerOfCourage.au3'
#include 'src/farms/UWChamberTraps.au3'
#include 'src/farms/FocusHanaku.au3'
#include 'src/farms/Gemstones.au3'
#include 'src/farms/GemstoneMargonite.au3'
#include 'src/farms/GemstoneStygian.au3'
#include 'src/farms/GemstoneTorment.au3'
#include 'src/farms/JadeBrotherhood.au3'
#include 'src/farms/Kappa.au3'
#include 'src/farms/MissingDaughter.au3'
#include 'src/farms/Lightbringer-Sunspear.au3'
#include 'src/farms/Lightbringer.au3'
#include 'src/farms/Mantids.au3'
#include 'src/farms/Kournans.au3'
#include 'src/farms/Minotaurs.au3'
#include 'src/farms/OutcastHalcyon.au3'
#include 'src/farms/Raptors.au3'
#include 'src/farms/SkaleFins.au3'
#include 'src/farms/SiegeGolems.au3'
#include 'src/farms/Skrees.au3'
#include 'src/farms/SpiritSlaves.au3'
#include 'src/farms/SpiritSlavesSin.au3'
#include 'src/farms/Vaettirs.au3'
#include 'src/farms/VarajarBerserkers.au3'
#include 'src/farms/VarajarBerserkersPathRecord.au3'
#include 'src/farms/Vanquish.au3'
#include 'src/farms/Vanquish Blacktide Lahtenda.au3'
#include 'src/farms/Warden.au3'
#include 'src/farms/Wingstorm.au3'
#include 'src/farms/Zodiac.au3'
#include 'src/missions/Deldrimor.au3'
#include 'src/missions/FoW.au3'
#include 'src/missions/Froggy.au3'
#include 'src/missions/GlintChallenge.au3'
#include 'src/missions/Kilroy.au3'
#include 'src/missions/MinisterialCommendations.au3'
#include 'src/missions/MinisterialCommendationsSin.au3'
#include 'src/missions/NexusChallenge.au3'
#include 'src/missions/SoO.au3'
#include 'src/missions/SunspearArmor.au3'
#include 'src/missions/TunnelsOfTheForsaken.au3'
#include 'src/missions/TunnelsOfTheForsakenCustom.au3'
#include 'src/missions/Underworld.au3'
#include 'src/missions/UnderworldPlainsTrainer.au3'
#include 'src/missions/UnderworldPantheon.au3'
#include 'src/missions/Voltaic.au3'
#include 'src/missions/VSF Perma Tank.au3'
#include 'src/missions/VSF Perma Tank Thommis.au3'
#include 'src/missions/WarSupplyKeiran.au3'
#include 'src/runs/Boreal.au3'
#include 'src/runs/OutcastRheasCrater.au3'
#include 'src/runs/Pongmei.au3'
#include 'src/runs/PongmeiSin.au3'
#include 'src/runs/BarbarousShore.au3'
#include 'src/runs/BarbarousShoreFull.au3'
#include 'src/runs/NfQ8ChestRun.au3'
#include 'src/runs/Tasca.au3'
#include 'src/runs/WajjunBazar.au3'
#include 'src/runs/AmFah600SpiritBond.au3'
#include 'src/runs/BukdekByway.au3'
#include 'src/titles/LDOA.au3'
#include 'src/titles/TitleTour.au3'
#include 'src/utilities/ActionPlayback.au3'
#include 'src/utilities/ActionRecorder.au3'
#include 'src/utilities/Follower.au3'
#include 'src/utilities/BoneBuyer.au3'
#include 'src/utilities/BuyAll.au3'
#include 'src/utilities/ConsetBuyer.au3'
#include 'src/utilities/DustBuyer.au3'
#include 'src/utilities/FeatherBuyer.au3'
#include 'src/utilities/GraniteBuyer.au3'
#include 'src/utilities/IronBuyer.au3'
#include 'src/utilities/OmniFarmer.au3'
#include 'src/utilities/PathActionRecorder.au3'
#include 'src/utilities/RecordedBots.au3'
#include 'src/utilities/TestSuite.au3'
#include 'src/auto/AutoSweep.au3'
#include 'src/auto/AutoVanquish.au3'
#include 'src/auto/AutoExplore.au3'
#include 'src/vanquishes/Asuran.au3'
#include 'src/vanquishes/KurzickFerndale.au3'
#include 'src/vanquishes/KurzickDrazach.au3'
#include 'src/vanquishes/LuxonMountQinkai.au3'
#include 'src/vanquishes/LuxonSilentSurf.au3'
#include 'src/vanquishes/Norn.au3'
#include 'src/vanquishes/Vanguard.au3'

#include 'lib/BotsHub-Builds-Catalog.au3'
#EndRegion Includes

#Region Variables
Global Const $GW_BOT_HUB_VERSION = '2.0'

; -1 = did not start, 0 = ran fine, 1 = failed, 2 = pause
Global Const $NOT_STARTED = -1
Global Const $SUCCESS = 0
Global Const $FAIL = 1
Global Const $PAUSE = 2

Global Const $AVAILABLE_DISTRICTS = '|Default|Random|Random EU|Random US|Random Asia|America|China|English|French|German|International|Italian|Japan|Korea|Polish|Russian|Spanish'

Global Const $AVAILABLE_HEROES = '||Acolyte Jin|Acolyte Sousuke|Anton|Devona|Dunkoro|General Morgahn|Ghost of Althea|Goren|Gwen|Hayda|Jora|Kahmu|Keiran Thackeray|Koss|Livia|' & _
	'Margrid the Sly|Master of Whispers|Melonni|Miku|MOX|Norgu|Ogden|Olias|Pyre Fierceshot|Razah|Tahlkora|Vekk|Xandra|ZeiRi|Zenmai|Zhed Shadowhoof|' & _
	'Mercenary Hero 1|Mercenary Hero 2|Mercenary Hero 3|Mercenary Hero 4|Mercenary Hero 5|Mercenary Hero 6|Mercenary Hero 7|Mercenary Hero 8||'

; UNINITIALIZED -> INITIALIZED -> RUNNING -> WILL_PAUSE -> PAUSED -> RUNNING
Global $runtime_status = 'UNINITIALIZED'
Global $run_mode = 'GUI'
Global $slave_index = 0
Global $process_id = ''
Global $character_name = ''
Global $farm_name = ''
Global $run_configuration = 'Default Farm Configuration'
Global $loot_configuration = 'Default Loot Configuration'
; If set to 0, disables inventory management
Global $inventory_space_needed = 5
Global $run_timer = Null
Global $global_farm_setup = False

Global $slave_heartbeat = 0

; Farm Name;Farm function;Inventory space;Farm duration
Global $farm_map[]
Global $gui_enabled

Global $inventory_management_cache[]
Global $run_options_cache[]
$run_options_cache['run.district'] = 'Default'
$run_options_cache['run.consume_consumables'] = True
$run_options_cache['run.use_consets'] = False
$run_options_cache['run.use_scrolls'] = False
$run_options_cache['run.use_legionnaire'] = False
$run_options_cache['run.use_scouting_items'] = False
$run_options_cache['run.use_trifecta'] = False
$run_options_cache['run.use_feast'] = False
$run_options_cache['run.sort_items'] = False
$run_options_cache['run.farm_materials_mid_run'] = False
$run_options_cache['run.bags_count'] = 5
$run_options_cache['run.donate_faction_points'] = True
$run_options_cache['run.buy_faction_scrolls'] = False
$run_options_cache['run.buy_faction_resources'] = False
$run_options_cache['run.collect_data'] = False
$run_options_cache['run.go_offline'] = False
$run_options_cache['run.flash_whisper'] = False
$run_options_cache['team.automatic_team_setup'] = False
; Overrides on $run_options_cache for frequent usage
Global $district_name = 'Default'
Global $bags_count = 5
#EndRegion Variables


#Region Main loops
BotsHubMain()

;------------------------------------------------------
; Title...........:	Main
; Description.....:	run the main program
;------------------------------------------------------
Func BotsHubMain()
	; Verify validity
	If @AutoItVersion < '3.3.16.1' Then
		MsgBox(16, 'Error', 'This bot requires AutoIt version 3.3.16.1 or higher. You are using ' & @AutoItVersion & '.')
		Exit 1
	EndIf
	If @AutoItX64 Then
		MsgBox(16, 'Error!', 'Please run all bots in 32-bit (x86) mode.')
		Exit 1
	EndIf

	If $cmdLine[0] <> 0 Then $run_mode = 'HEADLESS'

	; GUI free steps
	FillFarmMap()
	LoadDefaultRunConfiguration()
	LoadDefaultLootConfiguration()

	If $run_mode == 'GUI' Then
		$gui_enabled = True
		CreateBotsHubGUI()
		AdlibRegister('UpdateSharedLootAlert', 500)
		ApplyConfigToGUI()
		FillConfigurationCombo()
		GUISetState(@SW_SHOWNORMAL)
		RestoreLastFarmSelection()
		Info('GW Bot Hub ' & $GW_BOT_HUB_VERSION)
		; Authentication
		ScanAndUpdateGameClients()
		RefreshCharactersComboBox()
	ElseIf $run_mode == 'HEADLESS' Then
		$gui_enabled = False
		; Need minimum 4 things to run a bot: slave index, process ID, character name and farm name
		If $cmdLine[0] < 4 Then
			MsgBox(0, 'Error', 'The Hub needs 0 or at least 4 arguments.')
			Exit
		EndIf
		$slave_index = $cmdLine[1]
		$process_id = $cmdLine[2]
		$character_name = $cmdLine[3]
		$farm_name = $cmdLine[4]

		Info('Running in CMD mode with process ID: ' & $process_id & ' character name: ' & $character_name & ' farm name: ' & $farm_name)

		If $character_name <> '' Then
			Local $openProcess = SafeDllCall9($kernel_handle, 'int', 'OpenProcess', 'int', 0x1F0FFF, 'int', 1, 'int', $process_id)
			Local $processHandle = IsArray($openProcess) ? $openProcess[0] : 0
			If $processHandle <> 0 Then
				Local $windowHandle = GetWindowHandleForProcess($process_id)
				AddClient($process_id, $processHandle, $windowHandle, $character_name)
				SelectClient(1)
			Else
				MsgBox(0, 'Error', 'GW Process with incorrect handle.')
				Exit
			EndIf
		EndIf
		; Authentication
		Authentification($character_name)
		$runtime_status = 'RUNNING'


		If $slave_index >= 0 Then
			If OpenMasterSlaveSharedMemory($slave_index) Then
				AdlibRegister('UpdateHeartbeat', 5000)
			Else
				Error('Unable to open shared memory blocks.')
			EndIf
		EndIf
	Else
		MsgBox(0, 'Error', 'Unknown run mode: ' & $run_mode)
		Exit
	EndIf

	; Infinite loop
	BotHubLoop()
EndFunc


;~ Main loop of the program
Func BotHubLoop()
	While True
		If ($runtime_status == 'RUNNING') Then
			If $run_mode == 'GUI' Then
				If $farm_name == Null Or $farm_name == '' Then
					Error('This farm does not exist.')
					$runtime_status = 'INITIALIZED'
					EnableStartButton()
					Return $PAUSE
				EndIf
				SaveLastFarmSelection()
				DisableGUIComboboxes()
			EndIf
			Local $result = RunFarmLoop()
			If ($result == $PAUSE Or $run_options_cache['run.loop_mode'] == False) Then $runtime_status = 'WILL_PAUSE'
		EndIf

		If ($runtime_status == 'WILL_PAUSE') Then
			Warn('Paused.')
			$runtime_status = 'PAUSED'
			If $run_mode == 'GUI' Then
				EnableStartButton()
				EnableGUIComboboxes()
			EndIf
		EndIf
		Sleep(1000)
	WEnd
EndFunc


;~ Main loop to run farms
Func RunFarmLoop()
	; Farm Name;Farm function;Inventory space;Farm duration
	Local $farm = $farm_map[$farm_name]
	;~ Map 0 means the client is not in a map: disconnected or sitting on the login screen
	If $character_name <> '' And GetMapID() == 0 Then
		Notice('GW client is disconnected or at the login screen - stopping so nothing is done against an empty client')
		Return $PAUSE
	EndIf
	$run_start_map_id = GetMapID()
	Local $inventorySpaceNeeded = $farm[2]
	$shared_loot_keep_farmed_greens = ($farm_name == 'Focus Hanaku' Or $farm_name == 'Wingstorm' Or $farm_name == 'Brightclaw')
	$shared_loot_skip_green_weapons = (StringLeft($farm_name, 3) == 'SoO' Or StringLeft($farm_name, 6) == 'Froggy' Or StringLeft($farm_name, 7) == 'Varajar')
	$shared_loot_keep_bought_materials = (StringLeft($farm_name, 7) == 'Buying ')
	Local $sooSafetyBypassInventory = (StringLeft($farm_name, 3) == 'SoO' And $soo_skip_next_inventory_management)
	If $sooSafetyBypassInventory Then
		Warn('SoO safety mode: skipping this cycle inventory management after critical failure recovery')
		$soo_skip_next_inventory_management = False
	EndIf

	; No authentication: skip global farm setup and inventory management
	If $character_name <> '' Then
		; Must do mid-run inventory management before normal one else we will go back to town
		If Not $sooSafetyBypassInventory And $inventorySpaceNeeded <> 0 And $run_options_cache['run.farm_materials_mid_run'] Then
			Local $resetRequired = InventoryManagementMidRun(SharedLootShouldSellItem, SharedLootShouldStoreItem)
			If $resetRequired Then ResetBotsSetups()
		EndIf

		; During pickup, items will be moved to equipment bag (if used) when first 3 bags are full
		; So bag 5 will always fill before 4 - hence we can count items up to bag 4
		If Not $sooSafetyBypassInventory And (CountSlots(1, _Min($bags_count, 4)) < $inventorySpaceNeeded) Then
			InventoryManagementBeforeRun(SharedLootShouldSellItem, SharedLootShouldStoreItem, True)
		EndIf
		; Inventory management did not clean up inventory - we pause
		If Not $sooSafetyBypassInventory And (CountSlots(1, $bags_count) < $inventorySpaceNeeded) Then
			Notice('Inventory full, pausing.')
			ResetBotsSetups()
			$runtime_status = 'WILL_PAUSE'
		ElseIf $sooSafetyBypassInventory And (CountSlots(1, $bags_count) < $inventorySpaceNeeded) Then
			Warn('SoO safety mode: inventory below target but skipping stash/sell once to avoid unstable sequence')
		EndIf

		; Global farm setup
		If $farm[1] <> 'DumpPartyBuilds' Then CaptureCurrentTeamToSettings()
		If Not $global_farm_setup Then GeneralFarmSetup()
	EndIf

	; Dealing with unexisting farms
	If $farm == Null Or $farm[1] == Null Then
		MsgBox(0, 'Error', 'This farm does not exist.')
		$runtime_status = 'INITIALIZED'
		EnableStartButton()
		Return $PAUSE
	EndIf

	; Running chosen farm
	Local $result = $NOT_STARTED
	$run_timer = TimerInit()

	; Force GW window active before executing farm — last line of defense
	; against screen-off rendering pipeline freezes.
	ForceGwWindowActive()

	Local $farmFunction = $farm[1]
	If $run_mode == 'HEADLESS' Then
		$result = $farmFunction()
	ElseIf $run_mode == 'GUI' Then
		Local $timePerRun = UpdateStats($NOT_STARTED)
		UpdateProgressBar($timePerRun == 0 ? $farm[3] : $timePerRun)
		AdlibRegister('UpdateProgressBar', 5000)
		$result = $farmFunction()
		AdlibUnRegister('UpdateProgressBar')
		CompleteGUIFarmProgress()
		Local $elapsedTime = TimerDiff($run_timer)
		Info('Run ' & ($result == $FAIL ? 'failed' : 'successful') & ' after: ' & ConvertTimeToMinutesString($elapsedTime))
		UpdateStats($result, $elapsedTime)
	EndIf
	ClearMemory(GetProcessHandle())
	; _PurgeHook()
	Return $result
EndFunc
#EndRegion Main loops


#Region Load/Save configuration
;~ Load default farm configuration if it exists
Func LoadDefaultRunConfiguration()
	Local $filePath = @ScriptDir & '/conf/farm/' & $run_configuration & '.json'
	If FileExists($filePath) Then
		LoadRunConfiguration($filePath)
	Else
		Error('No default run configuration at ' & $filePath)
	EndIf
EndFunc


;~ Change to a different configuration
Func LoadRunConfiguration($filePath)
	Local $configFile = FileOpen($filePath , $FO_READ + $FO_UTF8)
	Local $jsonString = FileRead($configFile)
	ReadConfigFromJson($jsonString)
	FileClose($configFile)
	Info('Loaded run configuration at ' & $filePath)
EndFunc


;~ Save a new configuration
Func SaveRunConfiguration($filePath)
	Local $configFile = FileOpen($filePath, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8)
	Local $jsonString = WriteConfigToJson()
	FileWrite($configFile, $jsonString)
	FileClose($configFile)
	Local $configurationName = StringTrimRight(StringMid($filePath, StringInStr($filePath, '\', 0, -1) + 1), 5)
	Info('Saved run configuration at ' & $filePath)
	Return $configurationName
EndFunc


;~ Load default loot configuration if it exists
Func LoadDefaultLootConfiguration()
	Local $filePath = @ScriptDir & '/conf/loot/' & $loot_configuration & '.json'
	If FileExists($filePath) Then
		LoadLootConfiguration($filePath)
	Else
		Error('No default loot configuration at ' & $filePath)
	EndIf
EndFunc


;~ Load loot configuration file if it exists
Func LoadLootConfiguration($filePath)
	$loot_configuration = $filePath
	$loot_configuration = StringTrimLeft($loot_configuration, StringLen(@ScriptDir & '/conf/loot/'))
	; Removing .json
	$loot_configuration = StringTrimRight($loot_configuration, 5)
	Local $jsonLootOptions = LoadLootOptions($filePath)
	FillInventoryCacheFromJSON($jsonLootOptions, '')
	MigrateLegacyInventoryCacheKeys()
	BuildInventoryDerivedFlags()
	RefreshValuableListsFromCache()
	Info('Loaded loot configuration at ' & $filePath)
EndFunc


;~ Load loot configuration file if it exists
Func LoadLootOptions($filePath)
	If FileExists($filePath) Then
		Local $lootOptionsFile = FileOpen($filePath, $FO_READ + $FO_UTF8)
		Local $jsonString = FileRead($lootOptionsFile)
		FileClose($lootOptionsFile)
		Return _JSON_Parse($jsonString)
	EndIf
	Return Null
EndFunc


;~ Read given config from JSON
;~ $includeMainSelection: also read the selected farm (not wanted when loading the options of a bot or a preset)
Func ReadConfigFromJson($jsonString, $includeMainSelection = True)
	Local $jsonObject = _JSON_Parse($jsonString)

	If $includeMainSelection Then
		$farm_name = _JSON_Get($jsonObject, 'main.farm')
	EndIf
	Local $lootConfig = _JSON_Get($jsonObject, 'main.loot_configuration')
	If $lootConfig <> Null And $lootConfig <> '' Then $loot_configuration = $lootConfig

	Local $weaponSlot = _JSON_Get($jsonObject, 'run.weapon_slot')
	$weaponSlot = _Max($weaponSlot, 0)
	$weaponSlot = _Min($weaponSlot, 4)
	$run_options_cache['run.weapon_slot'] = $weaponSlot

	$bags_count = _JSON_Get($jsonObject, 'run.bags_count')
	$bags_count = _Max($bags_count, 1)
	$bags_count = _Min($bags_count, 5)
	$run_options_cache['run.bags_count'] = $bags_count

	$district_name = _JSON_Get($jsonObject, 'run.district')
	$run_options_cache['run.district'] = $district_name

	Local $renderingDisabled = _JSON_Get($jsonObject, 'run.disable_rendering')
	$rendering_enabled = Not $renderingDisabled

	; TODO/FIXME: simplify by iterating over JSON leaves
	$run_options_cache['run.loop_mode'] = _JSON_Get($jsonObject, 'run.loop_mode')
	$run_options_cache['run.hard_mode'] = _JSON_Get($jsonObject, 'run.hard_mode')
	$run_options_cache['run.farm_materials_mid_run'] = _JSON_Get($jsonObject, 'run.farm_materials_mid_run')
	$run_options_cache['run.consume_consumables'] = _JSON_Get($jsonObject, 'run.consume_consumables')
	$run_options_cache['run.use_consets'] = _JSON_Get($jsonObject, 'run.use_consets')
	$run_options_cache['run.use_scrolls'] = _JSON_Get($jsonObject, 'run.use_scrolls')
	$run_options_cache['run.use_legionnaire'] = _JSON_Get($jsonObject, 'run.use_legionnaire')
	; Missing from configurations saved before these options existed: off
	$run_options_cache['run.use_scouting_items'] = _JSON_Get($jsonObject, 'run.use_scouting_items') == True
	$run_options_cache['run.use_trifecta'] = _JSON_Get($jsonObject, 'run.use_trifecta') == True
	$run_options_cache['run.use_feast'] = _JSON_Get($jsonObject, 'run.use_feast') == True
	$run_options_cache['run.sort_items'] = _JSON_Get($jsonObject, 'run.sort_items')
	$run_options_cache['run.sort_items'] = _JSON_Get($jsonObject, 'run.sort_items')
	$run_options_cache['run.collect_data'] = _JSON_Get($jsonObject, 'run.collect_data')
	$run_options_cache['run.go_offline'] = _JSON_Get($jsonObject, 'run.go_offline')
	$run_options_cache['run.flash_whisper'] = _JSON_Get($jsonObject, 'run.flash_whisper')
	$run_options_cache['run.donate_faction_points'] = _JSON_Get($jsonObject, 'run.donate_faction_points')
	$run_options_cache['run.buy_faction_resources'] = _JSON_Get($jsonObject, 'run.buy_faction_resources')
	$run_options_cache['run.buy_faction_scrolls'] = _JSON_Get($jsonObject, 'run.buy_faction_scrolls')

	$run_options_cache['team.automatic_team_setup'] = _JSON_Get($jsonObject, 'team.automatic_team_setup')
	$run_options_cache['team.hero_1'] = _JSON_Get($jsonObject, 'team.hero_1')
	$run_options_cache['team.hero_2'] = _JSON_Get($jsonObject, 'team.hero_2')
	$run_options_cache['team.hero_3'] = _JSON_Get($jsonObject, 'team.hero_3')
	$run_options_cache['team.hero_4'] = _JSON_Get($jsonObject, 'team.hero_4')
	$run_options_cache['team.hero_5'] = _JSON_Get($jsonObject, 'team.hero_5')
	$run_options_cache['team.hero_6'] = _JSON_Get($jsonObject, 'team.hero_6')
	$run_options_cache['team.hero_7'] = _JSON_Get($jsonObject, 'team.hero_7')
	$run_options_cache['team.load_all_builds'] = _JSON_Get($jsonObject, 'team.load_all_builds')
	$run_options_cache['team.load_player_build'] = _JSON_Get($jsonObject, 'team.load_player_build')
	$run_options_cache['team.load_hero_1_build'] = _JSON_Get($jsonObject, 'team.load_hero_1_build')
	$run_options_cache['team.load_hero_2_build'] = _JSON_Get($jsonObject, 'team.load_hero_2_build')
	$run_options_cache['team.load_hero_3_build'] = _JSON_Get($jsonObject, 'team.load_hero_3_build')
	$run_options_cache['team.load_hero_4_build'] = _JSON_Get($jsonObject, 'team.load_hero_4_build')
	$run_options_cache['team.load_hero_5_build'] = _JSON_Get($jsonObject, 'team.load_hero_5_build')
	$run_options_cache['team.load_hero_6_build'] = _JSON_Get($jsonObject, 'team.load_hero_6_build')
	$run_options_cache['team.load_hero_7_build'] = _JSON_Get($jsonObject, 'team.load_hero_7_build')
	$run_options_cache['team.player_build'] = _JSON_Get($jsonObject, 'team.player_build')
	$run_options_cache['team.hero_1_build'] = _JSON_Get($jsonObject, 'team.hero_1_build')
	$run_options_cache['team.hero_2_build'] = _JSON_Get($jsonObject, 'team.hero_2_build')
	$run_options_cache['team.hero_3_build'] = _JSON_Get($jsonObject, 'team.hero_3_build')
	$run_options_cache['team.hero_4_build'] = _JSON_Get($jsonObject, 'team.hero_4_build')
	$run_options_cache['team.hero_5_build'] = _JSON_Get($jsonObject, 'team.hero_5_build')
	$run_options_cache['team.hero_6_build'] = _JSON_Get($jsonObject, 'team.hero_6_build')
	$run_options_cache['team.hero_7_build'] = _JSON_Get($jsonObject, 'team.hero_7_build')
EndFunc


;~ Writes current config to a json string
Func WriteConfigToJson()
	Local $jsonObject
	; TODO/FIXME: simplify by iterating over map keys
	_JSON_addChangeDelete($jsonObject, 'main.farm', $farm_name)
	_JSON_addChangeDelete($jsonObject, 'main.loot_configuration', $loot_configuration)
	_JSON_addChangeDelete($jsonObject, 'run.loop_mode', $run_options_cache['run.loop_mode'])
	_JSON_addChangeDelete($jsonObject, 'run.hard_mode', $run_options_cache['run.hard_mode'])
	_JSON_addChangeDelete($jsonObject, 'run.farm_materials_mid_run', $run_options_cache['run.farm_materials_mid_run'])
	_JSON_addChangeDelete($jsonObject, 'run.consume_consumables', $run_options_cache['run.consume_consumables'])
	_JSON_addChangeDelete($jsonObject, 'run.use_consets', $run_options_cache['run.use_consets'])
	_JSON_addChangeDelete($jsonObject, 'run.use_scrolls', $run_options_cache['run.use_scrolls'])
	_JSON_addChangeDelete($jsonObject, 'run.use_legionnaire', $run_options_cache['run.use_legionnaire'])
	_JSON_addChangeDelete($jsonObject, 'run.use_scouting_items', $run_options_cache['run.use_scouting_items'])
	_JSON_addChangeDelete($jsonObject, 'run.use_trifecta', $run_options_cache['run.use_trifecta'])
	_JSON_addChangeDelete($jsonObject, 'run.use_feast', $run_options_cache['run.use_feast'])
	_JSON_addChangeDelete($jsonObject, 'run.sort_items', $run_options_cache['run.sort_items'])
	_JSON_addChangeDelete($jsonObject, 'run.collect_data', $run_options_cache['run.collect_data'])
	_JSON_addChangeDelete($jsonObject, 'run.go_offline', $run_options_cache['run.go_offline'])
	_JSON_addChangeDelete($jsonObject, 'run.flash_whisper', $run_options_cache['run.flash_whisper'])
	_JSON_addChangeDelete($jsonObject, 'run.donate_faction_points', $run_options_cache['run.donate_faction_points'])
	_JSON_addChangeDelete($jsonObject, 'run.buy_faction_resources', $run_options_cache['run.buy_faction_resources'])
	_JSON_addChangeDelete($jsonObject, 'run.buy_faction_scrolls', $run_options_cache['run.buy_faction_scrolls'])
	_JSON_addChangeDelete($jsonObject, 'run.weapon_slot', $run_options_cache['run.weapon_slot'])
	_JSON_addChangeDelete($jsonObject, 'run.bags_count', $run_options_cache['run.bags_count'])
	_JSON_addChangeDelete($jsonObject, 'run.district', $run_options_cache['run.district'])
	_JSON_addChangeDelete($jsonObject, 'run.disable_rendering', Not $rendering_enabled)

	_JSON_addChangeDelete($jsonObject, 'team.automatic_team_setup', $run_options_cache['team.automatic_team_setup'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_1', $run_options_cache['team.hero_1'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_2', $run_options_cache['team.hero_2'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_3', $run_options_cache['team.hero_3'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_4', $run_options_cache['team.hero_4'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_5', $run_options_cache['team.hero_5'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_6', $run_options_cache['team.hero_6'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_7', $run_options_cache['team.hero_7'])
	_JSON_addChangeDelete($jsonObject, 'team.load_all_builds', $run_options_cache['team.load_all_builds'])
	_JSON_addChangeDelete($jsonObject, 'team.load_player_build', $run_options_cache['team.load_player_build'])
	_JSON_addChangeDelete($jsonObject, 'team.load_hero_1_build', $run_options_cache['team.load_hero_1_build'])
	_JSON_addChangeDelete($jsonObject, 'team.load_hero_2_build', $run_options_cache['team.load_hero_2_build'])
	_JSON_addChangeDelete($jsonObject, 'team.load_hero_3_build', $run_options_cache['team.load_hero_3_build'])
	_JSON_addChangeDelete($jsonObject, 'team.load_hero_4_build', $run_options_cache['team.load_hero_4_build'])
	_JSON_addChangeDelete($jsonObject, 'team.load_hero_5_build', $run_options_cache['team.load_hero_5_build'])
	_JSON_addChangeDelete($jsonObject, 'team.load_hero_6_build', $run_options_cache['team.load_hero_6_build'])
	_JSON_addChangeDelete($jsonObject, 'team.load_hero_7_build', $run_options_cache['team.load_hero_7_build'])
	_JSON_addChangeDelete($jsonObject, 'team.player_build', $run_options_cache['team.player_build'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_1_build', $run_options_cache['team.hero_1_build'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_2_build', $run_options_cache['team.hero_2_build'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_3_build', $run_options_cache['team.hero_3_build'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_4_build', $run_options_cache['team.hero_4_build'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_5_build', $run_options_cache['team.hero_5_build'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_6_build', $run_options_cache['team.hero_6_build'])
	_JSON_addChangeDelete($jsonObject, 'team.hero_7_build', $run_options_cache['team.hero_7_build'])

	Return _JSON_Generate($jsonObject)
EndFunc
#EndRegion Load/Save configuration


#Region Setup
;~ Fill the map of farms with the farms and their details
Func FillFarmMap()
	;					Farm Name						Farm function					Inventory space		Farm duration
	AddFarmToFarmMap(	'Asuran',						AsuranTitleFarm,				5,					$ASURAN_FARM_DURATION)
	AddFarmToFarmMap(	'Boreal',						BorealChestFarm,				5,					$BOREAL_FARM_DURATION)
	AddFarmToFarmMap(	'Bukdek Byway',					BukdekBywayFarm,				5,					$BUKDEK_FARM_DURATION)
	AddFarmToFarmMap(	'CoF',							CoFFarm,						5,					$COF_FARM_DURATION)
	AddFarmToFarmMap(	'Corsairs',						CorsairsFarm,					5,					$CORSAIRS_FARM_DURATION)
	AddFarmToFarmMap(	'Deldrimor',					DeldrimorFarm,					10,					$DELDRIMOR_FARM_DURATION)
	AddFarmToFarmMap(	'Drake Flesh',					DrakeFleshFarm,					5,					$DRAKE_FLESH_FARM_DURATION)
	AddFarmToFarmMap(	'Dragon Moss',					DragonMossFarm,					5,					$DRAGONMOSS_FARM_DURATION)
	AddFarmToFarmMap(	'Eden Iris',					EdenIrisFarm,					2,					$IRIS_FARM_DURATION)
	AddFarmToFarmMap(	'Feathers',						FeathersFarm,					10,					$FEATHERS_FARM_DURATION)
	AddFarmToFarmMap(	'Feathers Sin',						FeathersFarmSinDerv,				10,					$FEATHERS_SIN_DERV_FARM_DURATION)
	AddFarmToFarmMap(	'Feathers Sin Fast',				FeathersFarmSinFast,				10,					$FEATHERS_SIN_FAST_FARM_DURATION)
	AddFarmToFarmMap(	'Follower',						FollowerFarm,					5,					30 * 60 * 1000)
	AddFarmToFarmMap(	'FoW',							FoWFarm,						15,					$FOW_FARM_DURATION)
	AddFarmToFarmMap(	'FoW Tower of Courage',			FoWToCFarm,						10,					$FOW_TOC_FARM_DURATION)
	AddFarmToFarmMap(	'Focus Hanaku',						FocusHanakuFarm,					5,					$HANAKU_FARM_DURATION)
	AddFarmToFarmMap(	'Froggy',						FroggyFarm,						10,					$FROGGY_FARM_DURATION)
	AddFarmToFarmMap(	'Froggy no builds',				FroggyNoBuildsFarm,				10,					$FROGGY_FARM_DURATION)
	AddFarmToFarmMap(	'Froggy Hero Panels Test',		FroggyHeroPanelsPseudoFarm,		0,					$FROGGY_HERO_PANELS_TEST_DURATION)
	AddFarmToFarmMap(	'Gemstones',					GemstonesFarm,					10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones no builds',			GemstonesNoBuildsFarm,			10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones HM',			GemstonesHardModeFarm,			10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones HM Grail',	GemstonesHardModeGrailFarm,		10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones HM Armor',	GemstonesHardModeArmorFarm,		10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones HM Essence',	GemstonesHardModeEssenceFarm,	10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones HM Grail nb',	GemstonesHardModeGrailNoBuildsFarm,	10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones HM Armor nb',	GemstonesHardModeArmorNoBuildsFarm,	10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstones HM Essence nb',	GemstonesHardModeEssenceNoBuildsFarm,	10,					$GEMSTONES_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstone Margonite',			GemstoneMargoniteFarm,			10,					$GEMSTONE_MARGONITE_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstone Stygian',				GemstoneStygianFarm,			10,					$GEMSTONE_STYGIAN_FARM_DURATION)
	AddFarmToFarmMap(	'Gemstone Torment',				GemstoneTormentFarm,			10,					$GEMSTONE_TORMENT_FARM_DURATION)
	AddFarmToFarmMap(	'Glint Challenge',				GlintChallengeFarm,				5,					$GLINT_CHALLENGE_DURATION)
	AddFarmToFarmMap(	'Jade Brotherhood',				JadeBrotherhoodFarm,			5,					$JADEBROTHERHOOD_FARM_DURATION)
	AddFarmToFarmMap(	'Kappa',							KappaFarm,							5,					$KAPPA_FARM_DURATION)
	AddFarmToFarmMap(	'Kilroy',						KilroyFarm,						10,					$KILROY_FARM_DURATION)
	AddFarmToFarmMap(	'Missing Daughter',				MissingDaughterFarm,			5,					$MISSING_DAUGHTER_FARM_DURATION)
	AddFarmToFarmMap(	'Kournans',						KournansFarm,					5,					$KOURNANS_FARM_DURATION)
	AddFarmToFarmMap(	'Kurzick Ferndale',				KurzickFerndaleFarm,			15,					$KURZICKS_FERNDALE_DURATION)
	AddFarmToFarmMap(	'Kurzick Drazach',				KurzickDrazachFarm,				10,					$KURZICKS_DRAZACH_DURATION)
	AddFarmToFarmMap(	'LDOA',							LDOATitleFarm,					0,					$LDOA_FARM_DURATION)
	AddFarmToFarmMap(	'Lightbringer',					LightbringerFarm,				5,					$LIGHTBRINGER_FARM_DURATION)
	AddFarmToFarmMap(	'Lightbringer & Sunspear',		LightbringerSunspearFarm,		10,					$LIGHTBRINGER_SUNSPEAR_FARM_DURATION)
	AddFarmToFarmMap(	'LuxonMQ',						LuxonMountQinkaiFarm,			10,					$LUXONS_MOUNT_QINKAI_DURATION)
	AddFarmToFarmMap(	'LuxonSS',						LuxonSilentSurfFarm,			10,					$LUXONS_SILENT_SURF_DURATION)
	AddFarmToFarmMap(	'Mantids',						MantidsFarm,					5,					$MANTIDS_FARM_DURATION)
	AddFarmToFarmMap(	'Ministerial Commendations',	MinisterialCommendationsFarm,	5,					$COMMENDATIONS_FARM_DURATION)
	AddFarmToFarmMap(	'Ministerial Com. Sin',		MinisterialCommendationsSinFarm,		5,					$COMMENDATIONS_SIN_FARM_DURATION)
	AddFarmToFarmMap(	'Ministerial Com. Sin no builds',	MinisterialCommendationsSinNoBuildsFarm,	5,					$COMMENDATIONS_SIN_FARM_DURATION)
	AddFarmToFarmMap(	'Minotaurs',					MinotaursFarm,					5,					$MINOTAURS_FARM_DURATION)
	AddFarmToFarmMap(	'Nexus Challenge',				NexusChallengeFarm,				5,					$NEXUS_CHALLENGE_FARM_DURATION)
	AddFarmToFarmMap(	'Norn',							NornTitleFarm,					5,					$NORN_FARM_DURATION)
	AddFarmToFarmMap(	'Omni Farm',					OmniFarm,						5,					5 * 60 * 1000)
	AddFarmToFarmMap(	'Outcast Halcyon',					OutcastHalcyonFarm,				5,					$OUTCAST_HALCYON_FARM_DURATION)
	AddFarmToFarmMap(	'Rhea''s Crater',				OutcastRheasCraterChestFarm,		5,					$OUTCAST_RHEAS_CRATER_FARM_DURATION)
	AddFarmToFarmMap(	'Pongmei',						PongmeiChestFarm,				5,					$PONGMEI_FARM_DURATION)
	AddFarmToFarmMap(	'Pongmei Sin',					PongmeiSinChestFarm,				5,					$PONGMEI_SIN_FARM_DURATION)
	AddFarmToFarmMap(	'Barbarous Shore',			BarbarousShoreChestFarm,		5,					$BARBAROUS_SHORE_FARM_DURATION)
	AddFarmToFarmMap(	'Barbarous Shore Full',			BarbarousShoreFullChestFarm,	5,					$BARBAROUS_SHORE_FULL_FARM_DURATION)
	AddFarmToFarmMap(	'NF Q8 Chest Run',			NfQ8ChestFarm,				5,					$NFQ8_CHESTRUNNER_FARM_DURATION)
	AddFarmToFarmMap(	'Brightclaw',							BrightclawFarm,					5,					5 * 60 * 1000)
	AddFarmToFarmMap(	'Wingstorm',							WingstormFarm,					5,					$WINGSTORM_RUN_TIMEOUT_MS)
	AddFarmToFarmMap(	'Zodiac',							ZodiacFarm,						10,					$ZODIAC_FARM_DURATION)
	AddFarmToFarmMap(	'Buying Bones',					BoneBuyerFarm,					5,					$BONE_BUYER_DURATION)
	AddFarmToFarmMap(	'Buying Dust',					DustBuyerFarm,					5,					$DUST_BUYER_DURATION)
	AddFarmToFarmMap(	'Buying All',					BuyAllFarm,					5,					$BUY_ALL_DURATION)
	AddFarmToFarmMap(	'Buying Feathers',				FeatherBuyerFarm,				5,					$FEATHER_BUYER_DURATION)
	AddFarmToFarmMap(	'Buying Granite',				GraniteBuyerFarm,				5,					$GRANITE_BUYER_DURATION)
	AddFarmToFarmMap(	'Buying Iron',					IronBuyerFarm,					5,					$IRON_BUYER_DURATION)
	AddFarmToFarmMap(	'Buying Consets',				ConsetBuyerFarm,				5,					$CONSET_BUY_DURATION)
	AddFarmToFarmMap(	'Path Recorder',					PathActionRecorderFarm,			0,					$PATH_ACTION_RECORDER_DURATION)
	AddFarmToFarmMap(	'Raptors',						RaptorsFarm,					5,					$RAPTORS_FARM_DURATION)
	AddFarmToFarmMap(	'Sell, Salvage, Stash',		SharedLootForceInventoryClear,	0,					2 * 60 * 1000)
	AddFarmToFarmMap(	'Skale Fins',					SkaleFinsFarm,					5,					$SKALE_FINS_FARM_DURATION)
	AddFarmToFarmMap(	'Siege Golems',				SiegeGolemsFarm,				5,				$SIEGE_GOLEMS_FARM_DURATION)
	AddFarmToFarmMap(	'Skrees',						SkreesFarm,						10,					$SKREES_FARM_DURATION)
	AddFarmToFarmMap(	'SoO',							SoOFarm,						15,					$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'SoO Celerity',					SoOCelerityFarm,				15,					$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'SoO Celerity + Armor',			SoOCelerityArmorFarm,			15,					$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'SoO Celerity last level',			SoOCelerityLastFloorFarm,			15,					$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'SoO Celerity + Armor no builds',	SoOCelerityNoBuildsFarm,		15,					$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'SoO Celerity no builds',		SoOCelerityOnlyNoBuildsFarm,	15,					$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'SoO no builds',			SoONoBuildsFarm,			15,					$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'SoO no builds Celerity last level',	SoOCelerityLastFloorNoBuildsFarm,	15,			$SOO_FARM_DURATION)
	AddFarmToFarmMap(	'Spirit Slaves',				SpiritSlavesFarm,				5,					$SPIRIT_SLAVES_FARM_DURATION)
	AddFarmToFarmMap(	'Spirit Slaves Sin',			SpiritSlavesSinFarm,			5,					$SSS_FARM_DURATION)
	AddFarmToFarmMap(	'Sunspear Armor',				SunspearArmorFarm,				5,					$SUNSPEAR_ARMOR_FARM_DURATION)
	AddFarmToFarmMap(	'Tasca',						TascaChestFarm,					5,					$TASCA_FARM_DURATION)
	AddFarmToFarmMap(	'Wajjun Bazaar',				WajjunBazarRun,					5,					$WAJJUN_BAZAR_FARM_DURATION)
	AddFarmToFarmMap(	'Am Fah 600 Spirit Bond',	AmFah600SpiritBondRun,			5,					$AMFAH600_SB_FARM_DURATION)
	AddFarmToFarmMap(	'Tunnels Forsaken',			TunnelsOfTheForsakenFarm,		5,					$TUNNELS_OF_THE_FORSAKEN_FARM_DURATION)
	AddFarmToFarmMap(	'Tunnels Forsaken Custom',		TunnelsOfTheForsakenCustomFarm,	5,					$TUNNELS_FORSAKEN_CUSTOM_DURATION)
	AddFarmToFarmMap(	'Underworld',					UnderworldFarm,					5,					$UW_DURATION)
	AddFarmToFarmMap(	'Underworld Plains Trainer',	UnderworldPlainsTrainerFarm,	0,					$UWPT_TARGET_LOOP_DURATION_MS)
	AddFarmToFarmMap(	'UW Chamber Traps',				UWChamberTrapsFarm,				5,					$UWCT_FARM_DURATION)
	AddFarmToFarmMap(	'UnderworldPantheon',			UnderworldFarmPantheon,		    5,					$UW_FARM_PANTHEON_DURATION)
	AddFarmToFarmMap(	'Vaettirs',						VaettirsFarm,					5,					$VAETTIRS_FARM_DURATION)
	AddFarmToFarmMap(	'Varajar Berserkers',			VarajarBerserkersFarm,			5,					$VARAJAR_BERSERKERS_FARM_DURATION)
	AddFarmToFarmMap(	'Varajar Berserkers Path Record',	VarajarBerserkersPathRecordFarm,	5,					$VARAJAR_BERSERKERS_PATH_RECORD_DURATION)
	AddFarmToFarmMap(	'Vanguard',						VanguardTitleFarm,				5,					$VANGUARD_TITLE_FARM_DURATION)
	AddFarmToFarmMap(	'Vanquish Blacktide Lahtenda',		VanquishBlackTideLahtendaFarm,	5,					$VANQBT_RUN_TIMEOUT_MS)
	AddFarmToFarmMap(	'Auto Vanquish',					AutoVanquishFarm,				5,					$AUTO_VANQUISH_DURATION)
	AddFarmToFarmMap(	'Auto Explore',					AutoExploreFarm,				5,					$AUTO_EXPLORE_DURATION)
	For $i = 0 To UBound($TITLE_TOUR_FARMS) - 1
		AddFarmToFarmMap($TITLE_TOUR_FARMS[$i][0], TitleTourFarm, $TITLE_TOUR_INVENTORY_SPACE, $TITLE_TOUR_DURATION)
	Next
	AddFarmToFarmMap(	'Vanquish Jokanur Zehlon',			VanquishFarm,					5,					$VANQ_RUN_TIMEOUT_MS)
	AddFarmToFarmMap(	'Voltaic',						VoltaicFarm,					10,					$VOLTAIC_FARM_DURATION)
	AddFarmToFarmMap(	'Voltaic no builds',			VoltaicNoBuildsFarm,			10,					$VOLTAIC_FARM_DURATION)
	AddFarmToFarmMap(	'Voltaic no builds Armor',		VoltaicNoBuildsArmorFarm,		10,					$VOLTAIC_FARM_DURATION)
	AddFarmToFarmMap(	'Voltaic no builds Celerity',	VoltaicNoBuildsCelerityFarm,	10,					$VOLTAIC_FARM_DURATION)
	AddFarmToFarmMap(	'Voltaic no builds Grail',		VoltaicNoBuildsGrailFarm,		10,					$VOLTAIC_FARM_DURATION)
	AddFarmToFarmMap(	'VSF Perma Tank',				VSFPermaTankFarm,				5,					$VSF_PERMA_TANK_FARM_DURATION)
	AddFarmToFarmMap(	'VSF Perma Tank Thommis',		VSFPermaTankThommisFarm,		5,					$VSF_PERMA_TANK_THOMMIS_FARM_DURATION)
	AddFarmToFarmMap(	'Warden Farm',					WardenFarm,					5,					$WARDEN_FARM_DURATION)
	AddFarmToFarmMap(	'War Supply Keiran',			WarSupplyKeiranFarm,			10,					$WAR_SUPPLY_FARM_DURATION)
	AddFarmToFarmMap(	'Action Recorder',				ActionRecorderFarm,				0,					$ACTION_RECORDER_DURATION)
	AddFarmToFarmMap(	'Action Playback',				ActionPlaybackFarm,				5,					$ACTION_PLAYBACK_DURATION)
	AddFarmToFarmMap(	'Manual Mode',					ManualMode,						0,					2 * 60 * 1000)
	AddFarmToFarmMap(	'Storage',						SharedLootForceInventoryClear,	5,					2 * 60 * 1000)
	AddFarmToFarmMap(	'Tonic Spammer',				AutomaticTonicConsumer,			5,					30 * 60 * 1000)
	AddFarmToFarmMap(	'Tests',						RunTests,						0,					2 * 60 * 1000)
	AddFarmToFarmMap(	'Test Suite',					RunTestSuite,					0,					5 * 60 * 1000)
	AddFarmToFarmMap(	'Pathing Map Dump',				AutoSweepDumpPathingFarm,	0,					2 * 60 * 1000)
	AddFarmToFarmMap(	'Dump Party Builds',			DumpPartyBuilds,				0,					2 * 60 * 1000)
	RegisterRecordedBots()
EndFunc


;~ Add the recordings of the src folders to the map of farms: recorded bots and campaigns. Called again to reload them.
Func RegisterRecordedBots()
	Local $farms = MapKeys($recorded_bot_files)
	For $i = 0 To UBound($farms) - 1
		MapRemove($farm_map, $farms[$i])
	Next
	$farms = MapKeys($campaign_farms)
	For $i = 0 To UBound($farms) - 1
		MapRemove($farm_map, $farms[$i])
	Next
	RecordedBotsScan()
	$farms = MapKeys($recorded_bot_files)
	For $i = 0 To UBound($farms) - 1
		AddFarmToFarmMap($farms[$i], RecordedBotFarm, 5, $RECORDED_BOT_DURATION)
	Next
	$farms = MapKeys($campaign_farms)
	For $i = 0 To UBound($farms) - 1
		AddFarmToFarmMap($farms[$i], CampaignFarm, 5, $CAMPAIGN_FARM_DURATION)
	Next
EndFunc


;~ Reset the setups of the bots when porting to a city for instance
Func ResetBotsSetups()
	$global_farm_setup						= False
	$boreal_farm_setup						= False
	$drake_flesh_farm_setup					= False
	$dm_farm_setup							= False
	$feathers_farm_setup					= False
	$feathers_sin_derv_farm_setup		= False
	$feathers_sin_fast_farm_setup		= False
	$froggy_farm_setup						= False
	$hanaku_farm_setup						= False
	$iris_farm_setup						= False
	$jade_brotherhood_farm_setup			= False
	$kappa_farm_setup						= False
	$missing_daughter_farm_setup			= False
	$kournans_farm_setup					= False
	$ldoa_farm_setup						= False
	$lightbringer_farm_setup				= False
	$mantids_farm_setup						= False
	$outcast_rheas_crater_farm_setup		= False
	$pongmei_farm_setup						= False
	$pongmei_sin_farm_setup					= False
	$nfq8_farm_setup						= False
	$raptors_farm_setup						= False
	$skrees_farm_setup						= False
	$soo_farm_setup							= False
	$spirit_slaves_farm_setup				= False
	$spirit_slaves_sin_farm_setup		= False
	$tasca_farm_setup						= False
	$wajjun_bazar_run_setup				= False
	$amfah600_sb_setup_done				= False
	$amfah600_sb_maintained_precast_done	= False
	$tunnels_of_the_forsaken_farm_setup		= False
	$tunnels_forsaken_custom_setup			= False
	$vaettirs_farm_setup					= False
	$vanq_setup_done					= False
	$vanqbt_setup_done					= False
	$warden_farm_setup					= False
	$vsf_setup_done						= False
	$wingstorm_farm_setup				= False
	$uwpt_setup_done						= False
	; Those do not need to be reset - party did not change, build did not change, and there is no need to refresh portal
	; BUT those bots MUST tp to the correct map on every loop
	;$cof_farm_setup						= False
	;$corsairs_farm_setup					= False
	;$follower_setup						= False
	;$fow_farm_setup						= False
	;$gemstones_farm_setup					= False
	;$gemstone_margonite_farm_setup			= False
	;$gemstone_stygian_farm_setup			= False
	;$gemstone_torment_farm_setup			= False
	;$glint_challenge_setup					= False
	;$lightbringer_farm_setup				= False
	;$ministerial_commendations_farm_setup	= False
	;$uw_farm_setup							= False
	;$voltaic_farm_setup					= False
	;$warsupply_farm_setup					= False
EndFunc


;~ Setup executed for all farms - setup weapon slots, player and team builds if provided
Func GeneralFarmSetup()
	Local $weaponSlot = $run_options_cache['run.weapon_slot']
	If $weaponSlot <> 0 Then
		Info('Setting player weapon slot to ' & $weaponSlot & ' according to GUI settings')
		ChangeWeaponSet($weaponSlot)
		Sleep(500)
	EndIf
	If $run_options_cache['team.automatic_team_setup'] Then
		; Need to be in an outpost to change team and builds
		If GetMapType() <> $ID_OUTPOST Then TravelToOutpost($ID_EYE_OF_THE_NORTH)
		SetupPlayerUsingGlobalSettings()
		SetupTeamUsingGlobalSettings()
	EndIf
	If $character_name <> '' Then
		If $run_options_cache['run.go_offline'] Or Int(@HOUR) >= 22 Or Int(@HOUR) < 12 Then
			SetPlayerStatus(0)
		Else
			SetPlayerStatus(3)
		EndIf
		If $run_options_cache['run.flash_whisper'] Then EnableWhisperFlash()
	EndIf

	SetupPlayerBuildOverrides()

	$global_farm_setup = True
EndFunc


;~ Helper to add farms into map in a one-liner
Func AddFarmToFarmMap($farmName, $farmFunction, $farmInventorySpace, $farmDuration)
	Local $farmArray[] = [$farmName, $farmFunction, $farmInventorySpace, $farmDuration]
	$farm_map[$farmName] = $farmArray
EndFunc


;~ Return if team automatic setup is enabled
Func IsTeamAutoSetup()
	Return $run_options_cache['team.automatic_team_setup']
EndFunc


;~ Setup player build from global settings (from GUI or JSON)
Func SetupPlayerUsingGlobalSettings()
	If $run_options_cache['team.load_player_build'] Then
		If HeroHasTemplate(0, $run_options_cache['team.player_build']) Then
			Info('Player: template already loaded, skipping')
		Else
			Info('Loading player build from GUI')
			LoadSkillTemplate($run_options_cache['team.player_build'])
			RandomSleep(500)
		EndIf
	EndIf
EndFunc


;~ Auto-detect player build and wire up specialized combat/maintenance routines
Func SetupPlayerBuildOverrides()
	If GetHeroProfession(0) <> $ID_PARAGON Then Return
	For $i = 1 To 8
		If GetSkillbarSkillID($i) == $ID_HEROIC_REFRAIN Then
			SetupHRAdrenalineBuild()
			Return
		EndIf
	Next
EndFunc


;~ Setup team build from global settings (from GUI or JSON)
Func SetupTeamUsingGlobalSettings($teamSize = $ID_TEAM_SIZE_LARGE)
	Info('Setting up team according to GUI settings')
	LeaveParty()
	; Could use Eval(), it is shorter but also kind of dirty
	For $i = 1 To $ID_TEAM_SIZE_LARGE - 1
		Local $hero = $run_options_cache['team.hero_' & $i]
		If $hero <> '' Then
			AddHero($HERO_IDS_FROM_NAMES[$hero])
			If $run_options_cache['team.load_hero_' & $i & '_build'] Then
				RandomSleep(500)
				If HeroHasTemplate($i, $run_options_cache['team.hero_' & $i & '_build']) Then
					Info('Hero ' & $i & ' (' & $hero & '): template already loaded, skipping')
				Else
					Info('Loading hero ' & $i & ' build from GUI')
					LoadSkillTemplate($run_options_cache['team.hero_' & $i & '_build'], $i)
				EndIf
			EndIf
		EndIf
	Next
EndFunc


Func IsHardmodeEnabled()
	Return $run_options_cache['run.hard_mode']
EndFunc


Func SwitchToHardModeIfEnabled()
	If IsHardmodeEnabled() Then
		SwitchMode($ID_HARD_MODE)
	Else
		SwitchMode($ID_NORMAL_MODE)
	EndIf
EndFunc


;~ Older configurations saved a few material names in plural, which silently disabled their options
Func MigrateLegacyInventoryCacheKeys()
	MigrateInventoryCacheKeySuffix('Onyx Gemstones', 'Onyx Gemstone')
	MigrateInventoryCacheKeySuffix('Lumps of Charcoal', 'Lump of Charcoal')
	MigrateInventoryCacheKeySuffix('Leather Squares', 'Leather Square')
EndFunc


Func MigrateInventoryCacheKeySuffix($legacyName, $canonicalName)
	For $key In MapKeys($inventory_management_cache)
		If StringRight($key, StringLen($legacyName) + 1) <> '.' & $legacyName Then ContinueLoop
		$inventory_management_cache[StringLeft($key, StringLen($key) - StringLen($legacyName)) & $canonicalName] = $inventory_management_cache[$key]
		MapRemove($inventory_management_cache, $key)
	Next
EndFunc


;~ Fill the inventory cache with additional derived data
Func BuildInventoryDerivedFlags()
	; -------- Pickup --------
	Local $pickupSomething = IsAnyChecked('Pick up items')
	$inventory_management_cache['@pickup.something'] = $pickupSomething
	$inventory_management_cache['@pickup.nothing'] = Not $pickupSomething
	Local $pickupSomeWeapons = IsAnyChecked('Pick up items.Weapons and offhands')
	$inventory_management_cache['@pickup.weapons.something'] = $pickupSomeWeapons
	$inventory_management_cache['@pickup.weapons.nothing'] = Not $pickupSomeWeapons

	; -------- Identify --------
	Local $identifySomething = IsAnyChecked('Identify items')
	$inventory_management_cache['@identify.something'] = $identifySomething
	$inventory_management_cache['@identify.nothing'] = Not $identifySomething

	; -------- Salvage --------
	Local $salvageSomething = IsAnyChecked('Salvage items')
	$inventory_management_cache['@salvage.something'] = $salvageSomething
	$inventory_management_cache['@salvage.nothing'] = Not $salvageSomething
	Local $salvageSomeWeapons = IsAnyChecked('Salvage items.Weapons and offhands')
	$inventory_management_cache['@salvage.weapons.something'] = $salvageSomeWeapons
	$inventory_management_cache['@salvage.weapons.nothing'] = Not $salvageSomeWeapons
	Local $salvageSomeSalvageables = IsAnyChecked('Salvage items.Armor salvageables')
	$inventory_management_cache['@salvage.salvageables.something'] = $salvageSomeSalvageables
	$inventory_management_cache['@salvage.salvageables.nothing'] = Not $salvageSomeSalvageables
	Local $salvageSomeTrophies = IsAnyChecked('Salvage items.Trophies')
	$inventory_management_cache['@salvage.trophies.something'] = $salvageSomeTrophies
	$inventory_management_cache['@salvage.trophies.nothing'] = Not $salvageSomeTrophies
	Local $salvageSomeMaterials = IsAnyChecked('Salvage items.Rare Materials')
	$inventory_management_cache['@salvage.materials.something'] = $salvageSomeMaterials
	$inventory_management_cache['@salvage.materials.nothing'] = Not $salvageSomeMaterials

	; -------- Sell --------
	Local $sellSomething = IsAnyChecked('Sell items')
	$inventory_management_cache['@sell.something'] = $sellSomething
	$inventory_management_cache['@sell.nothing'] = Not $sellSomething
	Local $sellSomeWeapons = IsAnyChecked('Sell items.Weapons and offhands')
	$inventory_management_cache['@sell.weapons.something'] = $sellSomeWeapons
	$inventory_management_cache['@sell.weapons.nothing'] = Not $sellSomeWeapons

	Local $sellSomeBasicMaterials = IsAnyChecked('Sell items.Basic Materials')
	$inventory_management_cache['@sell.materials.basic.something'] = $sellSomeBasicMaterials
	$inventory_management_cache['@sell.materials.basic.nothing'] = Not $sellSomeBasicMaterials
	Local $sellSomeRareMaterials = IsAnyChecked('Sell items.Rare Materials')
	$inventory_management_cache['@sell.materials.rare.something'] = $sellSomeRareMaterials
	$inventory_management_cache['@sell.materials.rare.nothing'] = Not $sellSomeRareMaterials
	Local $sellSomeMaterials = $sellSomeBasicMaterials Or $sellSomeRareMaterials
	$inventory_management_cache['@sell.materials.something'] = $sellSomeMaterials
	$inventory_management_cache['@sell.materials.nothing'] = Not $sellSomeMaterials

	; -------- Buy --------
	Local $buySomething = IsAnyChecked('Buy items')
	$inventory_management_cache['@buy.something'] = $buySomething
	$inventory_management_cache['@buy.nothing'] = Not $buySomething

	Local $buySomeBasicMaterials = IsAnyChecked('Buy items.Basic Materials')
	$inventory_management_cache['@buy.materials.basic.something'] = $buySomeBasicMaterials
	$inventory_management_cache['@buy.materials.basic.nothing'] = Not $buySomeBasicMaterials
	Local $buySomeRareMaterials = IsAnyChecked('Buy items.Rare Materials')
	$inventory_management_cache['@buy.materials.rare.something'] = $buySomeRareMaterials
	$inventory_management_cache['@buy.materials.rare.nothing'] = Not $buySomeRareMaterials
	Local $buySomeMaterials = $buySomeBasicMaterials Or $buySomeRareMaterials
	$inventory_management_cache['@buy.materials.something'] = $buySomeMaterials
	$inventory_management_cache['@buy.materials.nothing'] = Not $buySomeMaterials

	; -------- Store --------
	Local $storeSomething = IsAnyChecked('Store items')
	$inventory_management_cache['@store.something'] = $storeSomething
	$inventory_management_cache['@store.nothing'] = Not $storeSomething
	Local $storeSomeWeapons = IsAnyChecked('Store items.Weapons and offhands')
	$inventory_management_cache['@store.weapons.something'] = $storeSomeWeapons
	$inventory_management_cache['@store.weapons.nothing'] = Not $storeSomeWeapons
EndFunc


;~ Return if any option at provided path or lower in the tree is checked
Func IsAnyChecked($path)
	Local $pathLength = StringLen($path) + 1
	For $key In MapKeys($inventory_management_cache)
		If Not $inventory_management_cache[$key] Then ContinueLoop
		If $key == $path Then Return True
		If StringLen($key) <= $pathLength Then ContinueLoop
		If StringLeft($key, $pathLength) == ($path & '.') Then Return True
	Next
	Return False
EndFunc


;~ Return checked leaf options under provided path
Func GetAllChecked($map, $path, $minDepth = -1, $maxDepth = -1)
	Local $checkedElements[0]
	Local $pathLength = StringLen($path) + 1

	; Step 1: collect all checked descendants
	For $key In MapKeys($map)
		If Not $map[$key] Then ContinueLoop
		If $key == $path Then ContinueLoop
		If StringLen($key) <= $pathLength Then ContinueLoop
		If StringLeft($key, $pathLength) == ($path & '.') Then
			_ArrayAdd($checkedElements, $key)
		EndIf
	Next

	; Step 2: remove checked parents (keep leaves only)
	Local $size = UBound($checkedElements)
	Local $remove[$size]

	For $i = 0 To $size - 1
		For $j = 0 To $size - 1
			If $i = $j Then ContinueLoop
			If StringLeft($checkedElements[$j], StringLen($checkedElements[$i]) + 1) == $checkedElements[$i] & '.' Then
				$remove[$i] = True
				ExitLoop
			EndIf
		Next
	Next

	Local $leaves[0]
	For $i = 0 To $size - 1
		If Not $remove[$i] Then _ArrayAdd($leaves, $checkedElements[$i])
	Next

	; Step 3: depth filtering
	If $minDepth > 0 Or $maxDepth > 0 Then
		Local $filtered[0]

		For $element In $leaves
			Local $relative = StringTrimLeft($element, $pathLength)
			; Careful - this is AutoIt, size is present in first slot
			Local $depth = UBound(StringSplit($relative, '.')) - 1
			If $minDepth > 0 And $depth < $minDepth Then ContinueLoop
			If $maxDepth > 0 And $depth > $maxDepth Then ContinueLoop

			_ArrayAdd($filtered, $element)
		Next

		Return $filtered
	EndIf

	Return $leaves
EndFunc
#EndRegion Setup


#Region Authentification and Login
;~ Initialize connection to GW with the character name or process ID given
Func Authentification($characterName)
	If ($characterName == '') Then
		Warn('Running without authentification.')
	ElseIf $run_mode == 'HEADLESS' Then
		Info('Running via PID ' & $process_id)
		If InitializeGameClientForGWA2(True) = 0 Then
			MsgBox(0, 'Error', 'Could not find a ProcessID or somewhat <<' & $process_id & '>> ' & VarGetType($process_id) & '')
			Return $FAIL
		EndIf
	Else
		Local $clientIndex = FindClientIndexByCharacterName($characterName)
		If $clientIndex == -1 Then
			MsgBox(0, 'Error', 'Could not find a GW client with a character named <<' & $characterName & '>>')
			Return $FAIL
		Else
			SelectClient($clientIndex)
			OpenDebugLogFile()
			If InitializeGameClientForGWA2(True) = 0 Then
				MsgBox(0, 'Error', 'Failed game initialisation')
				Return $FAIL
			EndIf
		EndIf
		RenameGUI('GW Bot Hub - ' & $characterName)
	EndIf
	Return $SUCCESS
EndFunc
#EndRegion Authentification and Login


Func UpdateHeartbeat()
	WriteSlaveToMaster($slave_index, 'heartbeat', $slave_heartbeat)
	$slave_heartbeat += 1

	Info('Master hearbeat: ' & ReadMasterBroadcast('heartbeat'))
	Local $enableGUICommand = ReadMasterToSlave($slave_index, 'enableGUI')
	Info('Enable GUI order: ' & $enableGUICommand)
	If Not $gui_enabled And $enableGUICommand Then
		CreateBotsHubGUI()
		AdlibRegister('UpdateSharedLootAlert', 500)
		ApplyConfigToGUI()
		FillConfigurationCombo()
		GUISetState(@SW_SHOWNORMAL)
		Info('GW Bot Hub ' & $GW_BOT_HUB_VERSION)
		$gui_enabled = True
	EndIf
	If $gui_enabled And Not $enableGUICommand Then
		GUISetState(@SW_HIDE)
		$gui_enabled = False
	EndIf
EndFunc
