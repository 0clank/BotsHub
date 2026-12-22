#CS ===========================================================================
; Copyright 2026 caustic-kronos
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
;
; Recommended builds of every bot, shown on the Builds tab (lib/BotsHub-Builds.au3).
; AddPlayerBuild(): one call per class the bot can be played with. AddHeroBuild(): one call per hero.
; Included by BotsHub.au3 after all the bots, whose template constants it uses.
#CE ===========================================================================

#include-once
#include 'BotsHub-Builds.au3'


;~ The seven heroes shared by several chest runs
Func AddChestRunHeroes($kahmu, $melonni, $mox, $tahlkora, $morgahn, $masterOfWhispers, $olias)
	AddHeroBuild('Kahmu', $kahmu)
	AddHeroBuild('Melonni', $melonni)
	AddHeroBuild('MOX', $mox)
	AddHeroBuild('Tahlkora', $tahlkora)
	AddHeroBuild('General Morgahn', $morgahn)
	AddHeroBuild('Master of Whispers', $masterOfWhispers)
	AddHeroBuild('Olias', $olias)
EndFunc


;~ Change the builds shown on the Builds tab to those of a farm
Func SetRecommendedBuilds($farm)
	ResetRecommendedBuilds()
	Switch $farm
		Case 'Asuran', 'Deldrimor', 'FoW', 'Kurzick Ferndale', 'Kurzick Drazach', 'Lightbringer & Sunspear', 'Lightbringer', 'LuxonMQ', 'LuxonSS', _
				'Elite Tome Warrior', 'Elite Tome Ranger', 'Elite Tome Monk', 'Elite Tome Necromancer', 'Elite Tome Mesmer', 'Elite Tome Elementalist', 'Elite Tome Assassin', 'Elite Tome Ritualist', 'Elite Tome Paragon', 'Elite Tome Dervish', _
				'Minotaurs', 'Nexus Challenge', 'Auto Vanquish', 'Auto Explore', 'Norn', 'Sunspear Armor', 'Tunnels Forsaken', 'Vanguard', _
				'Vanquisher', 'Vanquisher Prophecies', 'Vanquisher Factions', 'Vanquisher Nightfall', 'Vanquisher EotN', _
				'Cartographer', 'Cartographer Prophecies', 'Cartographer Factions', 'Cartographer Nightfall', 'Cartographer EotN', 'Cartographer + Vanquish', 'Cartographer + Vanquish Prophecies', 'Cartographer + Vanquish Factions', 'Cartographer + Vanquish Nightfall', 'Cartographer + Vanquish EotN'
			AddGeneralBuilds()
		Case 'Am Fah 600 Spirit Bond'
			AddPlayerBuild($AMFAH600_SB_SKILLBAR)
			AddHeroBuild('General Morgahn', $AMFAH600_MORGAHN_TEMPLATE)
		Case 'Barbarous Shore'
			AddPlayerBuild($BARBAROUS_SHORE_CHESTRUNNER_SKILLBAR)
			AddChestRunHeroes($BARBAROUS_SHORE_KAHMU_TEMPLATE, $BARBAROUS_SHORE_MELONNI_TEMPLATE, $BARBAROUS_SHORE_MOX_TEMPLATE, $BARBAROUS_SHORE_TAHLKORA_TEMPLATE, _
				$BARBAROUS_SHORE_MORGAHN_TEMPLATE, $BARBAROUS_SHORE_MOW_TEMPLATE, $BARBAROUS_SHORE_OLIAS_TEMPLATE)
		Case 'Barbarous Shore Full'
			AddPlayerBuild($BARBAROUS_SHORE_FULL_CHESTRUNNER_SKILLBAR)
			AddChestRunHeroes($BARBAROUS_SHORE_FULL_KAHMU_TEMPLATE, $BARBAROUS_SHORE_FULL_MELONNI_TEMPLATE, $BARBAROUS_SHORE_FULL_MOX_TEMPLATE, $BARBAROUS_SHORE_FULL_TAHLKORA_TEMPLATE, _
				$BARBAROUS_SHORE_FULL_MORGAHN_TEMPLATE, $BARBAROUS_SHORE_FULL_MOW_TEMPLATE, $BARBAROUS_SHORE_FULL_OLIAS_TEMPLATE)
		Case 'Boreal'
			AddPlayerBuild($BOREAL_WARRIOR_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_RANGER_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_MONK_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_NECROMANCER_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_MESMER_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_ELEMENTALIST_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_ASSASSIN_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_RITUALIST_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_PARAGON_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($BOREAL_DERVISH_CHEST_RUNNER_SKILLBAR)
			AddHeroBuild('Kahmu', $BOREAL_HERO_KAHMU_TEMPLATE)
			AddHeroBuild('Melonni', $BOREAL_HERO_MELONNI_TEMPLATE)
			AddHeroBuild('General Morgahn', $BOREAL_HERO_MORGAHN_TEMPLATE)
		Case 'Brightclaw'
			AddPlayerBuild($BRIGHTCLAW_PLAYER_SKILLBAR)
			AddHeroBuild('General Morgahn', $BRIGHTCLAW_HERO_SKILLBAR)
		Case 'Bukdek Byway'
			AddPlayerBuild($BUKDEK_CHESTRUNNER_SKILLBAR)
			AddHeroBuild('Margrid the Sly', $BUKDEK_MARGRID_TEMPLATE)
			AddHeroBuild('General Morgahn', $BUKDEK_MORGAHN_TEMPLATE)
			AddHeroBuild('Koss', $BUKDEK_KOSS_TEMPLATE)
			AddHeroBuild('MOX', $BUKDEK_MOX_TEMPLATE)
			AddHeroBuild('Melonni', $BUKDEK_MOX_TEMPLATE)
			AddHeroBuild('Kahmu', $BUKDEK_MOX_TEMPLATE)
			AddHeroBuild('Jora', $BUKDEK_JORA_TEMPLATE)
		Case 'CoF'
			AddPlayerBuild($D_COF_SKILLBAR)
			AddPlayerBuild($COF_SIN_PLAYER_SKILLBAR)
		Case 'Corsairs'
			AddPlayerBuild($RA_CORSAIRS_FARMER_SKILLBAR)
			AddHeroBuild('Dunkoro', $MOP_CORSAIRS_HERO_SKILLBAR)
			AddHeroBuild('Melonni', $DR_CORSAIRS_HERO_SKILLBAR)
		Case 'Dragon Moss'
			AddPlayerBuild($RA_DRAGON_MOSS_FARMER_SKILLBAR)
			AddHeroBuild('Pyre Fierceshot', $DM_RANGER_HERO_SKILLBAR)
		Case 'Drake Flesh'
			AddPlayerBuild($DRAKE_FLESH_FARMER_SKILLBAR)
			AddHeroBuild('Koss', $DRAKE_FLESH_KOSS_SKILLBAR)
		Case 'Feathers'
			AddPlayerBuild($DA_FEATHERS_FARMER_SKILLBAR)
		Case 'Feathers Sin'
			AddPlayerBuild($FEATHERS_SIN_DERV_SKILLBAR)
		Case 'Feathers Sin Fast'
			AddPlayerBuild($FEATHERS_SIN_FAST_SKILLBAR)
		Case 'Focus Hanaku'
			AddPlayerBuild($HANAKU_PLAYER_SKILLBAR)
			AddHeroBuild('General Morgahn', $HANAKU_HERO_MORGAHN_SKILLBAR)
			AddHeroBuild('Master of Whispers', $HANAKU_HERO_MOW_SKILLBAR)
			AddHeroBuild('Olias', $HANAKU_HERO_OLIAS_SKILLBAR)
			AddHeroBuild('Livia', $HANAKU_HERO_LIVIA_SKILLBAR)
			AddHeroBuild('Norgu', $HANAKU_HERO_NORGU_SKILLBAR)
			AddHeroBuild('Razah', $HANAKU_HERO_RAZAH_SKILLBAR)
			AddHeroBuild('Gwen', $HANAKU_HERO_GWEN_SKILLBAR)
		Case 'FoW Tower of Courage'
			AddPlayerBuild($RA_FOW_TOC_FARMER_SKILLBAR)
			AddHeroBuild('Ogden', $FOW_TOC_M_HERO_SKILLBAR)
			AddHeroBuild('General Morgahn', $FOW_TOC_P_HERO_SKILLBAR)
		Case 'Froggy', 'Froggy no builds'
			AddPlayerBuild($FROGGY_ELEMENTALIST_SKILLBAR)
			AddPlayerBuild($FROGGY_ASSASSIN_SKILLBAR)
			AddHeroBuild($FROGGY_ELEMENTALIST_SLOT1_HERO_NAME, $FROGGY_ELEMENTALIST_SLOT1_HERO_TEMPLATE, 0)
			AddHeroBuild($FROGGY_ELEMENTALIST_SLOT2_HERO_NAME, $FROGGY_ELEMENTALIST_SLOT2_HERO_TEMPLATE, 0)
			AddHeroBuild($FROGGY_ELEMENTALIST_SLOT3_HERO_NAME, $FROGGY_ELEMENTALIST_SLOT3_HERO_TEMPLATE, 0)
			AddHeroBuild($FROGGY_ELEMENTALIST_SLOT4_HERO_NAME, $FROGGY_ELEMENTALIST_SLOT4_HERO_TEMPLATE, 0)
			AddHeroBuild($FROGGY_ELEMENTALIST_SLOT5_HERO_NAME, $FROGGY_ELEMENTALIST_SLOT5_HERO_TEMPLATE, 0)
			AddHeroBuild($FROGGY_ELEMENTALIST_SLOT6_HERO_NAME, $FROGGY_ELEMENTALIST_SLOT6_HERO_TEMPLATE, 0)
			AddHeroBuild($FROGGY_ELEMENTALIST_SLOT7_HERO_NAME, $FROGGY_ELEMENTALIST_SLOT7_HERO_TEMPLATE, 0)
			AddHeroBuild('Master of Whispers', $FROGGY_ASSASSIN_HERO_MOW_TEMPLATE, 1)
			AddHeroBuild('Olias', $FROGGY_ASSASSIN_HERO_OLIAS_TEMPLATE, 1)
			AddHeroBuild('Livia', $FROGGY_ASSASSIN_HERO_LIVIA_TEMPLATE, 1)
			AddHeroBuild('Mercenary Hero', $FROGGY_ASSASSIN_HERO_MERCENARY_TEMPLATE, 1)
			AddHeroBuild('Mercenary Hero', $FROGGY_ASSASSIN_HERO_MERCENARY1_TEMPLATE, 1)
			AddHeroBuild('Razah', $FROGGY_ASSASSIN_HERO_RAZAH_TEMPLATE, 1)
			AddHeroBuild('Norgu', $FROGGY_ASSASSIN_HERO_NORGU_TEMPLATE, 1)
		Case 'Gemstones', 'Gemstones no builds', 'Gemstones HM', 'Gemstones HM Grail', 'Gemstones HM Armor', 'Gemstones HM Essence', _
				'Gemstones HM Grail nb', 'Gemstones HM Armor nb', 'Gemstones HM Essence nb'
			AddPlayerBuild($GEMSTONES_PLAYER_SKILLBAR)
			AddHeroBuild('Razah', $GEMSTONES_HERO_RAZAH_TEMPLATE)
			AddHeroBuild('Gwen', $GEMSTONES_HERO_GWEN_TEMPLATE)
			AddHeroBuild('Xandra', $GEMSTONES_HERO_XANDRA_TEMPLATE)
			AddHeroBuild('Master of Whispers', $GEMSTONES_HERO_MOW_TEMPLATE)
			AddHeroBuild('Dunkoro', $GEMSTONES_HERO_DUNKORO_TEMPLATE)
			AddHeroBuild('Olias', $GEMSTONES_HERO_OLIAS_TEMPLATE)
			AddHeroBuild('Norgu', $GEMSTONES_HERO_NORGU_TEMPLATE)
		Case 'Gemstone Margonite'
			AddPlayerBuild($AME_MARGONITE_SKILLBAR)
			AddPlayerBuild($MEA_MARGONITE_SKILLBAR)
			AddPlayerBuild($EME_MARGONITE_SKILLBAR)
			AddPlayerBuild($RA_MARGONITE_SKILLBAR)
			AddHeroBuild('Tahlkora', $MARGONITE_MONK_HERO_SKILLBAR)
		Case 'Gemstone Stygian'
			AddPlayerBuild($AME_STYGIAN_SKILLBAR)
			AddPlayerBuild($MEA_STYGIAN_SKILLBAR)
			AddPlayerBuild($RN_STYGIAN_SKILLBAR)
			AddHeroBuild('Acolyte Jin', $STYGIAN_RANGER_HERO_SKILLBAR)
		Case 'Gemstone Torment'
			AddPlayerBuild($EA_TORMENT_SKILLBAR)
		Case 'Glint Challenge'
			AddPlayerBuild($GLINT_MESMER_SKILLBAR_OPTIONAL)
			AddHeroBuild('Xandra', $GLINT_RITU_SOUL_TWISTER_HERO_SKILLBAR)
			AddHeroBuild('Master of Whispers', $GLINT_NECRO_FLESH_GOLEM_HERO_SKILLBAR)
			AddHeroBuild('Olias', $GLINT_NECRO_HEXER_HERO_SKILLBAR)
			AddHeroBuild('Livia', $GLINT_NECRO_BIP_HERO_SKILLBAR)
			AddHeroBuild('Gwen', $GLINT_MESMER_PANIC_HERO_SKILLBAR)
			AddHeroBuild('Norgu', $GLINT_MESMER_INEPTITUDE_HERO_SKILLBAR)
			AddHeroBuild('Razah', $GLINT_MESMER_INEPTITUDE_HERO_SKILLBAR)
		Case 'Jade Brotherhood'
			AddPlayerBuild($JB_SKILLBAR)
			AddHeroBuild('General Morgahn', $JB_HERO_SKILLBAR)
		Case 'Kappa'
			AddPlayerBuild($RA_KAPPA_FARMER_SKILLBAR)
			AddHeroBuild('General Morgahn', $KAPPA_P1_HERO_SKILLBAR)
			AddHeroBuild('Hayda', $KAPPA_P2_HERO_SKILLBAR)
			AddHeroBuild('Olias', $KAPPA_BIP_HERO_SKILLBAR)
			AddHeroBuild('Melonni', $KAPPA_DERVISH_HERO_SKILLBAR)
			AddHeroBuild('MOX', $KAPPA_DERVISH_HERO_SKILLBAR)
			AddHeroBuild('Kahmu', $KAPPA_DERVISH_HERO_SKILLBAR)
			AddHeroBuild('Pyre Fierceshot', $KAPPA_RANGER_HERO_SKILLBAR)
		Case 'Kilroy'
			AddPlayerBuild($KILROY_SKILLBAR)
		Case 'Kournans'
			AddPlayerBuild($ELA_KOURNANS_FARMER_SKILLBAR)
			AddHeroBuild('Margrid the Sly', $R_KOURNANS_HERO_SKILLBAR)
			AddHeroBuild('Xandra', $RT_KOURNANS_HERO_SKILLBAR)
			AddHeroBuild('General Morgahn', $P_KOURNANS_HERO_SKILLBAR)
		Case 'Mantids'
			AddPlayerBuild($RA_MANTIDS_FARMER_SKILLBAR)
			AddHeroBuild('General Morgahn', $MANTIDS_HERO_SKILLBAR)
		Case 'Ministerial Commendations'
			AddPlayerBuild($DW_COMMENDATIONS_FARMER_SKILLBAR)
		Case 'Ministerial Com. Sin', 'Ministerial Com. Sin no builds'
			AddPlayerBuild($A_COMMENDATIONS_SIN_FARMER_SKILLBAR)
			AddHeroBuild('Norgu', $COMMENDATIONS_SIN_HERO_NORGU_TEMPLATE)
			AddHeroBuild('Razah', $COMMENDATIONS_SIN_HERO_RAZAH_TEMPLATE)
			AddHeroBuild('Gwen', $COMMENDATIONS_SIN_HERO_GWEN_TEMPLATE)
			AddHeroBuild('Zhed Shadowhoof', $COMMENDATIONS_SIN_HERO_ZHED_TEMPLATE)
			AddHeroBuild('Ogden', $COMMENDATIONS_SIN_HERO_OGDEN_TEMPLATE)
			AddHeroBuild('Olias', $COMMENDATIONS_SIN_HERO_OLIAS_TEMPLATE)
			AddHeroBuild('Xandra', $COMMENDATIONS_SIN_HERO_XANDRA_TEMPLATE)
		Case 'Missing Daughter'
			AddPlayerBuild($MD_PLAYER_SKILLBAR)
			AddHeroBuild('Pyre Fierceshot', $MD_PYRE_SKILLBAR)
			AddHeroBuild('Xandra', $MD_XANDRA_SKILLBAR)
			AddHeroBuild('General Morgahn', $MD_MORGAHN_SKILLBAR)
		Case 'NF Q8 Chest Run'
			AddPlayerBuild($NFQ8_CHESTRUNNER_SKILLBAR)
		Case 'Outcast Halcyon'
			AddPlayerBuild($OUTCAST_HALCYON_SKILLBAR)
		Case 'Pongmei'
			AddPlayerBuild($PONGMEI_CHESTRUNNER_SKILLBAR)
		Case 'Pongmei Sin'
			AddPlayerBuild($PONGMEI_SIN_CHESTRUNNER_SKILLBAR)
			AddChestRunHeroes($PONGMEI_SIN_KAHMU_TEMPLATE, $PONGMEI_SIN_MELONNI_TEMPLATE, $PONGMEI_SIN_MOX_TEMPLATE, $PONGMEI_SIN_TAHLKORA_TEMPLATE, _
				$PONGMEI_SIN_MORGAHN_TEMPLATE, $PONGMEI_SIN_MOW_TEMPLATE, $PONGMEI_SIN_OLIAS_TEMPLATE)
		Case 'Raptors'
			AddPlayerBuild($WN_RAPTORS_FARMER_SKILLBAR)
			; $DN_RAPTORS_FARMER_SKILLBAR is left out: the bot does not work with a dervish, and that code is a warrior template
			AddHeroBuild('General Morgahn', $P_RUNNER_HERO_SKILLBAR)
		Case 'Rhea''s Crater'
			AddPlayerBuild($OUTCAST_RHEAS_CRATER_SKILLBAR)
			AddHeroBuild('Ogden', $OUTCAST_RHEAS_HERO_OGDEN_TEMPLATE)
			AddHeroBuild('Tahlkora', $OUTCAST_RHEAS_HERO_TAHLKORA_TEMPLATE)
			AddHeroBuild('General Morgahn', $OUTCAST_RHEAS_HERO_MORGAHN_TEMPLATE)
			AddHeroBuild('Zhed Shadowhoof', $OUTCAST_RHEAS_HERO_ZHED_TEMPLATE)
			AddHeroBuild('Vekk', $OUTCAST_RHEAS_HERO_VEKK_TEMPLATE)
			AddHeroBuild('Xandra', $OUTCAST_RHEAS_HERO_XANDRA_TEMPLATE)
			AddHeroBuild('Dunkoro', $OUTCAST_RHEAS_HERO_DUNKORO_TEMPLATE)
		Case 'Siege Golems'
			AddPlayerBuild($SIEGE_GOLEMS_PLAYER_SKILLBAR)
			AddHeroBuild('Ogden', $SIEGE_GOLEMS_OGDEN_SKILLBAR)
			AddHeroBuild('General Morgahn', $SIEGE_GOLEMS_MORGAHN_SKILLBAR)
		Case 'Skale Fins'
			AddPlayerBuild($SKALE_FINS_FARMER_SKILLBAR)
		Case 'Skrees'
			AddPlayerBuild($SKREES_FARMER_SKILLBAR)
			AddHeroBuild('Pyre Fierceshot', $SKREES_RANGER_HERO_SKILLBAR)
			AddHeroBuild('General Morgahn', $SKREES_PARAGON_HERO_SKILLBAR)
		Case 'SoO', 'SoO Celerity', 'SoO Celerity + Armor', 'SoO Celerity last level', 'SoO Celerity + Armor no builds', 'SoO Celerity no builds', _
				'SoO no builds', 'SoO no builds Celerity last level'
			AddPlayerBuild($SOO_PLAYER_SKILLBAR)
			AddPlayerBuild('')
			AddHeroBuild($SOO_SLOT1_HERO_NAME, $SOO_SLOT1_HERO_TEMPLATE)
			AddHeroBuild($SOO_SLOT2_HERO_NAME, $SOO_SLOT2_HERO_TEMPLATE)
			AddHeroBuild($SOO_SLOT3_HERO_NAME, $SOO_SLOT3_HERO_TEMPLATE)
			AddHeroBuild($SOO_SLOT4_HERO_NAME, $SOO_SLOT4_HERO_TEMPLATE)
			AddHeroBuild($SOO_SLOT5_HERO_NAME, $SOO_SLOT5_HERO_TEMPLATE)
			AddHeroBuild($SOO_SLOT6_HERO_NAME, $SOO_SLOT6_HERO_TEMPLATE)
			AddHeroBuild($SOO_SLOT7_HERO_NAME, $SOO_SLOT7_HERO_TEMPLATE)
		Case 'Spirit Slaves'
			AddPlayerBuild($SPIRIT_SLAVES_RITUALIST_SKILLBAR)
		Case 'Spirit Slaves Sin'
			AddPlayerBuild($SSS_SIN_SKILLBAR)
		Case 'Tasca'
			AddPlayerBuild($TASCA_DERVISH_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($TASCA_ASSASSIN_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($TASCA_MESMER_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($TASCA_ELEMENTALIST_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($TASCA_MONK_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($TASCA_NECROMANCER_CHESTRUNNER_SKILLBAR)
			AddPlayerBuild($TASCA_RITUALIST_CHESTRUNNER_SKILLBAR)
			AddChestRunHeroes($TASCA_HERO_KAHMU_TEMPLATE, $TASCA_HERO_MELONNI_TEMPLATE, $TASCA_HERO_MOX_TEMPLATE, $TASCA_HERO_TAHLKORA_TEMPLATE, _
				$TASCA_HERO_MORGAHN_TEMPLATE, $TASCA_HERO_MOW_TEMPLATE, $TASCA_HERO_OLIAS_TEMPLATE)
		Case 'Tunnels Forsaken Custom'
			AddPlayerBuild($TFC_PLAYER_SKILLBAR)
			AddHeroBuild('Gwen', $TFC_HERO_GWEN_TEMPLATE)
			AddHeroBuild('Olias', $TFC_HERO_OLIAS_TEMPLATE)
			AddHeroBuild('Xandra', $TFC_HERO_XANDRA_TEMPLATE)
		Case 'Underworld'
			AddPlayerBuild($RTA_UNDERWORLD_FARMER_SKILLBAR)
			AddPlayerBuild($ART_UNDERWORLD_FARMER_SKILLBAR)
			AddGeneralBuilds()
		Case 'Underworld Plains Trainer'
			AddPlayerBuild($UWPT_PLAYER_SKILLBAR)
		Case 'UnderworldPantheon'
			AddPlayerBuild($UW_PANTHEON_A_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_E_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_D_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_ME_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_MO_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_N_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_P_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_RA_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_RT_SKILLBAR)
			AddPlayerBuild($UW_PANTHEON_W_SKILLBAR)
		Case 'UW Chamber Traps'
			AddPlayerBuild($UWCT_SKILLBAR)
		Case 'Vaettirs'
			AddPlayerBuild($AME_VAETTIRS_FARMER_SKILLBAR)
			AddPlayerBuild($MEA_VAETTIRS_FARMER_SKILLBAR)
			AddPlayerBuild($MOA_VAETTIRS_FARMER_SKILLBAR)
			AddPlayerBuild($EME_VAETTIRS_FARMER_SKILLBAR)
		Case 'Vanquish Blacktide Lahtenda'
			AddPlayerBuild($VANQBT_PLAYER_SKILLBAR)
			AddHeroBuild('Xandra', $VANQBT_XANDRA_SKILLBAR)
			AddHeroBuild('Olias', $VANQBT_OLIAS_SKILLBAR)
		Case 'Vanquish Jokanur Zehlon'
			AddPlayerBuild($VANQ_PLAYER_SKILLBAR)
			AddHeroBuild('Gwen', $VANQ_GWEN_SKILLBAR)
			AddHeroBuild('Norgu', $VANQ_NORGU_SKILLBAR)
			AddHeroBuild('Zhed Shadowhoof', $VANQ_ZHED_SKILLBAR)
		Case 'Varajar Berserkers'
			AddPlayerBuild($VARAJAR_BERSERKERS_SKILLBAR)
			AddHeroBuild('Margrid the Sly', $VARAJAR_MARGRID_SKILLBAR)
			AddHeroBuild('General Morgahn', $VARAJAR_MORGAHN_SKILLBAR)
			AddHeroBuild('Koss', $VARAJAR_KOSS_SKILLBAR)
			AddHeroBuild('MOX', $VARAJAR_MOX_SKILLBAR)
			AddHeroBuild('Melonni', $VARAJAR_MOX_SKILLBAR)
			AddHeroBuild('Kahmu', $VARAJAR_MOX_SKILLBAR)
			AddHeroBuild('Jora', $VARAJAR_JORA_SKILLBAR)
		Case 'Voltaic', 'Voltaic no builds', 'Voltaic no builds Armor', 'Voltaic no builds Celerity', 'Voltaic no builds Grail'
			AddPlayerBuild('')
			AddHeroBuild($VOLTAIC_SLOT1_HERO_NAME, $VOLTAIC_SLOT1_HERO_TEMPLATE)
			AddHeroBuild($VOLTAIC_SLOT2_HERO_NAME, $VOLTAIC_SLOT2_HERO_TEMPLATE)
			AddHeroBuild($VOLTAIC_SLOT3_HERO_NAME, $VOLTAIC_SLOT3_HERO_TEMPLATE)
			AddHeroBuild($VOLTAIC_SLOT4_HERO_NAME, $VOLTAIC_SLOT4_HERO_TEMPLATE)
			AddHeroBuild($VOLTAIC_SLOT5_HERO_NAME, $VOLTAIC_SLOT5_HERO_TEMPLATE)
			AddHeroBuild($VOLTAIC_SLOT6_HERO_NAME, $VOLTAIC_SLOT6_HERO_TEMPLATE)
			AddHeroBuild($VOLTAIC_SLOT7_HERO_NAME, $VOLTAIC_SLOT7_HERO_TEMPLATE)
		Case 'VSF Perma Tank'
			AddPlayerBuild($VSF_PERMA_TANK_SKILLBAR)
			AddHeroBuild('Norgu', $VSF_HERO_NORGU_TEMPLATE)
			AddHeroBuild('Gwen', $VSF_HERO_GWEN_TEMPLATE)
			AddHeroBuild('Razah', $VSF_HERO_RAZAH_TEMPLATE)
			AddHeroBuild('Xandra', $VSF_HERO_XANDRA_TEMPLATE)
			AddHeroBuild('Master of Whispers', $VSF_HERO_MOW_TEMPLATE)
			AddHeroBuild('Livia', $VSF_HERO_LIVIA_TEMPLATE)
			AddHeroBuild('Olias', $VSF_HERO_OLIAS_TEMPLATE)
		Case 'Wajjun Bazaar'
			AddPlayerBuild($WAJJUN_BAZAR_SKILLBAR)
		Case 'Warden Farm'
			AddPlayerBuild($WARDEN_PLAYER_SKILLBAR)
			AddHeroBuild('General Morgahn', $WARDEN_MORGAHN_SKILLBAR)
		Case 'Wingstorm'
			AddPlayerBuild($WINGSTORM_PLAYER_SKILLBAR)
			AddHeroBuild('General Morgahn', $WINGSTORM_HERO_MORGAHN_SKILLBAR)
			AddHeroBuild('Master of Whispers', $WINGSTORM_HERO_MOW_SKILLBAR)
			AddHeroBuild('Olias', $WINGSTORM_HERO_OLIAS_SKILLBAR)
			AddHeroBuild('Dunkoro', $WINGSTORM_HERO_DUNKORO_SKILLBAR)
			AddHeroBuild('Norgu', $WINGSTORM_HERO_NORGU_SKILLBAR)
			AddHeroBuild('Razah', $WINGSTORM_HERO_RAZAH_SKILLBAR)
			AddHeroBuild('Gwen', $WINGSTORM_HERO_GWEN_SKILLBAR)
		Case 'Zodiac'
			AddPlayerBuild($RA_ZODIAC_FARMER_SKILLBAR)
			AddHeroBuild('General Morgahn', $ZODIAC_HERO_SKILLBAR)
	EndSwitch
	RefreshBuildsPage()
EndFunc
