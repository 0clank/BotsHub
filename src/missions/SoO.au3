#CS ===========================================================================
; Author: TDawg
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
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2_Headers.au3'
#include '../../lib/GWA2.au3'
#include '../../lib/Utils.au3'
#include '../utilities/SupportTeam.au3'
#include '../utilities/SharedLootFilter.au3'

Opt('MustDeclareVars', True)

; ==== Constants ====
Global Const $SOO_FARM_INFORMATIONS = 'For best results, do not cheap out on heroes' & @CRLF _
	& 'Team: Razah, Gwen, Olias, Xandra, Ogden, Dunkoro and Kahmu' & @CRLF _
	& 'I recommend using a range build to avoid pulling extra groups in crowded rooms' & @CRLF _
	& '45mn average in NM' & @CRLF _
	& '60mn average in HM with cons (automatically used if HM is on)'

Global Const $ID_SOO_TORCH = 22342
; Detection range wider than approach range ($PLAYER_AGGRO_RANGE=1185) so enemies
; are spotted early and the bot can stop at aggro edge before they detect the player.
Global Const $SOO_AGGRO_RANGE = $RANGE_SPELLCAST + 350

; SoO-specific move+aggro wrappers that approach to aggro edge before engaging.
; This prevents overstepping into groups and alerting all foes simultaneously —
; the first skill hits them by surprise (like MissingDaughter does).
Global $soo_move_aggro_options
$soo_move_aggro_options = CloneMap($default_move_aggro_kill_options)
$soo_move_aggro_options['approachBeforeFight'] = True

Global $soo_flag_move_aggro_options
$soo_flag_move_aggro_options = CloneMap($flag_move_aggro_kill_options)
$soo_flag_move_aggro_options['approachBeforeFight'] = True

Func SoOMoveAggroAndKill($x, $y, $log = '', $range = $SOO_AGGRO_RANGE)
	$soo_move_aggro_options['fightRange'] = $range
	Return MoveAggroAndKill($x, $y, $log, $soo_move_aggro_options)
EndFunc

Func SoOFlagMoveAggroAndKill($x, $y, $log = '', $range = $SOO_AGGRO_RANGE)
	$soo_flag_move_aggro_options['fightRange'] = $range
	Return MoveAggroAndKill($x, $y, $log, $soo_flag_move_aggro_options)
EndFunc



Global Const $SOO_PLAYER_SKILLBAR = 'OgBDk6yMSQf7isDrDHOpDOioCA'



Global Const $SOO_FARM_DURATION = 60 * 60 * 1000
Global Const $MAX_SOO_FARM_DURATION = 80 * 60 * 1000
Global Const $SOO_BOSS_SUMMON_RETRY_MS = 65000
Global Const $SOO_TEAM_ASSEMBLY_PASSES = 4
Global Const $SOO_TEAM_MISSING_FALLBACK_PASSES = 3
Global Const $SOO_TEAM_OUTPOST_RETRIES = 4
Global Const $SOO_SETUP_RECOVERY_COOLDOWN_MS = 12000
Global Const $SOO_SETUP_RUN_TO_DUNGEON_RETRIES = 3
Global Const $SOO_RUN_TO_DUNGEON_TIMEOUT_MS = 15 * 60 * 1000
Global Const $SOO_FLOOR3_SECOND_LOOP_TIMEOUT_MS = 25 * 60 * 1000
Global Const $SOO_FLOOR1_MAX_RECOVERY_PASSES = 4
Global Const $SOO_FLOOR1_FIRST_LOOP_TIMEOUT_MS = 20 * 60 * 1000
Global Const $SOO_CONSECUTIVE_FAIL_GUARD_THRESHOLD = 3
Global Const $SOO_CONSECUTIVE_FAIL_GUARD_COOLDOWN_MS = 45000
Global Const $SOO_EXPLORE_ESCAPE_ATTEMPTS = 2
Global Const $SOO_EXPLORE_ESCAPE_WAIT_MS = 3500
Global Const $SOO_TEMPLATE_LOAD_RETRIES = 3
Global Const $SOO_POWERSTONE_MALUS_THRESHOLD = -44
Global Const $SOO_POWERSTONE_BOSS_MAX_USES = 2
Global Const $SOO_POWERSTONE_COOLDOWN_MS = 5000

Global Const $SOO_HERO_MOW_TEMPLATE = 'OAljUwGopSUBHVyBoBVVbh4B1YA'
Global Const $SOO_HERO_LIVIA_TEMPLATE = 'OAhjQoGYIP3hhWVVaO5EeDzxJ'
Global Const $SOO_HERO_GWEN_TEMPLATE = 'OQNEAawD2C9CgAyBlnRCMBQE0TB'
Global Const $SOO_HERO_OLIAS_TEMPLATE = 'OAhkQoG4hEy0dQCowj00kzwU1z4E'
Global Const $SOO_HERO_NORGU_TEMPLATE = 'OQNEAqwD2ycCwpmupXOIDcBQj'
Global Const $SOO_HERO_XANDRA_TEMPLATE = 'OAOjEqkK4OYTr3jLcCNdmVuLG'
Global Const $SOO_HERO_RAZAH_TEMPLATE = 'OQNEAqwD2yQDwpmupXOIDMEKqA'
Global Const $SOO_HERO_JIN_TEMPLATE = 'OgUUY5LijsSuS4G/GfGghQH0GOBA'


Global Const $SOO_HERO_DUNKORO_TEMPLATE = 'Owkj0oQrpOMkLSXc6vRub+4aM'

Global Const $SOO_HERO_ZHED_TEMPLATE = 'OgVDIJycO5gwxV9bo0GCXgiA' ; BlindingS + Dom


Global Const $SOO_HERO_VEKK_TEMPLATE = 'OgNCw8zTtgksS0i1j62dNgA' ; Ether Renewal Prot
Global Const $SOO_HERO_SOUSUKE_TEMPLATE = 'OgBCoMzSvMLNtukz7CpgLA' ; Fire Mage
Global Const $SOO_HERO_OGDEN_TEMPLATE = 'Owgj4wQjIP+s7hLZhARccMTMG'
Global Const $SOO_HERO_KAHMU_TEMPLATE = 'Ogek8Jp6Kziz3m9i7Gwi7u9428C' ; VoS
Global Const $SOO_HERO_TAHLKORA_TEMPLATE = 'OwAT02XC1pecXn+XkuoRbTzQAA' 



Global Const $SOO_SLOT1_HERO_ID = $ID_RAZAH
Global Const $SOO_SLOT1_HERO_NAME = 'Razah'
Global Const $SOO_SLOT1_HERO_TEMPLATE = $SOO_HERO_RAZAH_TEMPLATE

Global Const $SOO_SLOT2_HERO_ID = $ID_GWEN
Global Const $SOO_SLOT2_HERO_NAME = 'Gwen'
Global Const $SOO_SLOT2_HERO_TEMPLATE = $SOO_HERO_GWEN_TEMPLATE

Global Const $SOO_SLOT3_HERO_ID = $ID_OLIAS
Global Const $SOO_SLOT3_HERO_NAME = 'Olias'
Global Const $SOO_SLOT3_HERO_TEMPLATE = $SOO_HERO_OLIAS_TEMPLATE

Global Const $SOO_SLOT4_HERO_ID = $ID_XANDRA
Global Const $SOO_SLOT4_HERO_NAME = 'Xandra'
Global Const $SOO_SLOT4_HERO_TEMPLATE = $SOO_HERO_XANDRA_TEMPLATE

Global Const $SOO_SLOT5_HERO_ID = $ID_OGDEN
Global Const $SOO_SLOT5_HERO_NAME = 'Ogden'
Global Const $SOO_SLOT5_HERO_TEMPLATE = $SOO_HERO_OGDEN_TEMPLATE

Global Const $SOO_SLOT6_HERO_ID = $ID_DUNKORO
Global Const $SOO_SLOT6_HERO_NAME = 'Dunkoro'
Global Const $SOO_SLOT6_HERO_TEMPLATE = $SOO_HERO_DUNKORO_TEMPLATE

Global Const $SOO_SLOT7_HERO_ID = $ID_KAHMU
Global Const $SOO_SLOT7_HERO_NAME = 'Kahmu'
Global Const $SOO_SLOT7_HERO_TEMPLATE = $SOO_HERO_KAHMU_TEMPLATE

Global $soo_farm_setup = False
Global $soo_consecutive_run_failures = 0
Global $soo_skip_next_inventory_management = False
Global $soo_floor3_final_fight_conset_uptime = False
Global $soo_setup_outpost_recovery_attempted = False
Global $soo_grails_used = 0
Global $soo_armors_used = 0
Global $soo_essences_used = 0
Global $soo_last_conset_timer = TimerInit()
Global $soo_celerity_only = False
Global $soo_armor_on_floor3 = False
Global $soo_no_builds_mode = False
Global $soo_no_cons_mode = False
Global $soo_legionnaire_crystal_mode = False
Global $soo_celerity_last_floor_only = False
Global $soo_current_floor = 0
Global $soo_boss_summon_sickness_seen = False
Global $soo_boss_summon_last_attempt = TimerInit()
Global $soo_powerstones_used = 0
Global $soo_boss_powerstones_used = 0
Global $soo_floor_powerstone_used = False
Global $soo_powerstone_limit_reached = False
Global $soo_powerstone_unavailable = False
Global $soo_powerstone_last_use = 0


;~ SoO-specific run failure check: fails when player reaches -60% death penalty,
;~ not based on a fixed wipe count. This allows the bot to recover from wipes
;~ as long as morale consumables keep the DP below -60%.
Func SoOIsRunFailed()
	If $soo_powerstone_limit_reached Then
		Notice('Fendi Nin: deep death penalty again with both Powerstones of Courage spent, run is considered failed.')
		Return True
	EndIf
	If GetMorale() <= -60 Then
		Notice('Player reached -60% death penalty, run is considered failed.')
		Return True
	EndIf
	Return False
EndFunc


;~ Main method to farm SoO (Celerity-only variant — only uses Essence of Celerity, no Armor)
Func SoOCelerityFarm()
	$soo_celerity_only = True
	$soo_armor_on_floor3 = False
	Local $result = SoOFarm()
	$soo_celerity_only = False
	Return $result
EndFunc


;~ Main method to farm SoO (Celerity + Armor, no build loading — uses current player/hero builds)
Func SoOCelerityNoBuildsFarm()
	$soo_celerity_only = True
	$soo_armor_on_floor3 = True
	$soo_no_builds_mode = True
	Local $result = SoOFarmNoBuilds()
	$soo_celerity_only = False
	$soo_armor_on_floor3 = False
	$soo_no_builds_mode = False
	Return $result
EndFunc


;~ Main method to farm SoO (Celerity-only, no build loading — no Armor, uses current player/hero builds)
Func SoOCelerityOnlyNoBuildsFarm()
	$soo_celerity_only = True
	$soo_armor_on_floor3 = False
	$soo_no_builds_mode = True
	Local $result = SoOFarmNoBuilds()
	$soo_celerity_only = False
	$soo_no_builds_mode = False
	Return $result
EndFunc


;~ Main method to farm SoO with the current builds, Legionnaire on every floor and Essence only on the last floor
Func SoOCelerityLastFloorNoBuildsFarm()
	$soo_celerity_only = True
	$soo_armor_on_floor3 = False
	$soo_no_builds_mode = True
	$soo_legionnaire_crystal_mode = True
	$soo_celerity_last_floor_only = True
	Local $result = SoOFarmNoBuilds()
	$soo_celerity_only = False
	$soo_armor_on_floor3 = False
	$soo_no_builds_mode = False
	$soo_legionnaire_crystal_mode = False
	$soo_celerity_last_floor_only = False
	Return $result
EndFunc


;~ Main method to farm SoO with the fixed builds, Legionnaire on every floor and Essence only on the last floor
Func SoOCelerityLastFloorFarm()
	$soo_celerity_only = True
	$soo_armor_on_floor3 = False
	$soo_legionnaire_crystal_mode = True
	$soo_celerity_last_floor_only = True
	Local $result = SoOFarm()
	$soo_celerity_only = False
	$soo_armor_on_floor3 = False
	$soo_legionnaire_crystal_mode = False
	$soo_celerity_last_floor_only = False
	Return $result
EndFunc


;~ Main method to farm SoO without build loading and without any conset
Func SoONoBuildsFarm()
	$soo_no_builds_mode = True
	$soo_no_cons_mode = True
	$soo_legionnaire_crystal_mode = True
	Local $result = SoOFarmNoBuilds()
	$soo_no_builds_mode = False
	$soo_no_cons_mode = False
	$soo_legionnaire_crystal_mode = False
	Return $result
EndFunc


;~ Like SoOFarm() but skips player template and hero team setup.
Func SoOFarmNoBuilds()
	Local $result = $FAIL
	SoOForceOutpostRecoveryIfNeeded()
	If Not $soo_farm_setup Then
		Local $setupResult = SetupSoOFarmNoBuilds()
		If $setupResult <> $SUCCESS Then
			SoOHandleRunFailure('setup failed')
			If $setupResult == $PAUSE Then Return $PAUSE
			Return $FAIL
		EndIf
	Else
		SoOHasEnoughConsets()
	EndIf

	$result = SoOFarmLoop()
	If $result == $SUCCESS Then
		SoOHandleRunSuccess()
	Else
		SoOHandleRunFailure('run failed')
	EndIf
	Return $result
EndFunc


;~ SetupSoOFarm without player template load and hero team assembly.
Func SetupSoOFarmNoBuilds()
	Info('Setting up farm (no builds)')
	$soo_setup_outpost_recovery_attempted = False
	Local $escapeResult = SoOEnsureOutpostContext($ID_VLOXS_FALLS, 'SoO no-builds setup')
	If $escapeResult <> $SUCCESS Then Return $escapeResult
	If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then Return $FAIL
	If Not SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 10000, 250) Then
		Warn('SoO no-builds setup: outpost stabilization timed out')
	EndIf
	SoOHasEnoughConsets()
	SwitchToHardModeIfEnabled()
	SetDisplayedTitle($ID_ASURA_TITLE)
	Info('SoO no-builds: skipping player and hero template loading')
	Info('SoO no-builds: preserving custom party (' & GetPartySize() & ' members, ' & GetHeroCount() & ' heroes)')
	For $attempt = 1 To $SOO_SETUP_RUN_TO_DUNGEON_RETRIES
		If RunToShardsOfOrrDungeon() == $SUCCESS Then
			$soo_farm_setup = True
			ExitLoop
		EndIf

		Warn('SoO no-builds setup: failed to reach Shards of Orr on attempt ' & $attempt & '/' & $SOO_SETUP_RUN_TO_DUNGEON_RETRIES)
		If $attempt < $SOO_SETUP_RUN_TO_DUNGEON_RETRIES Then
			Sleep(2000)
			If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then Return $FAIL
			SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 10000, 250)
		EndIf
	Next
	If Not $soo_farm_setup Then
		Warn('SoO no-builds setup aborted: could not reach Shards of Orr after bounded retries')
		Return $FAIL
	EndIf
	Info('Preparations complete')
	Return $SUCCESS
EndFunc


;~ Main method to farm SoO (Celerity + Armor — Essence on all floors, Armor on floor 3)
Func SoOCelerityArmorFarm()
	$soo_celerity_only = True
	$soo_armor_on_floor3 = True
	Local $result = SoOFarm()
	$soo_celerity_only = False
	$soo_armor_on_floor3 = False
	Return $result
EndFunc


;~ Main method to farm SoO
Func SoOFarm()
	Local $result = $FAIL

	SoOForceOutpostRecoveryIfNeeded()
	Local $ready = True
	If Not $soo_farm_setup Then
		Local $setupResult = SetupSoOFarm()
		If $setupResult <> $SUCCESS Then
			SoOHandleRunFailure('setup failed')
			$result = ($setupResult == $PAUSE) ? $PAUSE : $FAIL
			$ready = False
		EndIf
	Else
		SoOHasEnoughConsets()
	EndIf

	If $ready Then
		$result = SoOFarmLoop()
		If $result == $SUCCESS Then
			SoOHandleRunSuccess()
		Else
			SoOHandleRunFailure('run failed')
		EndIf
	EndIf

	Return $result
EndFunc


Func SoOHandleRunSuccess()
	If $soo_consecutive_run_failures > 0 Then
		Info('SoO crash guard: run succeeded, resetting consecutive failure counter from ' & $soo_consecutive_run_failures)
	EndIf
	$soo_consecutive_run_failures = 0
	$soo_skip_next_inventory_management = False
	$soo_setup_outpost_recovery_attempted = True
	SoOLogConsetSummary()
EndFunc


Func SoOResetConsetCounters()
	$soo_grails_used = 0
	$soo_armors_used = 0
	$soo_essences_used = 0
EndFunc


;~ Hard Mode always consets, and the celerity-last-floor variant wants its Essence in Normal Mode too once floor 3 starts
Func SoOConsetsActive()
	Return IsHardmodeEnabled() Or ($soo_celerity_last_floor_only And $soo_current_floor >= 3)
EndFunc


Func SoOUseConset()
	If $soo_no_cons_mode Then Return
	If $soo_celerity_last_floor_only And $soo_current_floor < 3 Then Return
	If TimerDiff($soo_last_conset_timer) < 3000 Then Return
	$soo_last_conset_timer = TimerInit()
	MaintainOptionalBoosts(True)
	If Not $soo_celerity_only Then
		If GetEffectTimeRemaining(GetEffect($ID_GRAIL_OF_MIGHT_EFFECT)) <= 0 Then
			$soo_grails_used += 1
			Info('SoO con: using Grail of Might  (#' & $soo_grails_used & ' this run)')
			UseConsumable($ID_GRAIL_OF_MIGHT, True)
		EndIf
		If GetEffectTimeRemaining(GetEffect($ID_ARMOR_OF_SALVATION_EFFECT)) <= 0 Then
			$soo_armors_used += 1
			Info('SoO con: using Armor of Salvation  (#' & $soo_armors_used & ' this run)')
			UseConsumable($ID_ARMOR_OF_SALVATION, True)
		EndIf
	ElseIf $soo_armor_on_floor3 Then
		; Celerity + Armor: Armor is added on floor 3 for extra survivability during the boss fight
		If $soo_current_floor >= 3 And GetEffectTimeRemaining(GetEffect($ID_ARMOR_OF_SALVATION_EFFECT)) <= 0 Then
			$soo_armors_used += 1
			Info('SoO con: using Armor of Salvation  (#' & $soo_armors_used & ' this run)')
			UseConsumable($ID_ARMOR_OF_SALVATION, True)
		EndIf
	EndIf
	If GetEffectTimeRemaining(GetEffect($ID_ESSENCE_OF_CELERITY_EFFECT)) <= 0 Then
		$soo_essences_used += 1
		Info('SoO con: using Essence of Celerity  (#' & $soo_essences_used & ' this run)')
		UseConsumable($ID_ESSENCE_OF_CELERITY, True)
	EndIf
EndFunc


;~ The no-builds variant opens every floor with a Legionnaire, so it does not depend on the GUI summon checkbox
Func SoODeployLegionnaireCrystal()
	If Not $soo_legionnaire_crystal_mode Then Return
	UseSummoningStone(True, $ID_LEGIONNAIRE_SUMMONING_CRYSTAL)
EndFunc


Func SoOLogConsetSummary()
	Info('SoO con summary: Grails=' & $soo_grails_used & '  Armors=' & $soo_armors_used & '  Essences=' & $soo_essences_used & '  Powerstones=' & $soo_powerstones_used)
EndFunc


Func SoOHasEnoughConsets()
	If $soo_no_cons_mode Then
		Info('SoO no builds: running without Grail, Armor and Essence')
		Return True
	EndIf
	; SoO always uses consets in Hard Mode, regardless of the GUI checkbox
	If Not $run_options_cache['run.use_consets'] And Not IsHardmodeEnabled() Then
		Info('SoO con: consets disabled (HM off, checkbox off)')
		Return True
	EndIf

	Local $forcedByHM = IsHardmodeEnabled() And Not $run_options_cache['run.use_consets']
	If $forcedByHM Then
		Warn('SoO con: Hard Mode detected — forcing conset usage regardless of GUI checkbox')
	EndIf

	If $run_options_cache['run.use_trifecta'] And GetInventoryItemCount($ID_HEROES_TRIFECTA) >= 3 Then
		Info('SoO conset check: Heroes'' Trifectas=' & GetInventoryItemCount($ID_HEROES_TRIFECTA))
		Return True
	EndIf

	If $soo_celerity_only Then
		Local $essenceFound = FindInInventory($ID_ESSENCE_OF_CELERITY)
		Local $essenceQty = 0
		If $essenceFound[0] <> 0 Then $essenceQty = DllStructGetData(GetItemBySlot($essenceFound[0], $essenceFound[1]), 'Quantity')
		If $essenceQty < 3 Then
			Warn('SoO celerity: Essences=' & $essenceQty & ' — falling back to Normal Mode')
			$run_options_cache['run.hard_mode'] = False
			Return True
		EndIf
		Info('SoO celerity: Essences=' & $essenceQty)
		Return True
	EndIf

	Local $grailFound = FindInInventory($ID_GRAIL_OF_MIGHT)
	Local $armorFound = FindInInventory($ID_ARMOR_OF_SALVATION)
	Local $essenceFound = FindInInventory($ID_ESSENCE_OF_CELERITY)

	Local $grailQty = 0, $armorQty = 0, $essenceQty = 0
	If $grailFound[0] <> 0 Then $grailQty = DllStructGetData(GetItemBySlot($grailFound[0], $grailFound[1]), 'Quantity')
	If $armorFound[0] <> 0 Then $armorQty = DllStructGetData(GetItemBySlot($armorFound[0], $armorFound[1]), 'Quantity')
	If $essenceFound[0] <> 0 Then $essenceQty = DllStructGetData(GetItemBySlot($essenceFound[0], $essenceFound[1]), 'Quantity')

	If $grailQty < 3 Or $armorQty < 3 Or $essenceQty < 3 Then
		Warn('SoO conset check: Grails=' & $grailQty & '  Armors=' & $armorQty & '  Essences=' & $essenceQty & ' — falling back to Normal Mode')
		$run_options_cache['run.hard_mode'] = False
		Return True
	EndIf

	Info('SoO conset check: Grails=' & $grailQty & '  Armors=' & $armorQty & '  Essences=' & $essenceQty)
	Return True
EndFunc


;~ Wait for party to be alive, and if a wipe happened, clear all hero flags so they follow from shrine.
Func SoOWaitUntilPartyAlive()
	Local $wasWiped = IsPlayerAndPartyWiped()
	Local $wasDead = IsPlayerDead()
	; Un-flag heroes immediately if player is dead so they can walk to the corpse and resurrect.
	; If we wait until after WaitUntilPartyAlive(), the player may have already auto-respawned
	; at the shrine and heroes are still flagged at fight positions — too far to help.
	If $wasWiped Or $wasDead Then CancelAllHeroes()
	WaitUntilPartyAlive()
EndFunc


;~ The shrine is used up after the first visit, so a wipe must not chase whatever NPC is nearest to it
Func SoOTakeBlessingAt($x, $y, $maxRange = 2000)
	Local $shrine = GetNearestNPCToCoords($x, $y)
	If $shrine == Null Then Return False
	If GetDistanceToPoint($shrine, $x, $y) > $maxRange Then Return False
	Info('Getting blessing')
	GoToNPC($shrine)
	RandomSleep(250)
	Dialog(0x84)
	RandomSleep(500)
	Return True
EndFunc


Func SoOHandleRunFailure($reason)
	$soo_consecutive_run_failures += 1
	Warn('SoO crash guard: consecutive failure ' & $soo_consecutive_run_failures & '/' & $SOO_CONSECUTIVE_FAIL_GUARD_THRESHOLD & ' (' & $reason & ')')
	SoOLogConsetSummary()
	$soo_farm_setup = False
	$soo_skip_next_inventory_management = True
	If $soo_consecutive_run_failures >= $SOO_CONSECUTIVE_FAIL_GUARD_THRESHOLD Then
		Warn('SoO crash guard: threshold reached, cooling down for ' & ($SOO_CONSECUTIVE_FAIL_GUARD_COOLDOWN_MS / 1000) & 's')
		Sleep($SOO_CONSECUTIVE_FAIL_GUARD_COOLDOWN_MS)
		$soo_consecutive_run_failures = 0
	EndIf
	SoOForceOutpostRecovery()
EndFunc


Func SoOForceOutpostRecovery()
	$soo_setup_outpost_recovery_attempted = True
	$soo_farm_setup = False
	Info('SoO: forcing outpost recovery')
	ResetFailuresCounter()

	Local $escapeResult = SoOEnsureOutpostContext($ID_VLOXS_FALLS, 'SoO force recovery')
	If $escapeResult <> $SUCCESS Then
		Warn('SoO force recovery: escape failed (result=' & $escapeResult & ')')
		Return
	EndIf

	If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then
		Warn('SoO force recovery: travel to Vloxs Falls failed')
		Return
	EndIf

	SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 10000, 250)

	If $soo_no_builds_mode Then
		Info('SoO force recovery: no-builds mode — preserving custom party')
	ElseIf GetPartySize() > 1 Then
		SoOEnsureSoloParty(12000)
	EndIf

	Info('SoO force recovery: complete')
	$soo_consecutive_run_failures = 0
EndFunc


Func SoOForceOutpostRecoveryIfNeeded()
	If $soo_setup_outpost_recovery_attempted Then Return
	If GetMapType() == $ID_OUTPOST Then Return

	Info('SoO: detected non-outpost context before setup, forcing recovery')
	SoOForceOutpostRecovery()
EndFunc


;~ SoO farm setup
Func SetupSoOFarm()
	Info('Setting up farm')
	$soo_setup_outpost_recovery_attempted = False
	Local $escapeResult = SoOEnsureOutpostContext($ID_VLOXS_FALLS, 'SoO setup')
	If $escapeResult <> $SUCCESS Then Return $escapeResult
	If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then Return $FAIL
	If Not SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 10000, 250) Then
		Warn('SoO setup: outpost stabilization timed out before team setup')
	EndIf
	SoOHasEnoughConsets()
	If SetupSoOFlexibleTeam() == $FAIL Then
		SoORecoverAfterTeamSetupFailure()
		Return $FAIL
	EndIf
	SwitchToHardModeIfEnabled()
	SetDisplayedTitle($ID_ASURA_TITLE)
	Info('Loading Ele player build')
	If HeroHasTemplate(0, $SOO_PLAYER_SKILLBAR) Then
		Info('SoO player: template already loaded, skipping')
	Else
		LoadSkillTemplate($SOO_PLAYER_SKILLBAR)
		RandomSleep(250)
	EndIf
	SupportTeamOpenHeroPanels('SoO')
	For $attempt = 1 To $SOO_SETUP_RUN_TO_DUNGEON_RETRIES
		If RunToShardsOfOrrDungeon() == $SUCCESS Then
			$soo_farm_setup = True
			ExitLoop
		EndIf

		Warn('SoO setup: failed to reach Shards of Orr on attempt ' & $attempt & '/' & $SOO_SETUP_RUN_TO_DUNGEON_RETRIES)
		If $attempt < $SOO_SETUP_RUN_TO_DUNGEON_RETRIES Then
			Sleep(2000)
			If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then Return $FAIL
			SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 10000, 250)
		EndIf
	Next
	If Not $soo_farm_setup Then
		Warn('SoO setup aborted: could not reach Shards of Orr after bounded retries')
		Return $FAIL
	EndIf
	Info('Preparations complete')
	Return $SUCCESS
EndFunc


Func SoOEnsureOutpostContext($preferredOutpostID, $contextLabel = 'SoO')
	If GetMapType() == $ID_OUTPOST Then Return $SUCCESS

	Info($contextLabel & ': attempting ResignAndReturnToOutpost from map=' & GetMapID())
	ResignAndReturnToOutpost($preferredOutpostID)
	Sleep(1500)
	If GetMapType() == $ID_OUTPOST Then
		Info($contextLabel & ': ResignAndReturnToOutpost succeeded')
		Return $SUCCESS
	EndIf

	Local $currentMapID = GetMapID()
	Warn($contextLabel & ': player not in outpost (map=' & $currentMapID & '), trying resign/return escape')

	For $attempt = 1 To $SOO_EXPLORE_ESCAPE_ATTEMPTS
		Resign()
		Sleep($SOO_EXPLORE_ESCAPE_WAIT_MS + 2000)
		ReturnToOutpost()
		Sleep(2000)

		If WaitMapLoading($preferredOutpostID, 10000, 1000) Then Return $SUCCESS
		If GetMapType() == $ID_OUTPOST Then Return $SUCCESS

		Warn($contextLabel & ': resign/return escape attempt ' & $attempt & '/' & $SOO_EXPLORE_ESCAPE_ATTEMPTS & ' failed (map=' & GetMapID() & ')')
	Next

	Error($contextLabel & ': could not recover outpost context from map=' & GetMapID() & '; pausing for manual intervention')
	Return $PAUSE
EndFunc


Func SoORecoverAfterTeamSetupFailure()
	Warn('SoO setup recovery: cooling down before next attempt')
	Sleep($SOO_SETUP_RECOVERY_COOLDOWN_MS)
	Warn('SoO setup recovery: refreshing Vloxs Falls outpost state')
	If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then Return $FAIL
	If Not SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 10000, 250) Then
		Warn('SoO setup recovery: outpost stabilization timed out after refresh')
		Return $FAIL
	EndIf
	Return $SUCCESS
EndFunc


Func SetupSoOFlexibleTeam()
	If IsTeamAutoSetup() Then Return $SUCCESS
	Info('SoO team: ' & $SOO_SLOT1_HERO_NAME & ', ' & $SOO_SLOT2_HERO_NAME & ', ' & $SOO_SLOT3_HERO_NAME & ', ' & $SOO_SLOT4_HERO_NAME & ', ' & $SOO_SLOT5_HERO_NAME & ', ' & $SOO_SLOT6_HERO_NAME & ', ' & $SOO_SLOT7_HERO_NAME)
	Local $heroIDs[7] = [ _
		$SOO_SLOT1_HERO_ID, _
		$SOO_SLOT2_HERO_ID, _
		$SOO_SLOT3_HERO_ID, _
		$SOO_SLOT4_HERO_ID, _
		$SOO_SLOT5_HERO_ID, _
		$SOO_SLOT6_HERO_ID, _
		$SOO_SLOT7_HERO_ID _
	]
	Local $heroNames[7] = [ _
		$SOO_SLOT1_HERO_NAME, _
		$SOO_SLOT2_HERO_NAME, _
		$SOO_SLOT3_HERO_NAME, _
		$SOO_SLOT4_HERO_NAME, _
		$SOO_SLOT5_HERO_NAME, _
		$SOO_SLOT6_HERO_NAME, _
		$SOO_SLOT7_HERO_NAME _
	]

	If SoOAssembleFixedTeamWithRecovery($heroIDs, $heroNames, 'SoO') == $FAIL Then Return $FAIL
	If GetMapID() <> $ID_VLOXS_FALLS Or GetMapType() <> $ID_OUTPOST Then
		Warn('SoO team setup aborted: invalid map context before template load (map=' & GetMapID() & ', type=' & GetMapType() & ')')
		Return $FAIL
	EndIf
	If Not SupportTeamHasExactHeroes($heroIDs, 8) Or GetHeroCount() < 7 Then
		Warn('SoO team setup aborted: incomplete hero team before template load (party=' & GetPartySize() & ', heroes=' & GetHeroCount() & ')')
		SoOWarnMissingHeroes($heroIDs, $heroNames, 'SoO')
		Return $FAIL
	EndIf

	If SoOLoadHeroTemplateByID($SOO_SLOT1_HERO_ID, $SOO_SLOT1_HERO_NAME, $SOO_SLOT1_HERO_TEMPLATE) == $FAIL Then Return $FAIL
	If SoOLoadHeroTemplateByID($SOO_SLOT2_HERO_ID, $SOO_SLOT2_HERO_NAME, $SOO_SLOT2_HERO_TEMPLATE) == $FAIL Then Return $FAIL
	If SoOLoadHeroTemplateByID($SOO_SLOT3_HERO_ID, $SOO_SLOT3_HERO_NAME, $SOO_SLOT3_HERO_TEMPLATE) == $FAIL Then Return $FAIL
	If SoOLoadHeroTemplateByID($SOO_SLOT4_HERO_ID, $SOO_SLOT4_HERO_NAME, $SOO_SLOT4_HERO_TEMPLATE) == $FAIL Then Return $FAIL
	If SoOLoadHeroTemplateByID($SOO_SLOT5_HERO_ID, $SOO_SLOT5_HERO_NAME, $SOO_SLOT5_HERO_TEMPLATE) == $FAIL Then Return $FAIL
	If SoOLoadHeroTemplateByID($SOO_SLOT6_HERO_ID, $SOO_SLOT6_HERO_NAME, $SOO_SLOT6_HERO_TEMPLATE) == $FAIL Then Return $FAIL
	If SoOLoadHeroTemplateByID($SOO_SLOT7_HERO_ID, $SOO_SLOT7_HERO_NAME, $SOO_SLOT7_HERO_TEMPLATE) == $FAIL Then Return $FAIL
	RandomSleep(250)

	ClearPartyCommands()
	CancelAllHeroes()
	Return $SUCCESS
EndFunc


Func SoOLoadHeroTemplateByID($heroID, $heroName, $templateCode)
	Local $templatePrimaryProfession = SoOGetTemplatePrimaryProfession($templateCode)
	If $templatePrimaryProfession <= 0 Then
		Warn('SoO template diagnostics: could not parse template profession for ' & $heroName & ' (heroID=' & $heroID & ')')
	EndIf

	For $attempt = 1 To $SOO_TEMPLATE_LOAD_RETRIES
		Local $heroIndex = GetHeroNumberByHeroID($heroID)
		If $heroIndex == Null Then
			Warn('SoO team setup: hero index not found for ' & $heroName & ' on template attempt ' & $attempt & '/' & $SOO_TEMPLATE_LOAD_RETRIES)
			SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 1200, 120)
			ContinueLoop
		EndIf

		If HeroHasTemplate($heroIndex, $templateCode) Then
			Info('SoO ' & $heroName & ': template already loaded, skipping')
			Return $SUCCESS
		EndIf

		Local $heroPrimaryProfession = GetHeroProfession($heroIndex)
		If $templatePrimaryProfession > 0 And $templatePrimaryProfession <> $heroPrimaryProfession Then
			Warn('SoO template mismatch before load: hero=' & $heroName & ' (heroID=' & $heroID & ', heroIndex=' & $heroIndex & ', heroProf=' & $heroPrimaryProfession & ', templateProf=' & $templatePrimaryProfession & ')')
			SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 1200, 120)
			ContinueLoop
		EndIf

		LoadSkillTemplate($templateCode, $heroIndex)
		RandomSleep(220)

		If Not SoORequiresStrictTemplateVerify($heroID) Then Return $SUCCESS
		If SoOHeroHasAssignedAttributes($heroIndex) Then Return $SUCCESS

		Warn('SoO template strict check failed for ' & $heroName & ' on attempt ' & $attempt & '/' & $SOO_TEMPLATE_LOAD_RETRIES & ' (heroIndex=' & $heroIndex & ', map=' & GetMapID() & ')')
		SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 1400, 120)
	Next

	Warn('SoO team setup aborted: could not apply template for ' & $heroName & ' after retries')
	Return $FAIL
EndFunc


Func SoORequiresStrictTemplateVerify($heroID)
	Return $heroID == $ID_VEKK
EndFunc


Func SoOHeroHasAssignedAttributes($heroIndex)
	Local $heroProfession = GetHeroProfession($heroIndex)
	If $heroProfession <= 0 Then Return False

	Local $primaryAttribute = GetProfPrimaryAttribute($heroProfession)
	If $primaryAttribute <= 0 Then Return False

	Return GetAttributeByID($primaryAttribute, False, $heroIndex) > 0
EndFunc


Func SoOGetTemplatePrimaryProfession($templateCode)
	If $templateCode == '' Then Return -1

	Local $bin64 = ''
	Local $i
	For $i = 1 To StringLen($templateCode)
		$bin64 &= Base64ToBin64(StringMid($templateCode, $i, 1))
	Next

	If StringLen($bin64) < 10 Then Return -1

	Local $templateType = Bin64ToDec(StringLeft($bin64, 4))
	If $templateType <> 14 Then Return -1

	$bin64 = StringTrimLeft($bin64, 8)
	Local $professionBits = Bin64ToDec(StringLeft($bin64, 2)) * 2 + 4
	$bin64 = StringTrimLeft($bin64, 2)
	If StringLen($bin64) < $professionBits Then Return -1

	Return Bin64ToDec(StringLeft($bin64, $professionBits))
EndFunc


Func SoOEnsureSoloParty($maxWaitMs = 9000)
	Local $timer = TimerInit()
	SupportTeamKickAllHeroesByIDSweep()
	KickAllHeroes()
	LeaveParty(False)
	While TimerDiff($timer) < $maxWaitMs
		If GetPartySize() <= 1 Then Return $SUCCESS
		SupportTeamKickAllHeroesByIDSweep()
		KickAllHeroes()
		LeaveParty(False)
		RandomSleep(320)
	WEnd
	Warn('SoO team: party reset timeout. Party=' & GetPartySize() & ', heroes=' & GetHeroCount())
	Return $FAIL
EndFunc


Func SoOTryAddHero($heroID, $heroName, $teamLabel = 'SoO')
	For $i = 1 To 7
		If GetHeroNumberByHeroID($heroID) <> Null Then Return $SUCCESS
		AddHero($heroID)
		Local $verifyTimer = TimerInit()
		While TimerDiff($verifyTimer) < 2200
			If GetHeroNumberByHeroID($heroID) <> Null Then Return $SUCCESS
			RandomSleep(120)
		WEnd

		If Mod($i, 2) == 0 Then
			SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 1800, 150)
		EndIf
	Next
	Warn('Could not add ' & $teamLabel & ' hero ' & $heroName & ' after retries (party=' & GetPartySize() & ', heroes=' & GetHeroCount() & ')')
	Return $FAIL
EndFunc


Func SoOAssembleFixedTeamWithRecovery(ByRef $heroIDs, ByRef $heroNames, $teamLabel)
	; Force GW window to foreground before team assembly to ensure UI is responsive,
	; especially when the screen has been turned off by power management.
	Local $gwHandle = GetWindowHandle()
	If $gwHandle Then
		WinActivate($gwHandle)
		WinWaitActive($gwHandle, '', 3)
		RandomSleep(400)
	EndIf

	Local $attempt
	For $attempt = 1 To $SOO_TEAM_OUTPOST_RETRIES
		If $attempt > 1 Then
			Warn($teamLabel & ' team assembly pass ' & $attempt & ' after outpost refresh')
			If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then Return $FAIL
			If Not SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 10000, 250) Then
				Warn($teamLabel & ' team: outpost stabilization timed out before pass ' & $attempt)
			EndIf
		EndIf

		If SoOEnsureSoloParty() == $FAIL Then Return $FAIL
		If SoOAssembleTeamPass($heroIDs, $heroNames, $teamLabel) == $SUCCESS Then Return $SUCCESS
		Warn($teamLabel & ' team assembly pass ' & $attempt & ' failed, trying targeted missing-hero fallback')
		If SoORetryMissingHeroes($heroIDs, $heroNames, $teamLabel) == $SUCCESS Then Return $SUCCESS
	Next

	Warn($teamLabel & ' team assembly failed after all recovery passes')
	SoOWarnMissingHeroes($heroIDs, $heroNames, $teamLabel)
	Return $FAIL
EndFunc


Func SoOAssembleTeamPass(ByRef $heroIDs, ByRef $heroNames, $teamLabel)
	Local $round
	Local $i
	For $round = 1 To $SOO_TEAM_ASSEMBLY_PASSES
		Local $attemptedAdds = 0
		Local $successfulAdds = 0
		For $i = 0 To UBound($heroIDs) - 1
			If GetHeroNumberByHeroID($heroIDs[$i]) == Null Then
				$attemptedAdds += 1
				If SoOTryAddHero($heroIDs[$i], $heroNames[$i], $teamLabel) == $SUCCESS Then $successfulAdds += 1
			EndIf
		Next

		If $attemptedAdds > 0 And $successfulAdds == 0 Then
			Warn($teamLabel & ' team fill round ' & $round & ' failed: could not add any missing hero (party=' & GetPartySize() & ', heroes=' & GetHeroCount() & ')')
			SoOWarnMissingHeroes($heroIDs, $heroNames, $teamLabel)
			Return $FAIL
		EndIf

		If SupportTeamHasExactHeroes($heroIDs, 8) Then Return $SUCCESS
		Warn($teamLabel & ' team fill round ' & $round & ' incomplete (party=' & GetPartySize() & ', heroes=' & GetHeroCount() & ')')
		SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 2200, 150)
	Next

	SoOWarnMissingHeroes($heroIDs, $heroNames, $teamLabel)
	Return $FAIL
EndFunc


Func SoORetryMissingHeroes(ByRef $heroIDs, ByRef $heroNames, $teamLabel)
	Local $round
	Local $i
	For $round = 1 To $SOO_TEAM_MISSING_FALLBACK_PASSES
		Local $attemptedAny = False
		For $i = 0 To UBound($heroIDs) - 1
			If GetHeroNumberByHeroID($heroIDs[$i]) == Null Then
				$attemptedAny = True
				Info($teamLabel & ' targeted fallback round ' & $round & ': retrying missing hero ' & $heroNames[$i])
				SoOTryAddHero($heroIDs[$i], $heroNames[$i], $teamLabel)
			EndIf
		Next

		If SupportTeamHasExactHeroes($heroIDs, 8) Then
			Info($teamLabel & ' targeted missing-hero fallback succeeded on round ' & $round)
			Return $SUCCESS
		EndIf

		If Not $attemptedAny Then ExitLoop
		SupportTeamStabilizeAfterTravel($ID_VLOXS_FALLS, 2200, 150)
	Next

	SoOWarnMissingHeroes($heroIDs, $heroNames, $teamLabel)
	Return $FAIL
EndFunc


Func SoOWarnMissingHeroes(ByRef $heroIDs, ByRef $heroNames, $teamLabel)
	Local $missing = ''
	Local $i
	For $i = 0 To UBound($heroIDs) - 1
		If GetHeroNumberByHeroID($heroIDs[$i]) == Null Then
			If $missing <> '' Then $missing &= ', '
			$missing &= $heroNames[$i]
		EndIf
	Next
	If $missing == '' Then $missing = 'none'
	Warn($teamLabel & ' missing heroes after pass: ' & $missing & ' (party=' & GetPartySize() & ', heroes=' & GetHeroCount() & ')')
EndFunc


;~ Run to Shards of Orr through Arbor Bay
Func RunToShardsOfOrrDungeon()
	If TravelToOutpost($ID_VLOXS_FALLS, $district_name) == $FAIL Then Return $FAIL
	ResetFailuresCounter()
	Local $routeTimer = TimerInit()

	; Diagnostic: verify agent and movement system are functional before navigation
	Local $myID = GetMyID()
	If Not GetAgentExists($myID) Then
		Warn('SoO nav diagnostic: GetAgentExists(GetMyID()) returned false before navigation (myID=' & $myID & ')')
	Else
		Local $me = GetMyAgent()
		Info('SoO nav diagnostic: agent OK at (' & Round(DllStructGetData($me, 'X')) & ', ' & Round(DllStructGetData($me, 'Y')) & ') map=' & GetMapID())
	EndIf

	Info('Making way to portal')
	MoveTo(16448, 14830)
	Local $mapLoaded = False
	While Not $mapLoaded
		MoveTo(15827, 13368)
		Move(15450, 12680)
		RandomSleep(2000)
		$mapLoaded = WaitMapLoading($ID_ARBOR_BAY)
	WEnd

	AdlibRegister('TrackPartyStatus', 10000)

	Info('Making way to Shards of Orr')
	MoveTo(16327, 11607)
	GoToNPC(GetNearestNPCToCoords(16362, 11627))
	Local $enteredArborBay = False
	For $entryTry = 1 To 3
		RandomSleep(250)
		Dialog(0x84)
		RandomSleep(500)
		If WaitMapLoading($ID_ARBOR_BAY, 8000, 250) Then
			$enteredArborBay = True
			ExitLoop
		EndIf
		Warn('SoO: failed to enter Arbor Bay on try ' & $entryTry & ', retrying NPC interaction')
		MoveTo(16327, 11607)
		GoToNPC(GetNearestNPCToCoords(16362, 11627))
	Next
	If Not $enteredArborBay Then
		Warn('SoO: could not enter Arbor Bay, aborting run-to-dungeon sequence')
		AdlibUnRegister('TrackPartyStatus')
		Return $FAIL
	EndIf

	Local $destX = 11156, $destY = -17802
	While Not SoOIsRunFailed() And Not IsAgentInRange(GetMyAgent(), $destX, $destY, 1250)
		If TimerDiff($routeTimer) > $SOO_RUN_TO_DUNGEON_TIMEOUT_MS Then
			Warn('SoO setup route timed out while moving through Arbor Bay')
			AdlibUnRegister('TrackPartyStatus')
			Return $FAIL
		EndIf
		If CheckStuck('SoO Setup - Route to Shards of Orr', $SOO_RUN_TO_DUNGEON_TIMEOUT_MS) == $FAIL Then
			AdlibUnRegister('TrackPartyStatus')
			Return $FAIL
		EndIf
		Local $wasWiped = IsPlayerAndPartyWiped()
		SoOWaitUntilPartyAlive()
		If $wasWiped Then CancelAllHeroes()

		; Calculate our distance to the destination once per loop iteration.
		; Used below to skip waypoints that are behind us — if we are closer
		; to the destination than a waypoint is, we have already passed it
		; and there is no need to walk back to it.
		Local $myAgent = GetMyAgent()
		Local $myX = DllStructGetData($myAgent, 'X'), $myY = DllStructGetData($myAgent, 'Y')
		Local $myDistToDest = ComputeDistance($myX, $myY, $destX, $destY)

		; Waypoint 1
		If $myDistToDest > ComputeDistance(13122, 10437, $destX, $destY) Then
			SoOMoveAggroAndKill(13122, 10437, '1', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		; Waypoint 2
		If $myDistToDest > ComputeDistance(10668, 6530, $destX, $destY) Then
			SoOMoveAggroAndKill(10668, 6530, '2', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		; Waypoint 3
		If $myDistToDest > ComputeDistance(11891, -224, $destX, $destY) Then
			SoOMoveAggroAndKill(11891, -224, '3', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		; Waypoint 4
		If $myDistToDest > ComputeDistance(8803, -5104, $destX, $destY) Then
			SoOMoveAggroAndKill(8803, -5104, '4', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		; Waypoint 5
		If $myDistToDest > ComputeDistance(8125, -8247, $destX, $destY) Then
			SoOMoveAggroAndKill(8125, -8247, '5', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		If SoOIsRunFailed() Then ExitLoop

		; Waypoint 6
		If $myDistToDest > ComputeDistance(8634, -11529, $destX, $destY) Then
			SoOMoveAggroAndKill(8634, -11529, '6', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		; Waypoint 7
		If $myDistToDest > ComputeDistance(9559, -13494, $destX, $destY) Then
			SoOMoveAggroAndKill(9559, -13494, '7', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		; Waypoint 8
		If $myDistToDest > ComputeDistance(10314, -16111, $destX, $destY) Then
			SoOMoveAggroAndKill(10314, -16111, '8', $SOO_AGGRO_RANGE)
			If IsPlayerDead() Or IsPlayerAndPartyWiped() Then ContinueLoop
		EndIf

		; Waypoint 9
		SoOMoveAggroAndKill($destX, $destY, '9', $SOO_AGGRO_RANGE)
	WEnd

	AdlibUnRegister('TrackPartyStatus')
	Return SoOIsRunFailed() ? $FAIL : $SUCCESS
EndFunc


;~ Farm loop
Func SoOFarmLoop()
	SoOResetConsetCounters()
	$soo_powerstones_used = 0
	$soo_boss_powerstones_used = 0
	$soo_floor_powerstone_used = False
	$soo_powerstone_limit_reached = False
	$soo_powerstone_unavailable = False
	$soo_powerstone_last_use = 0
	GetRewardRefreshAndTakeSoOQuest()
	ResetFailuresCounter()
	AdlibRegister('TrackPartyStatus', 10000)
	; Failure return delayed after adlib function deregistered
	If (ClearSoOFloor1() == $FAIL Or ClearSoOFloor2() == $FAIL Or ClearSoOFloor3() == $FAIL) Then $soo_farm_setup = False
	AdlibUnRegister('TrackPartyStatus')
	If Not $soo_farm_setup Then Return $FAIL

	Info('Waiting for timer end')
	Sleep(190000)
	While Not WaitMapLoading($ID_ARBOR_BAY)
		Sleep(500)
	WEnd

	Info('Finished Run')

	If CountSlots(1, $bags_count) < 5 Then
		SharedLootIdentifyAndSellLoot()
		$soo_farm_setup = False
	EndIf

	Return $SUCCESS
EndFunc


;~ Take quest rewards, refresh quest by entering dungeon and exiting it, then take quest again and reenter dungeon
Func GetRewardRefreshAndTakeSoOQuest()
	MoveTo(11996, -17846)
	Local $questNPC = GetNearestNPCToCoords(12056, -17882)
	TakeQuestReward($questNPC, $ID_QUEST_LOST_SOULS, 0x832407)

	Info('Get in dungeon to reset quest')
	MoveTo(11177, -17683)
	MoveTo(10218, -18864)
	Local $mapLoaded = False
	While Not $mapLoaded
		MoveTo(9519, -19968)
		Move(9250, -20200)
		RandomSleep(2000)
		$mapLoaded = WaitMapLoading($ID_SHARDS_OF_ORR_LVL_1)
	WEnd

	Info('Get out of dungeon to reset quest')
	$mapLoaded = False
	While Not $mapLoaded
		MoveTo(-15000, 8600)
		Move(-15650, 8900)
		RandomSleep(2000)
		$mapLoaded = WaitMapLoading($ID_ARBOR_BAY)
	WEnd

	Info('Get quest')
	MoveTo(10218, -18864)
	MoveTo(11177, -17683)
	MoveTo(11996, -17846)
	; after rezoning quest npc agent could have changed so getting quest npc again
	$questNPC = GetNearestNPCToCoords(12056, -17882)
	TakeQuest($questNPC, $ID_QUEST_LOST_SOULS, 0x832401)
	Info('Talk to Shandra again if already had quest')
	TakeQuest($questNPC, $ID_QUEST_LOST_SOULS, 0x832405)

	Info('Get back in')
	MoveTo(11177, -17683)
	MoveTo(10218, -18864)
	$mapLoaded = False
	While Not $mapLoaded
		MoveTo(9519, -19968)
		Move(9250, -20200)
		RandomSleep(2000)
		$mapLoaded = WaitMapLoading($ID_SHARDS_OF_ORR_LVL_1)
	WEnd
EndFunc


;~ Clear SoO floor 1
Func ClearSoOFloor1()
	Info('------------------------------------')
	Info('First floor')
	$soo_current_floor = 1
	$soo_floor_powerstone_used = False
	SoODeployLegionnaireCrystal()
	Local $floor1BlessingTaken = False
	Local $floor1RecoveryPasses = 0
	Local $floor1FirstLoopTimer = TimerInit()

	If SoOConsetsActive() Then SoOUseConset()
	While Not SoOIsRunFailed() And Not IsAgentInRange(GetMyAgent(), 9232, 11483, 1250)
		If CheckStuck('SoO Floor 1 - First loop', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		If TimerDiff($floor1FirstLoopTimer) > $SOO_FLOOR1_FIRST_LOOP_TIMEOUT_MS Then
			Error('Bot appears to be stuck at: SoO Floor 1 - First loop. Restarting run.')
			Return $FAIL
		EndIf
		CancelAllHeroes()
		SoOWaitUntilPartyAlive()
		If SoOConsetsActive() And Not IsQuestReward($ID_QUEST_LOST_SOULS) Then SoOUseConset()
		UseMoraleConsumableIfNeeded()
		SoOHandleFloorPowerstoneOfCourage()
		If $floor1BlessingTaken Then
			$floor1RecoveryPasses += 1
			If $floor1RecoveryPasses > $SOO_FLOOR1_MAX_RECOVERY_PASSES Then
				Warn('SoO floor 1: beacon 2 still not reached after ' & $floor1RecoveryPasses & ' recovery passes, restarting the run')
				Return $FAIL
			EndIf
			Local $me = GetMyAgent()
			Info('Recovery: respawned at (' & Round(DllStructGetData($me, 'X')) & ', ' & Round(DllStructGetData($me, 'Y')) & '), walking back to the shrine')
			MoveTo(-11657, 10465)
		ElseIf SoOTakeBlessingAt(-11657, 10465) Then
			$floor1BlessingTaken = True
		Else
			Warn('SoO floor 1: blessing shrine not reachable, continuing without it')
		EndIf

		MoveTo(-11750, 9925)
		SoOMoveAggroAndKill(-10486, 9587, '1', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-6196, 10260, '2', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-4000, 12000, '3', $SOO_AGGRO_RANGE)
		; Poison trap between 3 and 4
		SoOMoveAggroAndKill(-2200, 13000, '4', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(2650, 16200, '5', $SOO_AGGRO_RANGE)
		; too close to walls
		SoOMoveAggroAndKill(3350, 15400, '6', $SOO_AGGRO_RANGE)
		; Poison trap between 6 and 7
		; too close to walls
		SoOMoveAggroAndKill(4200, 14325, '7', $SOO_AGGRO_RANGE)
		; Poison trap between 7 and 8
		; too close to walls
		SoOMoveAggroAndKill(7600, 12500, '8', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(9200, 12000, 'Triggering beacon 2', $SOO_AGGRO_RANGE)
	WEnd

	While Not SoOIsRunFailed() And Not IsAgentInRange(GetMyAgent(), 16134, 11781, 1250)
		If CheckStuck('SoO Floor 1 - Second loop', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		CancelAllHeroes()
		SoOWaitUntilPartyAlive()
		UseMoraleConsumableIfNeeded()
		SoOHandleFloorPowerstoneOfCourage()
		; too close to walls
		SoOMoveAggroAndKill(7300, 12200, '', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(6300, 10400, 'Killing boss for key', $SOO_AGGRO_RANGE)
		PickUpItems()
		SharedLootCollectDungeonKey(6300, 10400, 'SoO floor 1')
		SoOMoveAggroAndKill(11200, 13900, '1', $SOO_AGGRO_RANGE)
		; Poison trap between 1 and 2
		FanFlagHeroes()
		MoveTo(12500, 14250)
		MoveTo(11200, 13900)
		RandomSleep(1000)
		CancelAllHeroes()
		RandomSleep(1000)
		; too close to walls
		SoOMoveAggroAndKill(12500, 14250, '2', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(13750, 15900, '3', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(16000, 17000, '4', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(16000, 12000, 'Triggering beacon 3', $SOO_AGGRO_RANGE)
	WEnd

	While Not SoOIsRunFailed() And Not IsAgentInRange(GetMyAgent(), 14750, 5250, 1250)
		If CheckStuck('SoO Floor 1 - Third loop', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		CancelAllHeroes()
		SoOWaitUntilPartyAlive()
		UseMoraleConsumableIfNeeded()
		SoOHandleFloorPowerstoneOfCourage()
		; Poison trap between 1, 2 and 3
		SoOMoveAggroAndKill(14000, 7400, '1', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(14400, 6000, '2', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(15000, 5300, '3', $SOO_AGGRO_RANGE)
	WEnd

	Info('Going through portal')
	Local $mapLoaded = False
	While Not SoOIsRunFailed() And Not $mapLoaded
		If CheckStuck('SoO Floor 1 - Opening door', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		CancelAllHeroes()
		SoOWaitUntilPartyAlive()
		Info('Open dungeon door')
		ClearTarget()
		; Doubled to secure bot
		For $i = 1 To 2
			MoveTo(15041, 5475)
			TargetNearestItem()
			RandomSleep(500)
			ActionInteract()
			ActionInteract()
			RandomSleep(500)
		Next

		SoOFlagMoveAggroAndKill(18000, 1900, '1', $SOO_AGGRO_RANGE)
		SoOFlagMoveAggroAndKill(19700, 700, '2', $SOO_AGGRO_RANGE)

		MoveTo(20000, 900)
		Move(20400, 1300)
		RandomSleep(2000)
		$mapLoaded = WaitMapLoading($ID_SHARDS_OF_ORR_LVL_2)
	WEnd
	Return SoOIsRunFailed() ? $FAIL : $SUCCESS
EndFunc


;~ Clear SoO floor 2
Func ClearSoOFloor2()
	Info('------------------------------------')
	Info('Second floor')
	$soo_current_floor = 2
	$soo_floor_powerstone_used = False
	If SoOConsetsActive() Then SoOUseConset()
	SoODeployLegionnaireCrystal()

	Local $firstRoomfirstTime = True
	Local $braziersLit = False
	While Not SoOIsRunFailed() And Not IsAgentInRange(GetMyAgent(), -11000, -6000, $RANGE_EARSHOT)
		If CheckStuck('SoO Floor 2 - First Room', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		WaitUntilPartyAlive()
		UseMoraleConsumableIfNeeded()
		SoOHandleFloorPowerstoneOfCourage()
		UseSummoningStone()
		SoOTakeBlessingAt(-14076, -19457)

		; Remember wipe count so we can detect new wipes even after party has respawned
		Local $wipesBefore = $party_failures_count

		; ---- Recovery path ----
		; Triggered when we've already made progress: either this is not the first
		; loop iteration, OR the braziers are already lit (wipe during first pass).
		; In both cases we must sweep enemies from shrine to destination before any
		; other action — otherwise the party walks into the same mobs that caused
		; the previous wipe.
		If Not $firstRoomfirstTime Or $braziersLit Then
			; Always start with a shrine→torch-room sweep so the path is clear.
			MoveAggroAndKillInRange(-14600, -16650, 'Recovery: shrine to step 1', $PLAYER_AGGRO_RANGE)
			MoveAggroAndKillInRange(-16600, -16500, 'Recovery: step 2 torch chest area', $PLAYER_AGGRO_RANGE)
			MoveAggroAndKillInRange(-9300, -17300, 'Recovery: step 3 area', $PLAYER_AGGRO_RANGE)
			MoveAggroAndKillInRange(-9600, -16600, 'Recovery: step 4 approach', $PLAYER_AGGRO_RANGE)
			MoveAggroAndKillInRange(-10033, -12701, 'Recovery: torch room entrance', $PLAYER_AGGRO_RANGE)

			If $braziersLit Then
				; Braziers already lit — sweep exit corridor and go straight to exit.
				Info('Recovery: braziers already lit, sweeping corridor to exit')
				MoveAggroAndKillInRange(-9358, -12411, 'Recovery: torch room center', $PLAYER_AGGRO_RANGE)
				; The second room's braziers need the torch that dropped when we died here
				MoveTo(-8912, -13586)
				RandomSleep(500)
				PickUpTorch()
				MoveAggroAndKillInRange(-10500, -9600, 'Recovery: step 9', $PLAYER_AGGRO_RANGE)
				MoveAggroAndKillInRange(-11000, -7800, 'Recovery: step 10', $PLAYER_AGGRO_RANGE)
				MoveAggroAndKillInRange(-11000, -6000, 'Recovery: step 11 exit', $PLAYER_AGGRO_RANGE)
				If $party_failures_count > $wipesBefore Then ContinueLoop
				; Walk to exit point so the outer While condition sees us there.
				MoveTo(-11000, -6000)
				ContinueLoop
			Else
				; Braziers not lit yet — sweep the rest of torch room and corridor,
				; then sweep back to shrine so the party can safely restart.
				MoveAggroAndKillInRange(-10500, -9600, 'Recovery: step 9', $PLAYER_AGGRO_RANGE)
				MoveAggroAndKillInRange(-11000, -7800, 'Recovery: step 10', $PLAYER_AGGRO_RANGE)
				MoveAggroAndKillInRange(-11000, -6000, 'Recovery: step 11 exit', $PLAYER_AGGRO_RANGE)
				MoveAggroAndKillInRange(-14076, -19457, 'Recovery: back to shrine', $PLAYER_AGGRO_RANGE)
				If $party_failures_count > $wipesBefore Then ContinueLoop
				; Now that enemies are cleared, restart the normal torch sequence.
			EndIf
		EndIf

		; ---- Normal sequence (first pass or after recovery sweep) ----
		MoveAggroAndKillInRange(-14600, -16650, '1', $PLAYER_AGGRO_RANGE)
		MoveAggroAndKillInRange(-16600, -16500, '2', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop

		; Fight any nearby foes before touching the chest — opening it mid-combat is suicide.
		If CountFoesInRangeOfAgent(GetMyAgent(), $PLAYER_AGGRO_RANGE) > 0 Then
			Info('Enemies near torch chest — clearing first')
			MoveAggroAndKillInRange(-14709, -16548, 'Clear before torch chest', $PLAYER_AGGRO_RANGE)
			If $party_failures_count > $wipesBefore Then ContinueLoop
		EndIf

		Info('Open torch chest')
		ClearTarget()
		Sleep(500)

		; Doubled to secure bot
		For $i = 1 To 2
			MoveTo(-14709, -16548)
			TargetNearestItem()
			RandomSleep(1500)
			ActionInteract()
			RandomSleep(500)
			ActionInteract()
			RandomSleep(500)
		Next

		Info('Loot the torch chest')
		For $i = 1 To 2
			PickUpItems()
			RandomSleep(1000)
		Next

		Info('Pick up torch')
		PickUpTorch()

		MoveAggroAndKillInRange(-9300, -17300, '3', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		; Pick up again in case of death
		PickUpTorch()
		MoveAggroAndKillInRange(-9600, -16600, '4', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		; Pick up again in case of death
		PickUpTorch()
		InteractWithTorchOrBrazierAt(-11242, -14612, 'Light up torch')

		Info('Get in torch room')
		MoveTo(-10033, -12701)
		; Fight any foes that followed us before lighting braziers.
		If CountFoesInRangeOfAgent(GetMyAgent(), $PLAYER_AGGRO_RANGE) > 0 Then
			Info('Enemies at torch room entrance — clearing first')
			MoveAggroAndKillInRange(-10033, -12701, 'Clear torch room entrance', $PLAYER_AGGRO_RANGE)
			If $party_failures_count > $wipesBefore Then ContinueLoop
		EndIf
		InteractWithTorchOrBrazierAt(-11019, -11550, 'Lighting brazier 1')
		InteractWithTorchOrBrazierAt(-9028, -9021, 'Lighting brazier 2')
		InteractWithTorchOrBrazierAt(-6805, -11511, 'Lighting brazier 3')
		InteractWithTorchOrBrazierAt(-8984, -13842, 'Lighting brazier 4')
		$braziersLit = True
		If $party_failures_count > $wipesBefore Then ContinueLoop

		Info('Drop torch')
		DropBundle()
		RandomSleep(500)
		Info('Kill group')
		MoveAggroAndKillInRange(-9358, -12411, '5', $PLAYER_AGGRO_RANGE)
		MoveAggroAndKillInRange(-10143, -11136, '6', $PLAYER_AGGRO_RANGE)
		MoveAggroAndKillInRange(-8871, -9951, '7', $PLAYER_AGGRO_RANGE)
		MoveAggroAndKillInRange(-7722, -11522, '8', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop

		MoveTo(-8912, -13586)
		Sleep(500)
		Info('Pick up torch')
		PickUpTorch()

		MoveAggroAndKillInRange(-10500, -9600, '9', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		PickUpTorch()
		MoveAggroAndKillInRange(-11000, -7800, '10', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		PickUpTorch()
		MoveAggroAndKillInRange(-11000, -6000, '11', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		; Pick up again in case of death
		PickUpTorch()
		; Ensure player is at exit point so the while condition passes
		MoveTo(-11000, -6000)
		$firstRoomfirstTime = False
	WEnd

	Local $secondRoomfirstTime = True
	Local $mapLoaded = False
	While Not SoOIsRunFailed() And Not $mapLoaded
		If CheckStuck('SoO Floor 2 - Second Room', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		WaitUntilPartyAlive()
		UseMoraleConsumableIfNeeded()
		SoOHandleFloorPowerstoneOfCourage()
		UseSummoningStone()

		Local $shrineRecovered = False
		If IsAgentInRange(GetMyAgent(), -14076, -19457, 1250) Then
			Info('Group wiped, fighting back from shrine to exit corridor')
			CancelAll()
			MoveAggroAndKillInRange(-9600, -16600, 'Recovery: shrine to step 4', $PLAYER_AGGRO_RANGE)
			MoveAggroAndKillInRange(-10033, -12701, 'Recovery: torch room entrance', $PLAYER_AGGRO_RANGE)
			MoveAggroAndKillInRange(-10500, -9600, 'Recovery: step 9', $PLAYER_AGGRO_RANGE)
			MoveAggroAndKillInRange(-11000, -6000, 'Recovery: exit', $PLAYER_AGGRO_RANGE)
			PickUpTorch()
			$shrineRecovered = True
		EndIf

		If Not $secondRoomfirstTime And Not $shrineRecovered Then
			MoveAggroAndKillInRange(-17500, -9500, 'If not first loop, run back from end of floor to torch room 1', $PLAYER_AGGRO_RANGE)
			PickUpTorch()
			MoveTo(-16000, -8700)
			RandomSleep(500)
			MoveTo(-11500, -8400)
			RandomSleep(500)
			MoveTo(-11204, -4331)
			RandomSleep(500)
			MoveTo(-10500, -9600)
			RandomSleep(500)
			MoveTo(-8912, -13586)
			RandomSleep(500)
			Info('Pick up torch')
			PickUpTorch()
			MoveTo(-10500, -9600)
			RandomSleep(500)
			MoveTo(-11000, -6000)
			RandomSleep(500)
			PickUpTorch()
		EndIf

		; Remember wipe count so we can detect new wipes in the second room
		Local $wipesBefore = $party_failures_count

		; Poison trap between 12 and 13
		MoveAggroAndKillInRange(-6900, -4200, '12', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		; Pick up again in case of death
		PickUpTorch()
		MoveAggroAndKillInRange(-5000, -3500, '13', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		; Pick up again in case of death
		PickUpTorch()
		MoveAggroAndKillInRange(-4000, -4000, '14', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		PickUpTorch()
		MoveAggroAndKillInRange(-3900, -4163, '15', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		PickUpTorch()

		; Fight any nearby foes before lighting braziers — walking into fire mid-combat is suicide.
		If CountFoesInRangeOfAgent(GetMyAgent(), $PLAYER_AGGRO_RANGE) > 0 Then
			Info('Enemies near second-room braziers — clearing first')
			MoveAggroAndKillInRange(-3717, -4254, 'Clear before torch lighting', $PLAYER_AGGRO_RANGE)
			If $party_failures_count > $wipesBefore Then ContinueLoop
		EndIf

		InteractWithTorchOrBrazierAt(-3717, -4254, 'Light up torch')
		InteractWithTorchOrBrazierAt(-8251, -3240, 'Light up brazier 1')
		InteractWithTorchOrBrazierAt(-8278, -1670, 'Light up brazier 2')

		Info('Drop torch')
		DropBundle()
		RandomSleep(500)

		MoveAggroAndKillInRange(-6553, -2347, '16', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		MoveAggroAndKillInRange(-7733, -2487, '17', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		MoveAggroAndKillInRange(-6481, -2668, '18', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		PickUpItems()
		MoveAggroAndKillInRange(-9000, -4350, '19', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		; Poison trap between 19 and 20
		MoveAggroAndKillInRange(-11204, -4331, '20', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		MoveAggroAndKillInRange(-11500, -8400, '21', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		MoveAggroAndKillInRange(-16000, -8700, '22', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop
		MoveAggroAndKillInRange(-17500, -9500, '23', $PLAYER_AGGRO_RANGE)
		If $party_failures_count > $wipesBefore Then ContinueLoop

		$secondRoomfirstTime = False
		Info('Going through portal')
		If CheckStuck('SoO Floor 2 - Opening door', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL

		; Fight any stragglers before fumbling with the dungeon door.
		If CountFoesInRangeOfAgent(GetMyAgent(), $PLAYER_AGGRO_RANGE) > 0 Then
			Info('Enemies near dungeon door — clearing first')
			MoveAggroAndKillInRange(-18725, -9171, 'Clear before dungeon door', $PLAYER_AGGRO_RANGE)
			If $party_failures_count > $wipesBefore Then ContinueLoop
		EndIf

		Info('Open dungeon door')
		ClearTarget()
		; Tripled to secure bot
		For $i = 1 To 3
			MoveTo(-18725, -9171)
			TargetNearestItem()
			ActionInteract()
			RandomSleep(500)
			ActionInteract()
			RandomSleep(500)
		Next
		MoveTo(-18725, -9171)
		Move(-19300, -8200)
		RandomSleep(2000)
		$mapLoaded = WaitMapLoading($ID_SHARDS_OF_ORR_LVL_3)
		If Not $mapLoaded Then Warn('SoO floor 2: dungeon door did not open, the braziers are probably still dark')
	WEnd
	Return SoOIsRunFailed() ? $FAIL : $SUCCESS
EndFunc


;~ Clear SoO floor 3
Func ClearSoOFloor3()
	Info('------------------------------------')
	Info('Third floor')
	$soo_current_floor = 3
	$soo_floor_powerstone_used = False
	SoODeployLegionnaireCrystal()

	While Not SoOIsRunFailed() And Not IsAgentInRange(GetMyAgent(), 1100, 7100, 1250)
		If CheckStuck('SoO Floor 3 - First loop', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		CancelAllHeroes()
		SoOWaitUntilPartyAlive()
		If SoOConsetsActive() And Not IsQuestReward($ID_QUEST_LOST_SOULS) Then SoOUseConset()
		UseMoraleConsumableIfNeeded()
		SoOHandleFloorPowerstoneOfCourage()
		SoOTakeBlessingAt(17544, 18810)

		SoOFlagMoveAggroAndKill(16337, 16366, '1', $SOO_AGGRO_RANGE)
		SoOFlagMoveAggroAndKill(16313, 17997, '2', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(16000, 18400, '3', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(10000, 19425, '4', $SOO_AGGRO_RANGE)
		; Poison trap between 4 and 5
		SoOMoveAggroAndKill(9600, 18700, '5', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(9100, 18000, '6', $SOO_AGGRO_RANGE)
		SoOFlagMoveAggroAndKill(9000, 17000, '7', $SOO_AGGRO_RANGE)
		SoOFlagMoveAggroAndKill(8000, 15000, '8', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(4000, 9200, '9', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(1800, 7500, '10', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(2300, 8000, '11', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(1100, 7100, '12', $SOO_AGGRO_RANGE)
	WEnd

	CancelAllHeroes()

	Local $floor3SecondLoopTimer = TimerInit()
	Local $soo_floor3_torch_sequence_done = False
	While Not SoOIsRunFailed() And Not IsAgentInRange(GetMyAgent(), -8650, 9200, 1250)
		If CheckStuck('SoO Floor 3 - Second loop', $MAX_SOO_FARM_DURATION) == $FAIL Then Return $FAIL
		CancelAllHeroes()
		If TimerDiff($floor3SecondLoopTimer) > $SOO_FLOOR3_SECOND_LOOP_TIMEOUT_MS Then
			Error('Bot appears to be stuck at: SoO Floor 3 - Second loop. Restarting run.')
			Return $FAIL
		EndIf
		SoOWaitUntilPartyAlive()
		If SoOConsetsActive() And Not IsQuestReward($ID_QUEST_LOST_SOULS) Then SoOUseConset()
		UseMoraleConsumableIfNeeded()
		SoOHandleFloorPowerstoneOfCourage()

		If $soo_floor3_torch_sequence_done Then
			Info('Torch sequence already done, heading directly to portal')
			SoOMoveAggroAndKill(-9850, 7600, 'Approaching portal', $SOO_AGGRO_RANGE)
			SoOMoveAggroAndKill(-8650, 9200, 'At portal', $SOO_AGGRO_RANGE)
			CancelAllHeroes()
			ContinueLoop
		EndIf

		SoOMoveAggroAndKill(-2300, 8000, 'Triggering beacon 2', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-4500, 6500, '1', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-6523, 5533, '2', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-10000, 3400, '3', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-11500, 3500, '4', $SOO_AGGRO_RANGE)

		Info('Run time, fun time')
		SoOMoveAggroAndKill(-4723, 6703, '5', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-1337, 7825, '6', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(2913, 8190, '7', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(5846, 11037, '8', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(9796, 18960, '9', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(14068, 19549, '10', $SOO_AGGRO_RANGE)

		If IsPlayerDead() Or SoOIsRunFailed() Then
			SoOWaitUntilPartyAlive()
			Warn('Party wipe detected before torch sequence, restarting loop to recover')
			ContinueLoop
		EndIf

		Info('Open torch chest')
		ClearTarget()
		; Doubled to secure bot
		For $i = 1 To 2
			RandomSleep(500)
			MoveTo(16134, 17590)
			TargetNearestItem()
			RandomSleep(1500)
			ActionInteract()
			RandomSleep(500)
			ActionInteract()
			RandomSleep(500)
		Next
		If IsPlayerDead() Or SoOIsRunFailed() Then
			SoOWaitUntilPartyAlive()
			Warn('Party wipe detected after torch chest — restarting loop to recover')
			ContinueLoop
		EndIf
		Info('Loot the torch chest')
		For $i = 1 To 2
			PickUpItems()
			RandomSleep(1000)
		Next
		Info('Pick up torch')
		PickUpTorch()
		If IsPlayerDead() Or SoOIsRunFailed() Then
			SoOWaitUntilPartyAlive()
			Warn('Party wipe detected after picking up torch — restarting loop to recover')
			ContinueLoop
		EndIf

		InteractWithTorchOrBrazierAt(15692, 17111, 'Light up torch')
		InteractWithTorchOrBrazierAt(12969, 19842, 'Light up brazier 1')
		MoveTo(9657, 18783)
		InteractWithTorchOrBrazierAt(8236, 16950, 'Light up brazier 2')
		MoveTo(8000, 14708)
		MoveTo(6102, 12590)
		InteractWithTorchOrBrazierAt(5549, 9920, 'Light up brazier 3')
		InteractWithTorchOrBrazierAt(-536, 6109, 'Light up brazier 4')
		MoveTo(-2346, 7961)
		MoveTo(-4329, 6606)
		InteractWithTorchOrBrazierAt(-3814, 5599, 'Light up brazier 5')
		InteractWithTorchOrBrazierAt(-4959, 7558, 'Light up brazier 6')
		InteractWithTorchOrBrazierAt(-7532, 4536, 'Light up brazier 7')
		InteractWithTorchOrBrazierAt(-8814, 3727, 'Light up brazier 8')
		InteractWithTorchOrBrazierAt(-11044, 482, 'Light up brazier 9')
		InteractWithTorchOrBrazierAt(-12686, 2945, 'Light up brazier 10')

		Info('Drop torch')
		DropBundle()
		RandomSleep(500)

		If IsPlayerDead() Or SoOIsRunFailed() Then
			SoOWaitUntilPartyAlive()
			Warn('Party wipe detected before keyboss — restarting loop to recover')
			ContinueLoop
		EndIf
		Info('Keyboss')
		SoOMoveAggroAndKill(-11600, 2400, '14', $SOO_AGGRO_RANGE)
		SoOMoveAggroAndKill(-10000, 3000, '15', $SOO_AGGRO_RANGE)

		PickUpItems()
		SharedLootCollectDungeonKey(-10000, 3000, 'SoO floor 3')

		SoOMoveAggroAndKill(-9200, 6000, '16', $SOO_AGGRO_RANGE)

		Info('Open dungeon door')
		ClearTarget()

		; Doubled to secure bot
		For $i = 1 To 2
			RandomSleep(500)
			MoveTo(-9214, 6323)
			TargetNearestItem()
			Sleep(1500)
			ActionInteract()
			RandomSleep(500)
			ActionInteract()
		Next

		$soo_floor3_torch_sequence_done = True
	WEnd

	Local $largerSoOAggroRange = $RANGE_SPELLCAST + 500
	Local $bossRoomEntryDone = False
	$soo_floor3_final_fight_conset_uptime = True
	$soo_boss_summon_sickness_seen = False
	$soo_boss_summon_last_attempt = TimerInit()
	AdlibRegister('SoOFinalFightConsetUptimeTick', 1000)
	While Not SoOIsRunFailed() And Not IsQuestReward($ID_QUEST_LOST_SOULS)
		If CheckStuck('SoO Floor 3 - Third loop', $MAX_SOO_FARM_DURATION) == $FAIL Then
			AdlibUnRegister('SoOFinalFightConsetUptimeTick')
			$soo_floor3_final_fight_conset_uptime = False
			Return $FAIL
		EndIf
		CancelAllHeroes()
		Local $wasWiped = IsPlayerAndPartyWiped()
		SoOWaitUntilPartyAlive()
		If $wasWiped Then
			Info('Party wipe detected during boss fight — clearing hero flags so they follow from shrine')
		ElseIf IsPlayerDead() Then
			CancelAllHeroes()
			RandomSleep(200)
			ContinueLoop
		EndIf
		If SoOConsetsActive() Then SoOUseConset()

		Info('Boss room')
		UseMoraleConsumableIfNeeded()
		; The floor 3 loop already stops at the portal, so only repeated passes need the corner waypoint
		If $bossRoomEntryDone Then SoOMoveAggroAndKill(-9850, 7600, '1', $largerSoOAggroRange)
		$bossRoomEntryDone = True
		SoOMoveAggroAndKill(-8650, 9200, '2', $largerSoOAggroRange)
		SoOMoveAggroAndKill(-9150, 10250, '3', $largerSoOAggroRange)
		SoOMoveAggroAndKill(-9450, 10550, '4', $largerSoOAggroRange)
		SoOMoveAggroAndKill(-13300, 13550, '5', $largerSoOAggroRange)
		MoveTo(-13900, 13500)
		; Fire traps between 5 6 and 7
		SoOFlagMoveAggroAndKill(-15250, 15900, '6', $largerSoOAggroRange)
		;~ The Legionnaire crystal goes off for the Fendi Nin fight no matter what the GUI option says
		UseSummoningStone(True)
		Info('Boss fight, go in and move around to make sure its aggroed')
		SoOFlagMoveAggroAndKill(-16300, 16600, '7', $largerSoOAggroRange)
		SoOFlagMoveAggroAndKill(-15850, 17500, '8', $largerSoOAggroRange)
		Sleep(1000)
	WEnd
	AdlibUnRegister('SoOFinalFightConsetUptimeTick')
	$soo_floor3_final_fight_conset_uptime = False
	Local $hasQuestReward = IsQuestReward($ID_QUEST_LOST_SOULS)
	If SoOIsRunFailed() And Not $hasQuestReward Then Return $FAIL
	If $hasQuestReward Then
		; If boss is dead and reward is available, do not let old wipe counter skip chest looting.
		ResetFailuresCounter()
	EndIf

	CancelAllHeroes()

	; Chest items spawn with a short animation delay, so we need several passes
	MoveTo(-15800, 16950)
	Info('Opening Fendis chest')
	TargetNearestItem()
	ActionInteract()
	RandomSleep(3000)

	For $pass = 1 To 4
		PickUpItems()
		RandomSleep(1000)
	Next
	Return $SUCCESS
EndFunc


Func SoOFinalFightConsetUptimeTick()
	If Not $soo_floor3_final_fight_conset_uptime Then Return
	If IsQuestReward($ID_QUEST_LOST_SOULS) Then Return
	SoOHandleBossPowerstoneOfCourage()
	SoOMaintainBossSummon()
	If Not SoOConsetsActive() Then Return
	SoOUseConset()
EndFunc


;~ Summoning Sickness lands on the summoner once the ally is gone, so a cleared sickness after
;~ one we saw means the Legionnaire died. The slow retry covers summons that expire instead.
Func SoOMaintainBossSummon()
	If GetEffectTimeRemaining(GetEffect($ID_SUMMONING_SICKNESS)) > 0 Then
		$soo_boss_summon_sickness_seen = True
		Return
	EndIf
	If Not $soo_boss_summon_sickness_seen And TimerDiff($soo_boss_summon_last_attempt) < $SOO_BOSS_SUMMON_RETRY_MS Then Return
	If UseSummoningStone(True) Then
		$soo_boss_summon_sickness_seen = False
		$soo_boss_summon_last_attempt = TimerInit()
	EndIf
EndFunc


;~ Powerstone of Courage revives the whole party and wipes its death penalty, so it is spent as soon
;~ as one of our own members passes -44% DP. Returns True when a stone was actually used.
Func SoOUsePowerstoneOfCourage($context)
	If TimerDiff($soo_powerstone_last_use) < $SOO_POWERSTONE_COOLDOWN_MS Then Return False
	If Not SoOAnyPartyMemberAtDeepMalus() Then Return False
	$soo_powerstone_last_use = TimerInit()
	If UseItemFromInventory($ID_POWERSTONE_OF_COURAGE, True) == $FAIL Then
		If Not $soo_powerstone_unavailable Then Warn('SoO powerstone: no Powerstone of Courage in the inventory, the death penalty cannot be cleared')
		$soo_powerstone_unavailable = True
		Return False
	EndIf
	$soo_powerstone_unavailable = False
	$soo_powerstones_used += 1
	Info('SoO powerstone: ' & $context & ' - death penalty above ' & Abs($SOO_POWERSTONE_MALUS_THRESHOLD) & '% - used Powerstone of Courage (' & $soo_powerstones_used & ' this run)')
	Return True
EndFunc


;~ One stone per floor, on top of the two the Fendi Nin fight gets
Func SoOHandleFloorPowerstoneOfCourage()
	If $soo_floor_powerstone_used Then Return
	If Not SoOAnyPartyMemberAtDeepMalus() Then Return
	If SoOUsePowerstoneOfCourage('floor ' & $soo_current_floor) Then $soo_floor_powerstone_used = True
EndFunc


;~ Fendi Nin has its own two charges, a third deep death penalty means the run cannot recover
Func SoOHandleBossPowerstoneOfCourage()
	If $soo_powerstone_limit_reached Then Return
	If $soo_boss_powerstones_used >= $SOO_POWERSTONE_BOSS_MAX_USES Then
		If SoOAnyPartyMemberAtDeepMalus() Then $soo_powerstone_limit_reached = True
		Return
	EndIf
	If SoOUsePowerstoneOfCourage('Fendi Nin') Then $soo_boss_powerstones_used += 1
EndFunc


Func SoOAnyPartyMemberAtDeepMalus()
	For $i = 0 To GetHeroCount()
		If GetMorale($i) <= $SOO_POWERSTONE_MALUS_THRESHOLD Then Return True
	Next
	Return False
EndFunc


;~ Function to interact with torches and braziers
Func InteractWithTorchOrBrazierAt($X, $Y, $message)
	Info($message)
	MoveTo($X, $Y)
	TargetNearestItem()
	Sleep(250)
	ActionInteract()
	RandomSleep(1000)
	ActionInteract()
	RandomSleep(1000)
	ActionInteract()
	Sleep(250)
EndFunc


;~ Pick up the torch
Func PickUpTorch()
	Local $agents = GetAgentArray($ID_AGENT_TYPE_ITEM)
	Local $deadlock
	For $agent In $agents
		Local $agentID = DllStructGetData($agent, 'ID')
		Local $item = GetItemByAgentID($agentID)
		If (DllStructGetData(($item), 'ModelID') == $ID_SOO_TORCH) Then
			Info('Torch: (' & Round(DllStructGetData($agent, 'X')) & ', ' & Round(DllStructGetData($agent, 'Y')) & ')')
			$deadlock = TimerInit()
			While GetAgentExists($agentID)
				PickUpItem($item)
				RandomSleep(500)
				If IsPlayerDead() Then Return False
				If TimerDiff($deadlock) > 20000 Then
					Error('Could not get torch at (' & DllStructGetData($agent, 'X') & ', ' & DllStructGetData($agent, 'Y') & ')')
					Return False
				EndIf
			WEnd
			Return True
		EndIf
	Next
	Return False
EndFunc
