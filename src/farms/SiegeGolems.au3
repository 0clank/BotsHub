#CS ===========================================================================
==================================================================================
|	Siege Golems farm bot								|
|	Ice Caves of Sorrow in Hard Mode						|
|	Monk keeps Protective Spirit and Shield of Absorption up and spikes with	|
|	Shield of Judgment mirrored through Arcane Echo					|
==================================================================================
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
#include '../../lib/GWA2_ID_Maps.au3'
#include '../../lib/GWA2_ID_Skills.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/GWA2.au3'
#include '../../lib/Utils-Agents.au3'
#include '../../lib/Utils-Console.au3'
#include '../../lib/Utils-Storage.au3'
#include '../../lib/Utils.au3'
#include '../utilities/SupportTeam.au3'


#Region Configuration
Global Const $SIEGE_GOLEMS_PLAYER_SKILLBAR		= 'OwUUMKX+UoS1D3VGELBRA0kAEyDA'
Global Const $SIEGE_GOLEMS_OGDEN_SKILLBAR		= 'OwUSMOIHREgAAAAAAAAA'
Global Const $SIEGE_GOLEMS_MORGAHN_SKILLBAR		= 'OQijEamM6Om4bMPeHPsBAAAAAA'

Global Const $SIEGE_GOLEMS_PROTECTIVE_SPIRIT		= 1
Global Const $SIEGE_GOLEMS_SHIELD_OF_ABSORPTION		= 2
Global Const $SIEGE_GOLEMS_SHIELD_OF_JUDGMENT		= 3
Global Const $SIEGE_GOLEMS_ARCANE_ECHO			= 4
Global Const $SIEGE_GOLEMS_MANTRA_OF_RESOLVE		= 5
Global Const $SIEGE_GOLEMS_I_AM_UNSTOPPABLE		= 6
Global Const $SIEGE_GOLEMS_BLESSED_AURA			= 7
Global Const $SIEGE_GOLEMS_BALTHAZARS_SPIRIT		= 8

Global Const $SIEGE_GOLEMS_OGDEN_SPELL_BREAKER		= 1
Global Const $SIEGE_GOLEMS_MORGAHN_ENDURING_HARMONY	= 1
Global Const $SIEGE_GOLEMS_MORGAHN_MAKE_HASTE		= 2

Global Const $SIEGE_GOLEMS_WEAPON_SET			= 2
#EndRegion Configuration

; ==== Constants ====
Global Const $SIEGE_GOLEMS_FARM_INFORMATIONS = 'Farms Siege Golems in Ice Caves of Sorrow in Hard Mode.' & @CRLF _
	& 'For best results, have :' & @CRLF _
	& '- 16 Protection Prayers, high Divine Favor and Inspiration Magic for Mantra of Resolve' & @CRLF _
	& '- a weapon with 20% longer enchantments and +5 energy' & @CRLF _
	& '- Ogden and Morgahn unlocked, with the hero builds loaded by the bot' & @CRLF _
	& 'The monk keeps Protective Spirit and Shield of Absorption up at all times, ' & @CRLF _
	& 'runs to the fight spot and kills with Shield of Judgment mirrored by Arcane Echo.'
Global Const $SIEGE_GOLEMS_FARM_DURATION = 8 * 60 * 1000
Global Const $SIEGE_GOLEMS_EXPLORABLE_MAP = 26

Global Const $SIEGE_GOLEMS_OUTPOST_PORTAL_X = -23036
Global Const $SIEGE_GOLEMS_OUTPOST_PORTAL_Y = -5425
Global Const $SIEGE_GOLEMS_LEAVE_X = 22889
Global Const $SIEGE_GOLEMS_LEAVE_Y = -11737

Global Const $SIEGE_GOLEMS_RUN_TO_CAST_PATH[][2] = [ _
	[22513, -11978], _
	[22197, -12282], _
	[21898, -12530], _
	[21594, -12766], _
	[21280, -12994], _
	[20949, -13189], _
	[20578, -13285], _
	[20138, -13172], _
	[19898, -12795], _
	[19720, -12449], _
	[19529, -12030], _
	[19402, -11667], _
	[19286, -11295], _
	[19175, -10923], _
	[19067, -10556], _
	[18955, -10171], _
	[18847, -9801], _
	[18740, -9433], _
	[18632, -9060], _
	[18523, -8687] _
]

Global Const $SIEGE_GOLEMS_RUN_TO_FIGHT_PATH[][2] = [ _
	[18225, -8421], _
	[17864, -8285], _
	[17477, -8265], _
	[17091, -8282], _
	[16700, -8306], _
	[16310, -8328], _
	[15922, -8339], _
	[15529, -8331], _
	[15141, -8289], _
	[14711, -8155], _
	[14272, -8050], _
	[14141, -7675], _
	[14434, -7333], _
	[14805, -7220], _
	[15186, -7122], _
	[15563, -7030], _
	[15898, -6840], _
	[16203, -6589], _
	[16394, -6214], _
	[16547, -5851], _
	[16721, -5500], _
	[16811, -5398] _
]

;~ One short swing west to pick up the spot 1 group, then straight north to aggro the last pack and stand there
Global Const $SIEGE_GOLEMS_RUN_TO_LAST_GROUP_PATH[][2] = [ _
	[16330, -5353], _
	[16500, -5200], _
	[16693, -5025], _
	[17031, -4607], _
	[17336, -3947], _
	[17602, -3244], _
	[17635, -2889], _
	[17771, -2394], _
	[18048, -1671], _
	[18969, -1219], _
	[19130, -1170], _
	[19114, -1002], _
	[19939, -832], _
	[20416, -673], _
	[20632, -532], _
	[20823, -544], _
	[21089, -390], _
	[21225, -149], _
	[21324, 36] _
]

Global Const $SIEGE_GOLEMS_ECHO_DELAY_MS = 19000
Global Const $SIEGE_GOLEMS_FIGHT_TIMEOUT_MS = 240000
Global Const $SIEGE_GOLEMS_FIGHT_SETTLE_MS = 1500
Global Const $SIEGE_GOLEMS_PROTECTIVE_SPIRIT_ENERGY = 15
Global Const $SIEGE_GOLEMS_ENGAGE_RANGE = $RANGE_LONGBOW
Global Const $SIEGE_GOLEMS_APPROACH_GUARD_RANGE = $RANGE_LONGBOW
Global Const $SIEGE_GOLEMS_STATUS_LOG_MS = 1000
Global Const $SIEGE_GOLEMS_PS_REFRESH_MS = 11000
Global Const $SIEGE_GOLEMS_MANTRA_REFRESH_MS = 18000
Global Const $SIEGE_GOLEMS_MODELID_ICE_IMP = 2584
Global Const $SIEGE_GOLEMS_LOOT_CHECK_MS = 60000
Global Const $SIEGE_GOLEMS_CAST_VERIFY_MS = 250
Global Const $SIEGE_GOLEMS_INTERRUPT_MEMORY_MS = 30000
Global Const $SIEGE_GOLEMS_LOOT_RANGE = $RANGE_SPIRIT
Global Const $SIEGE_GOLEMS_LOOT_WALK_MS = 3000
Global Const $SIEGE_GOLEMS_LOOT_MAX_ITEMS = 3
Global Const $SIEGE_GOLEMS_IAU_REFRESH_MS = 18000
Global Const $SIEGE_GOLEMS_SPIKE_MIN_ENERGY = 25
Global Const $SIEGE_GOLEMS_SOJ_MIN_ENERGY = 10
Global Const $SIEGE_GOLEMS_SPIKE_PS_GUARD_MS = 8000
Global Const $SIEGE_GOLEMS_PROTECTION_LEAD_MS = 1000
Global Const $SIEGE_GOLEMS_HOLD_MAX_FOES = 8
Global Const $SIEGE_GOLEMS_PROTECTION_WAIT_MS = 2500

Global $siege_golems_farm_setup = False
Global $siege_golems_ogden_hero = Null
Global $siege_golems_morgahn_hero = Null
Global $siege_golems_mantra_active = False
Global $siege_golems_prot_active = False
Global $siege_golems_aggro_check = False
Global $siege_golems_soj_timer = 0
Global $siege_golems_log_handle = -1
Global $siege_golems_log_timer = 0
Global $siege_golems_log_run = 0
Global $siege_golems_status_timer = 0
Global $siege_golems_fight_started = False
Global $siege_golems_spike_while_walking = False
Global $siege_golems_ps_timer = 0
Global $siege_golems_soa_timer = 0
Global $siege_golems_mantra_timer = 0
Global $siege_golems_iau_timer = 0
Global $siege_golems_loot_timer = 0
Global $siege_golems_looting = False
Global $siege_golems_knocked = False
Global $siege_golems_interrupt_timer = 0
Global $siege_golems_holding = False


;~ Main method to farm Siege Golems
Func SiegeGolemsFarm()
	If $siege_golems_log_handle == -1 Then SiegeGolemsLogInit()
	$siege_golems_log_run += 1
	$siege_golems_ps_timer = 0
	$siege_golems_soa_timer = 0
	$siege_golems_mantra_timer = 0
	$siege_golems_iau_timer = 0
	$siege_golems_loot_timer = 0
	$siege_golems_looting = False
	$siege_golems_knocked = False
	$siege_golems_interrupt_timer = 0
	$siege_golems_holding = False
	SiegeGolemsLogWrite('run_start')

	If Not $siege_golems_farm_setup And SetupSiegeGolemsFarm() == $FAIL Then Return $PAUSE

	Local $result = SiegeGolemsRun()
	If $result == $SUCCESS Then Info('Successfully cleared the Siege Golems')
	If $result == $FAIL Then Info(IsPlayerDead() ? 'Player died. Could not clear the Siege Golems' : 'Run aborted. Could not clear the Siege Golems')
	SiegeGolemsLogWrite('run_end', 'result=' & $result)
	TravelToOutpost($ID_ICE_CAVES_OF_SORROW, $district_name)
	Return $result
EndFunc


Func SetupSiegeGolemsFarm()
	Info('Setting up farm')
	If TravelToOutpost($ID_ICE_CAVES_OF_SORROW, $district_name) == $FAIL Then Return $FAIL
	SwitchMode($ID_HARD_MODE)
	If SiegeGolemsSetupTeam() == $FAIL Then Return $FAIL
	If SiegeGolemsSetupPlayer() == $FAIL Then Return $FAIL
	If SiegeGolemsSetupHeroes() == $FAIL Then Return $FAIL
	SupportTeamOpenHeroPanels('Siege Golems')
	If SiegeGolemsEnterExplorable() == $FAIL Then Return $FAIL
	If SiegeGolemsRezone() == $FAIL Then Return $FAIL
	$siege_golems_farm_setup = True
	Info('Preparations complete')
	Return $SUCCESS
EndFunc


Func SiegeGolemsSetupTeam()
	Local $heroIDs[2] = [$ID_OGDEN, $ID_GENERAL_MORGAHN]
	If Not SupportTeamHasExactHeroes($heroIDs, 3) Then
		KickAllHeroes()
		RandomSleep(500)
		If AddRequiredHero($ID_OGDEN) == $FAIL Then Return $FAIL
		If AddRequiredHero($ID_GENERAL_MORGAHN) == $FAIL Then Return $FAIL

		Local $timer = TimerInit()
		While GetPartySize() < 3 And TimerDiff($timer) < 9000
			RandomSleep(250)
		WEnd
	EndIf

	$siege_golems_ogden_hero = GetHeroNumberByHeroID($ID_OGDEN)
	$siege_golems_morgahn_hero = GetHeroNumberByHeroID($ID_GENERAL_MORGAHN)
	If $siege_golems_ogden_hero == Null Or $siege_golems_morgahn_hero == Null Then
		Warn('Siege Golems team: Ogden and Morgahn did not join. Party=' & GetPartySize() & ', heroes=' & GetHeroCount())
		Return $FAIL
	EndIf
	Return $SUCCESS
EndFunc


Func SiegeGolemsSetupPlayer()
	If DllStructGetData(GetMyAgent(), 'Primary') <> $ID_MONK Then
		Warn('You need to run this farm bot as Monk')
		Return $FAIL
	EndIf
	Info('Setting up player build skill bar')
	If Not HeroHasTemplate(0, $SIEGE_GOLEMS_PLAYER_SKILLBAR) Then
		LoadSkillTemplate($SIEGE_GOLEMS_PLAYER_SKILLBAR)
		RandomSleep(250)
	EndIf
	ChangeWeaponSet($SIEGE_GOLEMS_WEAPON_SET)
	Return $SUCCESS
EndFunc


Func SiegeGolemsSetupHeroes()
	Info('Setting up hero build skill bars')
	If Not HeroHasTemplate($siege_golems_ogden_hero, $SIEGE_GOLEMS_OGDEN_SKILLBAR) Then
		LoadSkillTemplate($SIEGE_GOLEMS_OGDEN_SKILLBAR, $siege_golems_ogden_hero)
		RandomSleep(250)
	EndIf
	If Not HeroHasTemplate($siege_golems_morgahn_hero, $SIEGE_GOLEMS_MORGAHN_SKILLBAR) Then
		LoadSkillTemplate($SIEGE_GOLEMS_MORGAHN_SKILLBAR, $siege_golems_morgahn_hero)
		RandomSleep(250)
	EndIf
	SiegeGolemsLockHeroSkills()
	Return $SUCCESS
EndFunc


;~ The hand-cast hero skills stay off the hero AI, which re-enables them whenever the team build is reloaded
Func SiegeGolemsLockHeroSkills()
	DisableHeroSkillSlot($siege_golems_ogden_hero, $SIEGE_GOLEMS_OGDEN_SPELL_BREAKER)
	DisableHeroSkillSlot($siege_golems_morgahn_hero, $SIEGE_GOLEMS_MORGAHN_ENDURING_HARMONY)
	DisableHeroSkillSlot($siege_golems_morgahn_hero, $SIEGE_GOLEMS_MORGAHN_MAKE_HASTE)
EndFunc


;~ One run: rezone into a fresh instance, run to the cast spot, then run to the fight spot
Func SiegeGolemsRun()
	If SiegeGolemsEnterExplorable() == $FAIL Then Return $PAUSE

	SiegeGolemsLockHeroSkills()
	$siege_golems_prot_active = False
	$siege_golems_fight_started = False
	ChangeWeaponSet($SIEGE_GOLEMS_WEAPON_SET)
	SiegeGolemsCastMaintainedEnchants()
	If SiegeGolemsWalkPath($SIEGE_GOLEMS_RUN_TO_CAST_PATH, False, False, $SIEGE_GOLEMS_APPROACH_GUARD_RANGE) == $FAIL Then Return $FAIL

	SiegeGolemsCastPreparation()
	If SiegeGolemsWalkPath($SIEGE_GOLEMS_RUN_TO_FIGHT_PATH, True) == $FAIL Then Return $FAIL

	If SiegeGolemsWalkPath($SIEGE_GOLEMS_RUN_TO_LAST_GROUP_PATH, True, True) == $FAIL Then Return $FAIL
	Return SiegeGolemsFight()
EndFunc


;~ The first pack is meant to die on the move, so the whole opener goes up in one burst and keeps running while the second spot is walked
Func SiegeGolemsStartFightChoreo()
	Info('Starting the fight choreo')
	$siege_golems_mantra_active = True
	$siege_golems_aggro_check = True
	$siege_golems_soj_timer = 0
	SiegeGolemsLogWrite('fight_choreo_start', 'foes=' & CountFoesInRangeOfAgent(GetMyAgent(), $RANGE_EARSHOT + 400) & ';iau_ready=' & (IsRecharged($SIEGE_GOLEMS_I_AM_UNSTOPPABLE) ? 1 : 0))
	SiegeGolemsCastUnstoppableIfAggroed()
	SiegeGolemsCastSpike()
EndFunc


Func SiegeGolemsEnterExplorable()
	Info('Entering Ice Caves of Sorrow')
	MoveTo($SIEGE_GOLEMS_OUTPOST_PORTAL_X, $SIEGE_GOLEMS_OUTPOST_PORTAL_Y, 150)
	Move($SIEGE_GOLEMS_OUTPOST_PORTAL_X - 150, $SIEGE_GOLEMS_OUTPOST_PORTAL_Y - 150)
	If Not WaitMapLoading($SIEGE_GOLEMS_EXPLORABLE_MAP) Then
		Warn('Could not enter Ice Caves of Sorrow from the outpost')
		Return $FAIL
	EndIf
	RandomSleep(500)
	Return $SUCCESS
EndFunc


;~ Done once during the setup: leaving and re-entering parks the runner at the exit portal, which is where every later loop starts
Func SiegeGolemsRezone()
	Info('Rezoning')
	MoveTo($SIEGE_GOLEMS_LEAVE_X, $SIEGE_GOLEMS_LEAVE_Y, 200)
	Move($SIEGE_GOLEMS_LEAVE_X + 350, $SIEGE_GOLEMS_LEAVE_Y + 350)
	If Not WaitMapLoading($ID_ICE_CAVES_OF_SORROW) Then
		Warn('Could not leave Ice Caves of Sorrow')
		Return $FAIL
	EndIf
	RandomSleep(500)
	Return $SUCCESS
EndFunc


Func SiegeGolemsCastMaintainedEnchants()
	Local $me = GetMyAgent()
	If GetEffect($ID_BALTHAZARS_SPIRIT) == Null Then UseSkillEx($SIEGE_GOLEMS_BALTHAZARS_SPIRIT, $me)
	RandomSleep(250)
	If GetEffect($ID_BLESSED_AURA) == Null Then UseSkillEx($SIEGE_GOLEMS_BLESSED_AURA, $me)
	RandomSleep(250)
EndFunc


Func SiegeGolemsWalkPath($path, $aggroCheck = False, $spikeWhileWalking = False, $guardRange = 0)
	Local $count = UBound($path)
	$siege_golems_spike_while_walking = $spikeWhileWalking
	$siege_golems_aggro_check = $aggroCheck
	If $aggroCheck Then SiegeGolemsLogWrite('aggro_check_armed', 'points=' & $count)
	For $index = 0 To $count - 1
		If CheckStuck('Siege Golems', $SIEGE_GOLEMS_FARM_DURATION) == $FAIL Then Return $FAIL
		If IsPlayerDead() Then Return $FAIL
		;~ Ice Imps sometimes sit on the bridge, so the run stops outside their aggro range and casts from there
		If $guardRange > 0 Then
			Local $guardedFoes = CountFoesInRangeOfCoords($path[$index][0], $path[$index][1], $guardRange)
			If $guardedFoes > 0 Then
				Info('Foes near point ' & ($index + 1) & '/' & $count & ' - stopping short to cast')
				SiegeGolemsLogWrite('approach_guard', 'index=' & ($index + 1) & '/' & $count & ';foes=' & $guardedFoes)
				ExitLoop
			EndIf
		EndIf
		Info('Running to point ' & ($index + 1) & '/' & $count)
		SiegeGolemsLogWrite('path_point', 'index=' & ($index + 1) & '/' & $count & ';spike=' & ($spikeWhileWalking ? 1 : 0))
		If SiegeGolemsWalkTo($path[$index][0], $path[$index][1]) == $FAIL Then Return $FAIL
	Next
	$siege_golems_aggro_check = False
	$siege_golems_spike_while_walking = False
	Return $SUCCESS
EndFunc


;~ Water Trident only knocks a moving runner down, and a knockdown is what blocks the Shield of Absorption refresh, so a small pack gets stalled instead of outrun
Func SiegeGolemsHoldStill()
	If TimerDiff($siege_golems_iau_timer) <= $SIEGE_GOLEMS_IAU_REFRESH_MS Then Return False
	If IsRecharged($SIEGE_GOLEMS_I_AM_UNSTOPPABLE) Then Return False
	Return CountFoesInRangeOfAgent(GetMyAgent(), $SIEGE_GOLEMS_ENGAGE_RANGE) <= $SIEGE_GOLEMS_HOLD_MAX_FOES
EndFunc


;~ A knockdown stops every cast, so the march stalls just before Protective Spirit or Shield of Absorption is due and lets them land
Func SiegeGolemsProtectionDue()
	If Not $siege_golems_prot_active Then Return False
	If TimerDiff($siege_golems_ps_timer) >= $SIEGE_GOLEMS_PS_REFRESH_MS - $SIEGE_GOLEMS_PROTECTION_LEAD_MS Then Return True
	Return IsRecharged($SIEGE_GOLEMS_SHIELD_OF_ABSORPTION) And GetEnergy() >= 5
EndFunc


;~ Moving cancels a spell cast in Guild Wars, so the walk stops issuing Move while a choreo cast is running
Func SiegeGolemsWalkTo($x, $y)
	Local $me = GetMyAgent()
	Local $blockedCount = 0
	Local $protectionWait = TimerInit()
	While GetDistanceToPoint($me, $x, $y) > 120
		SiegeGolemsMaintainBuffs()
		If IsPlayerDead() Then Return $FAIL
		Local $holdStill = SiegeGolemsHoldStill()
		If $holdStill And Not $siege_golems_holding Then
			$siege_golems_holding = True
			SiegeGolemsLogWrite('hold_unstoppable', 'foes=' & CountFoesInRangeOfAgent($me, $SIEGE_GOLEMS_ENGAGE_RANGE))
		EndIf
		If Not $holdStill Then $siege_golems_holding = False
		If IsCasting(GetMyAgent()) Or GetIsKnocked(GetMyAgent()) Then
			Sleep(60)
		ElseIf $holdStill Then
			Sleep(60)
		ElseIf SiegeGolemsProtectionDue() And TimerDiff($protectionWait) < $SIEGE_GOLEMS_PROTECTION_WAIT_MS Then
			Sleep(60)
		Else
			$protectionWait = TimerInit()
			Move($x, $y)
			PingSleep(100)
			If Not IsPlayerMoving() Then
				$blockedCount += 1
				If $blockedCount > 6 Then
					MoveRadial($x, $y, $RANGE_AREA * 1.5)
					Sleep(600)
					$blockedCount = 0
				EndIf
			Else
				$blockedCount = 0
			EndIf
		EndIf
		$me = GetMyAgent()
	WEnd
	Return $SUCCESS
EndFunc


;~ Ice Imps are in reach long before the golems, so the shout is armed only for the last stretch of the run
Func SiegeGolemsFoesEngaged()
	Return CountFoesInRangeOfAgent(GetMyAgent(), $SIEGE_GOLEMS_ENGAGE_RANGE) > 0
EndFunc


Func SiegeGolemsCastPreparation()
	Info('Casting the preparations')
	$siege_golems_prot_active = True
	CancelAllHeroes()
	RandomSleep(250)

	Local $me = GetMyAgent()
	UseHeroSkill($siege_golems_morgahn_hero, $SIEGE_GOLEMS_MORGAHN_ENDURING_HARMONY, $me)
	RandomSleep(150)
	UseHeroSkill($siege_golems_morgahn_hero, $SIEGE_GOLEMS_MORGAHN_MAKE_HASTE, $me)
	RandomSleep(150)
	UseHeroSkill($siege_golems_ogden_hero, $SIEGE_GOLEMS_OGDEN_SPELL_BREAKER, $me)
	RandomSleep(500)

	UseSkillEx($SIEGE_GOLEMS_PROTECTIVE_SPIRIT, $me)
	UseSkillEx($SIEGE_GOLEMS_SHIELD_OF_ABSORPTION)
	$siege_golems_mantra_active = True
	$siege_golems_loot_timer = TimerInit()
	SiegeGolemsLogWrite('prep', 'heroes_cancelled=1')
EndFunc


Func SiegeGolemsMaintainBuffs()
	If IsPlayerDead() Then Return

	Local $me = GetMyAgent()
	If IsCasting($me) Then Return
	If GetIsKnocked($me) Then
		If Not $siege_golems_knocked Then
			$siege_golems_knocked = True
			SiegeGolemsLogWrite('knocked')
		EndIf
		Return
	EndIf
	$siege_golems_knocked = False
	If Not $siege_golems_fight_started And $siege_golems_aggro_check And SiegeGolemsFoesEngaged() Then
		$siege_golems_fight_started = True
		SiegeGolemsStartFightChoreo()
		Return
	EndIf
	If $siege_golems_prot_active Then
		;~ Shield of Absorption has the tighter cycle (11s up, 10s recharge), so it is refreshed before Protective Spirit
		If IsRecharged($SIEGE_GOLEMS_SHIELD_OF_ABSORPTION) And GetEnergy() >= 5 Then
			UseSkill($SIEGE_GOLEMS_SHIELD_OF_ABSORPTION)
			If SiegeGolemsCastStarted($SIEGE_GOLEMS_SHIELD_OF_ABSORPTION, 'soa') Then
				$siege_golems_soa_timer = TimerInit()
				SiegeGolemsLogWrite('cast_soa', '', $SIEGE_GOLEMS_SHIELD_OF_ABSORPTION)
			EndIf
			Return
		EndIf
		If (GetEffect($ID_PROTECTIVE_SPIRIT) == Null Or TimerDiff($siege_golems_ps_timer) >= $SIEGE_GOLEMS_PS_REFRESH_MS) _
			And IsRecharged($SIEGE_GOLEMS_PROTECTIVE_SPIRIT) And GetEnergy() >= $SIEGE_GOLEMS_PROTECTIVE_SPIRIT_ENERGY Then
			UseSkill($SIEGE_GOLEMS_PROTECTIVE_SPIRIT, $me)
			If SiegeGolemsCastStarted($SIEGE_GOLEMS_PROTECTIVE_SPIRIT, 'ps') Then
				$siege_golems_ps_timer = TimerInit()
				SiegeGolemsLogWrite('cast_ps', '', $SIEGE_GOLEMS_PROTECTIVE_SPIRIT)
			EndIf
			Return
		EndIf
	EndIf
	If GetEffect($ID_BLESSED_AURA) == Null And IsRecharged($SIEGE_GOLEMS_BLESSED_AURA) Then
		UseSkill($SIEGE_GOLEMS_BLESSED_AURA, $me)
		SiegeGolemsLogWrite('cast_blessed_aura', '', $SIEGE_GOLEMS_BLESSED_AURA)
		Return
	EndIf
	If GetEffect($ID_BALTHAZARS_SPIRIT) == Null And IsRecharged($SIEGE_GOLEMS_BALTHAZARS_SPIRIT) Then
		UseSkill($SIEGE_GOLEMS_BALTHAZARS_SPIRIT, $me)
		SiegeGolemsLogWrite('cast_balthazars_spirit', '', $SIEGE_GOLEMS_BALTHAZARS_SPIRIT)
		Return
	EndIf
	If $siege_golems_aggro_check Or $siege_golems_fight_started Then SiegeGolemsCastUnstoppableIfAggroed()
	SiegeGolemsCastMantra()
	If $siege_golems_spike_while_walking Or $siege_golems_fight_started Then SiegeGolemsCastSpike()
	If Not $siege_golems_looting And $siege_golems_prot_active And TimerDiff($siege_golems_loot_timer) >= $SIEGE_GOLEMS_LOOT_CHECK_MS Then
		$siege_golems_loot_timer = TimerInit()
		$siege_golems_looting = True
		SiegeGolemsLogWrite('loot_sweep')
		SiegeGolemsLootSweep()
		$siege_golems_looting = False
	EndIf
	If TimerDiff($siege_golems_status_timer) > $SIEGE_GOLEMS_STATUS_LOG_MS Then
		$siege_golems_status_timer = TimerInit()
		SiegeGolemsLogWrite('status', 'imps=' & (SiegeGolemsIceImpNear() ? 1 : 0))
	EndIf
EndFunc


;~ Only a Maelstrom forces Mantra, and every interrupt it swallows costs 7 energy, so the golems alone never justify it
;~ The memory API has no damage log, but a cast that leaves the skill recharged never started - in this map only an Ice Imp Maelstrom does that
Func SiegeGolemsCastStarted($skillSlot, $label)
	PingSleep($SIEGE_GOLEMS_CAST_VERIFY_MS)
	If IsCasting(GetMyAgent()) Then Return True
	If Not IsRecharged($skillSlot) Then Return True
	SiegeGolemsLogWrite('cast_blocked', 'skill=' & $label)
	$siege_golems_interrupt_timer = TimerInit()
	Return False
EndFunc


Func SiegeGolemsCastMantra()
	If Not $siege_golems_mantra_active Then Return
	If TimerDiff($siege_golems_mantra_timer) < $SIEGE_GOLEMS_MANTRA_REFRESH_MS Then Return
	If Not SiegeGolemsIceImpNear() And TimerDiff($siege_golems_interrupt_timer) > $SIEGE_GOLEMS_INTERRUPT_MEMORY_MS Then Return
	If Not IsRecharged($SIEGE_GOLEMS_MANTRA_OF_RESOLVE) Then Return
	If GetEnergy() < 5 Then Return
	UseSkillEx($SIEGE_GOLEMS_MANTRA_OF_RESOLVE)
	$siege_golems_mantra_timer = TimerInit()
	SiegeGolemsLogWrite('cast_mantra', '', $SIEGE_GOLEMS_MANTRA_OF_RESOLVE)
EndFunc


;~ Picks the drops up where they fall, so the march never has to be walked back for them
Func SiegeGolemsLootSweep()
	For $pass = 1 To $SIEGE_GOLEMS_LOOT_MAX_ITEMS
		Local $itemAgent = SiegeGolemsNearestLootItem($SIEGE_GOLEMS_LOOT_RANGE)
		If $itemAgent == Null Then Return
		Local $walkTimer = TimerInit()
		While GetDistance(GetMyAgent(), $itemAgent) > $RANGE_AREA And TimerDiff($walkTimer) < $SIEGE_GOLEMS_LOOT_WALK_MS
			If IsPlayerDead() Then Return
			SiegeGolemsMaintainBuffs()
			If Not IsCasting(GetMyAgent()) Then Move(DllStructGetData($itemAgent, 'X'), DllStructGetData($itemAgent, 'Y'))
			PingSleep(100)
		WEnd
		If IsPlayerDead() Then Return
		PickUpItem(GetItemByAgentID(DllStructGetData($itemAgent, 'ID')))
		PingSleep(400)
	Next
EndFunc


Func SiegeGolemsNearestLootItem($maxRange)
	Local $me = GetMyAgent()
	Local $nearest = Null
	Local $nearestDistance = $maxRange
	For $agent In GetAgentArray($ID_AGENT_TYPE_ITEM)
		If Not GetCanPickUp($agent) Then ContinueLoop
		Local $distance = GetDistance($me, $agent)
		If $distance > $nearestDistance Then ContinueLoop
		If Not DefaultShouldPickItem(GetItemByAgentID(DllStructGetData($agent, 'ID'))) Then ContinueLoop
		$nearest = $agent
		$nearestDistance = $distance
	Next
	Return $nearest
EndFunc


Func SiegeGolemsIceImpNear()
	Local $foes = GetFoesInRangeOfAgent(GetMyAgent(), $SIEGE_GOLEMS_ENGAGE_RANGE)
	For $foe In $foes
		If DllStructGetData($foe, 'ModelID') == $SIEGE_GOLEMS_MODELID_ICE_IMP Then Return True
	Next
	Return False
EndFunc


;~ Water Trident knocks the runner down even when standing, and a knockdown blocks the Shield of Absorption refresh
Func SiegeGolemsCastUnstoppableIfAggroed()
	If TimerDiff($siege_golems_iau_timer) < $SIEGE_GOLEMS_IAU_REFRESH_MS Then Return
	If Not IsRecharged($SIEGE_GOLEMS_I_AM_UNSTOPPABLE) Then Return
	If Not SiegeGolemsFoesEngaged() Then Return
	Info('Siege Golems in reach - casting I Am Unstoppable')
	UseSkillEx($SIEGE_GOLEMS_I_AM_UNSTOPPABLE)
	$siege_golems_iau_timer = TimerInit()
	SiegeGolemsLogWrite('cast_unstoppable', '', $SIEGE_GOLEMS_I_AM_UNSTOPPABLE)
EndFunc


Func SiegeGolemsFight()
	Info('Spiking the Siege Golems')
	If Not $siege_golems_fight_started Then
		$siege_golems_fight_started = True
		SiegeGolemsStartFightChoreo()
	EndIf

	Local $fightTimer = TimerInit()
	Local $foesCount = CountFoesInRangeOfAgent(GetMyAgent(), $RANGE_EARSHOT + 400)
	Info('Aggro check at the fight spot: ' & $foesCount & ' foes')
	SiegeGolemsLogWrite('fight_start', 'foes=' & $foesCount & ';imps=' & (SiegeGolemsIceImpNear() ? 1 : 0))
	While $foesCount > 0 And TimerDiff($fightTimer) < $SIEGE_GOLEMS_FIGHT_TIMEOUT_MS
		SiegeGolemsMaintainBuffs()
		SiegeGolemsApproachTarget()
		Sleep(250)
		If IsPlayerDead() Then
			SiegeGolemsLogWrite('death', 'foes=' & $foesCount)
			Return $FAIL
		EndIf
		$foesCount = CountFoesInRangeOfAgent(GetMyAgent(), $RANGE_EARSHOT + 400)
	WEnd

	If IsPlayerDead() Then Return $FAIL
	If $foesCount > 0 Then Warn('Siege Golems fight: timed out with ' & $foesCount & ' foes left')
	SiegeGolemsLogWrite('fight_end', 'foes=' & $foesCount)
	Info('Siege Golems cleared')
	$siege_golems_mantra_active = False
	RandomSleep($SIEGE_GOLEMS_FIGHT_SETTLE_MS)
	PickUpItems(SiegeGolemsMaintainBuffs)
	Return $SUCCESS
EndFunc


;~ The echo copy expires 20s after the original cast, so the mirror goes off 1s before that window closes. The whole circle is cast in one blocking burst, so the fresh Shield of Absorption cannot slip in between Arcane Echo and Shield of Judgment
Func SiegeGolemsCastSpike()
	If IsCasting(GetMyAgent()) Then Return
	If GetSkillbarSkillID($SIEGE_GOLEMS_ARCANE_ECHO) == $ID_SHIELD_OF_JUDGMENT Then
		If $siege_golems_soj_timer <> 0 And TimerDiff($siege_golems_soj_timer) < $SIEGE_GOLEMS_ECHO_DELAY_MS Then Return
		If Not IsRecharged($SIEGE_GOLEMS_ARCANE_ECHO) Then Return
		If GetEnergy() < $SIEGE_GOLEMS_SOJ_MIN_ENERGY Then Return
		SiegeGolemsCastShieldOfJudgment($SIEGE_GOLEMS_ARCANE_ECHO)
		Return
	EndIf

	If Not IsRecharged($SIEGE_GOLEMS_ARCANE_ECHO) Or Not IsRecharged($SIEGE_GOLEMS_SHIELD_OF_JUDGMENT) Then Return
	If GetNearestEnemyToAgent(GetMyAgent(), $RANGE_SPELLCAST) == Null Then Return
	;~ Protective Spirit and Shield of Absorption outrank the circle, so it never starts while the shield is still waiting for its refresh
	If IsRecharged($SIEGE_GOLEMS_SHIELD_OF_ABSORPTION) Then Return
	If TimerDiff($siege_golems_ps_timer) > $SIEGE_GOLEMS_SPIKE_PS_GUARD_MS Then Return
	If GetEnergy() < $SIEGE_GOLEMS_SPIKE_MIN_ENERGY + $SIEGE_GOLEMS_PROTECTIVE_SPIRIT_ENERGY Then Return
	UseSkillEx($SIEGE_GOLEMS_ARCANE_ECHO)
	SiegeGolemsLogWrite('cast_ae', '', $SIEGE_GOLEMS_ARCANE_ECHO)
	If GetEnergy() < $SIEGE_GOLEMS_SOJ_MIN_ENERGY Then Return
	SiegeGolemsCastShieldOfJudgment($SIEGE_GOLEMS_SHIELD_OF_JUDGMENT)
EndFunc


Func SiegeGolemsCastShieldOfJudgment($skillSlot)
	Local $foe = GetNearestEnemyToAgent(GetMyAgent(), $RANGE_SPELLCAST)
	If $foe == Null Then Return
	UseSkill($skillSlot, $foe)
	$siege_golems_soj_timer = TimerInit()
	SiegeGolemsLogWrite('cast_soj', 'dist=' & Round(GetDistance(GetMyAgent(), $foe)), $skillSlot)
EndFunc


Func SiegeGolemsApproachTarget()
	Local $me = GetMyAgent()
	If IsCasting($me) Then Return
	Local $foe = GetNearestEnemyToAgent($me, $RANGE_EARSHOT + 400)
	If $foe == Null Then Return
	If GetDistance($me, $foe) <= $RANGE_SPELLCAST Then Return
	Move(DllStructGetData($foe, 'X'), DllStructGetData($foe, 'Y'))
EndFunc


Func SiegeGolemsLogInit()
	$siege_golems_log_run = 0
	Local $path = @ScriptDir & '/logs/siege_golems_debug-' & @AutoItPID & '.csv'
	$siege_golems_log_handle = FileOpen($path, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8)
	$siege_golems_log_timer = TimerInit()
	Info('Siege Golems CSV: ' & $path)
	If $siege_golems_log_handle == -1 Then Return
	FileWriteLine($siege_golems_log_handle, 'time_ms;run;event;energy;hp;map_id;x;y;casting;ps_age;soa_age;mantra_age;foes;nearest_dist;nearest_model;skill;note')
EndFunc


;~ Every line is flushed so the CSV survives a death or a killed bot process
Func SiegeGolemsTimerAge($timer)
	If $timer == 0 Then Return -1
	Return Int(TimerDiff($timer))
EndFunc


Func SiegeGolemsLogWrite($eventName, $note = '', $skillSlot = -1)
	If $siege_golems_log_handle == -1 Then Return
	Local $me = GetMyAgent()
	Local $nearestDistance = -1
	Local $nearestModel = -1
	Local $foe = GetNearestEnemyToAgent($me, $SIEGE_GOLEMS_ENGAGE_RANGE)
	If $foe <> Null Then
		$nearestDistance = Round(GetDistance($me, $foe))
		$nearestModel = DllStructGetData($foe, 'ModelID')
	EndIf
	Local $safeNote = StringReplace(StringReplace($note, ';', ','), @CRLF, ' ')
	FileWriteLine($siege_golems_log_handle, Int(TimerDiff($siege_golems_log_timer)) & ';' & $siege_golems_log_run & ';' & $eventName & ';' _
		& Round(GetEnergy(), 1) & ';' & Round(DllStructGetData($me, 'HealthPercent'), 3) & ';' & GetMapID() & ';' _
		& DllStructGetData($me, 'X') & ';' & DllStructGetData($me, 'Y') & ';' & (IsCasting($me) ? 1 : 0) & ';' _
		& SiegeGolemsTimerAge($siege_golems_ps_timer) & ';' & SiegeGolemsTimerAge($siege_golems_soa_timer) & ';' _
		& SiegeGolemsTimerAge($siege_golems_mantra_timer) & ';' & CountFoesInRangeOfAgent($me, $SIEGE_GOLEMS_ENGAGE_RANGE) & ';' _
		& $nearestDistance & ';' & $nearestModel & ';' & $skillSlot & ';' & $safeNote)
	FileFlush($siege_golems_log_handle)
EndFunc
