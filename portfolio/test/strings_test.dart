import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/dungeon_engine.dart' show Boon, HeroClass;
import 'package:portfolio/game/game_state.dart';
import 'package:portfolio/i18n/app_language.dart';
import 'package:portfolio/i18n/strings.dart';
import 'package:portfolio/theme/palette.dart';

/// Every single translated string, read the same way the pages read it.
Map<String, String> _all(Strings s) => {
  'openNavigation': s.openNavigation,
  'switchToLightMode': s.switchToLightMode,
  'switchToDarkMode': s.switchToDarkMode,
  'achievementsTooltip': s.achievementsTooltip,
  'coinsLabel': s.coinsLabel(300),
  'titleKicker': s.titleKicker,
  'heroGreeting': s.heroGreeting,
  'heroTagline': s.heroTagline,
  'introPlay': s.introPlay,
  'introHint': s.introHint,
  'contactMe': s.contactMe,
  'navProjects': s.navProjects,
  'galleryTitle': s.galleryTitle,
  'gallerySub': s.gallerySub,
  'playMiniGame': s.playMiniGame,
  'playerEyebrow': s.playerEyebrow,
  'playerClass': s.playerClass,
  'homeBase': s.homeBase,
  'openToInternships': s.openToInternships,
  'aboutBio': s.aboutBio,
  'statWeb': s.statWeb,
  'statMobile': s.statMobile,
  'statAi': s.statAi,
  'statCraft': s.statCraft,
  'inventoryLabel': s.inventoryLabel,
  'questLog': s.questLog,
  'questCleared': s.questCleared,
  'questActive': s.questActive,
  'questNext': s.questNext,
  'questLocked': s.questLocked,
  'pathBeforeTitle': s.pathBeforeTitle,
  'pathBeforeBody': s.pathBeforeBody,
  'pathNowTitle': s.pathNowTitle,
  'pathNowBody': s.pathNowBody,
  'pathNextTitle': s.pathNextTitle,
  'pathNextBody': s.pathNextBody,
  'pathAfterTitle': s.pathAfterTitle,
  'pathAfterBody': s.pathAfterBody,
  'skipGame': s.skipGame,
  'navDungeon': s.navDungeon,
  'dungeonLabel': s.dungeonLabel,
  'dungeonControls': s.dungeonControls,
  'dungeonClickToPlay': s.dungeonClickToPlay,
  'dungeonSkip': s.dungeonSkip,
  for (final k in ['hall', 'shrine', 'undercroft', 'corridor'])
    'roomName.$k': s.roomName(k),
  'dungeonBugs': s.dungeonBugs(2, 5),
  'dungeonCoins': s.dungeonCoins(3, 12),
  'dungeonPortals': s.dungeonPortals(1, 4),
  'dungeonRealms': s.dungeonRealms(1, 4),
  for (var i = 0; i < 3; i++) 'chamberKicker.$i': s.chamberKicker(i, 3),
  for (final w in World.values) ...{
    'bossName.${w.name}': s.bossName(w),
    'chamberTitle.${w.name}': s.chamberTitle(2, 3, w),
  },
  'chamberTitle.0': s.chamberTitle(0, 3, World.synapse),
  'chamberTitle.1': s.chamberTitle(1, 3, World.synapse),
  'chamberCleared': s.chamberCleared,
  'realmClearedTitle': s.realmClearedTitle,
  'realmClearedHint': s.realmClearedHint,
  'viewProject': s.viewProject,
  'enemiesLeft': s.enemiesLeft(3),
  'enemiesLeft1': s.enemiesLeft(1),
  'chambersDone': s.chambersDone(1, 3),
  'statTime': s.statTime,
  'statDefeated': s.statDefeated,
  'statHits': s.statHits,
  'dungeonSealed': s.dungeonSealed(World.synapse),
  'dungeonUnlocked': s.dungeonUnlocked,
  'dungeonFell': s.dungeonFell,
  'dungeonFellHint': s.dungeonFellHint,
  'abilityBlade': s.abilityBlade,
  'abilityDash': s.abilityDash,
  'abilityBash': s.abilityBash,
  'abilityNova': s.abilityNova,
  'comboStreak': s.comboStreak(3),
  for (final c in HeroClass.values) ...{
    'heroClassName_${c.name}': s.heroClassName(c),
    'primaryAbility_${c.name}': s.primaryAbility(c),
    'secondaryAbility_${c.name}': s.secondaryAbility(c),
    'dashAbility_${c.name}': s.dashAbility(c),
    'ultAbility_${c.name}': s.ultAbility(c),
  },
  'pausedTitle': s.pausedTitle,
  'pauseResume': s.pauseResume,
  'pauseLeave': s.pauseLeave,
  'pauseSkip': s.pauseSkip,
  'desktopOnlyTitle': s.desktopOnlyTitle,
  'desktopOnlyBody': s.desktopOnlyBody,
  'dungeonEnter': s.dungeonEnter,
  'dungeonTalk': s.dungeonTalk,
  'dungeonOpen': s.dungeonOpen,
  'dungeonSaveAction': s.dungeonSaveAction,
  'dungeonNext': s.dungeonNext,
  'dungeonCloseDialog': s.dungeonCloseDialog,
  'crystalName': s.crystalName,
  'crystalKind': s.crystalKind,
  'chestName': s.chestName,
  'chestKind': s.chestKind,
  'chestFound': s.chestFound,
  'sageName': s.sageName,
  'sageKind': s.sageKind,
  for (final (i, line) in s.sageLines.indexed) 'sageLines.$i': line,
  'worldNumber': s.worldNumber(2),
  for (final w in World.values) ...{
    'worldKind.$w': s.worldKind(w),
    'worldBlurb.$w': s.worldBlurb(w),
    'relicName.$w': s.relicName(w),
    'relicFlavour.$w': s.relicFlavour(w),
  },
  'uniqueDrop': s.uniqueDrop,
  'boonTitle': s.boonTitle,
  'boonHint': s.boonHint,
  'boonRank': s.boonRank(2),
  for (final b in Boon.values) ...{
    'boonName.$b': s.boonName(b),
    'boonText.$b': s.boonText(b),
  },
  'lootLabel': s.lootLabel,
  'backToDungeon': s.backToDungeon,
  'synTitle': s.synTitle,
  'synSub': s.synSub,
  'synGameTitle': s.synGameTitle,
  'synGameHint': s.synGameHint,
  'synConflict': s.synConflict('Léa'),
  'synNoLead': s.synNoLead,
  'synOk': s.synOk,
  'synUnassigned': s.synUnassigned,
  'synWarnings': s.synWarnings(2),
  'synReady': s.synReady,
  'synLeadLabel': s.synLeadLabel,
  'synVisit': s.synVisit,
  'synShot': s.synShot,
  'scHeadline': s.scHeadline,
  'scSubhead': s.scSubhead,
  'scGameTitle': s.scGameTitle,
  'scGameHint': s.scGameHint,
  'scSeen': s.scSeen(3),
  'scAiNote': s.scAiNote,
  'scPrevious': s.scPrevious,
  'scNext': s.scNext,
  'scEraButton': s.scEraButton(1),
  'scLegendLabel': s.scLegendLabel,
  'scLabelEstablished': s.scLabelEstablished,
  'scLabelDebated': s.scLabelDebated,
  'scLabelNotSupported': s.scLabelNotSupported,
  'scVisit': s.scVisit,
  'acTitle': s.acTitle,
  'acSub': s.acSub,
  'acGameTitle': s.acGameTitle,
  'acGameHint': s.acGameHint,
  'acStart': s.acStart,
  'synDay': s.synDay(1, 3),
  'synNextDay': s.synNextDay,
  'synReplay': s.synReplay,
  'synTaps': s.synTaps,
  'scExplore': s.scExplore,
  'scOrder': s.scOrder,
  'scOrderHint': s.scOrderHint,
  'scOrderWrong': s.scOrderWrong,
  'scOrderWon': s.scOrderWon(1),
  'scOrderWon0': s.scOrderWon(0),
  'scShuffle': s.scShuffle,
  'acGas': s.acGas,
  'acAgain': s.acAgain,
  'acArrived': s.acArrived,
  'acPassport': s.acPassport,
  'acNow': s.acNow,
  'acPrivate': s.acPrivate,
  'adTitle': s.adTitle,
  'adSub': s.adSub,
  'adGameTitle': s.adGameTitle,
  'adQuestion': s.adQuestion,
  'adShade': s.adShade,
  'adHero': s.adHero,
  'adHit': s.adHit,
  'adMiss': s.adMiss('Bet'),
  'adWin': s.adWin,
  'adLose': s.adLose,
  'adAgain': s.adAgain,
  'adHearts': s.adHearts(3),
  'adShadeHp': s.adShadeHp(5),
  'adOption': s.adOption('Bet'),
  'adPlatform': s.adPlatform,
  'saveEyebrow': s.saveEyebrow,
  'contactHeadline': s.contactHeadline,
  'contactSubhead': s.contactSubhead,
  'continueLabel': s.continueLabel,
  'locationLabel': s.locationLabel,
  'progress': s.progress(3, 8),
  'thanks': s.thanks,
  'achievementUnlocked': s.achievementUnlocked,
  'achievementsTitle': s.achievementsTitle,
  'close': s.close,
  for (final a in Achievement.values) ...{
    'achievementTitle.$a': s.achievementTitle(a),
    'achievementBody.$a': s.achievementBody(a),
  },
};

/// Strings that are the same in both languages on purpose.
const _sameInBoth = {
  'scLabelTradition',
  'achievementTitle.Achievement.secretCode',
};

/// Lists that each page indexes in parallel, so both languages must match.
Map<String, List<Object>> _lists(Strings s) => {
  'synDepartures': s.synDepartures,
  'synMoreDepartures': s.synMoreDepartures,
  'synLoot': s.synLoot,
  'scEras': s.scEras,
  'scLoot': s.scLoot,
  'acProvinces': s.acProvinces,
  'acLoot': s.acLoot,
  'adLoot': s.adLoot,
  'sageLines': s.sageLines,
};

void main() {
  const en = Strings(AppLanguage.en);
  const fr = Strings(AppLanguage.fr);

  test('every string exists and is non-empty in both languages', () {
    for (final s in [en, fr]) {
      for (final entry in _all(s).entries) {
        expect(
          entry.value.trim(),
          isNotEmpty,
          reason: '${s.lang} ${entry.key}',
        );
      }
    }
  });

  test('French is actually translated, except the listed shared strings', () {
    final english = _all(en);
    final french = _all(fr);
    for (final key in english.keys) {
      if (_sameInBoth.contains(key)) continue;
      expect(french[key], isNot(english[key]), reason: '$key not translated');
    }
  });

  test('parallel lists have the same length in both languages', () {
    final english = _lists(en);
    final french = _lists(fr);
    for (final key in english.keys) {
      expect(french[key]!.length, english[key]!.length, reason: key);
      expect(english[key], isNotEmpty, reason: key);
    }
    expect(en.scEras, hasLength(8));
    expect(en.acProvinces, hasLength(10));
    expect(en.synDepartures, hasLength(3));
  });

  test('counters include the number they were given', () {
    for (final s in [en, fr]) {
      expect(s.scSeen(5), contains('5'));
      expect(s.progress(3, 8), allOf(contains('3'), contains('8')));
      expect(s.coinsLabel(700), contains('700'));
      expect(s.synWarnings(1), contains('1'));
      expect(s.synWarnings(2), contains('2'));
    }
  });

  test(
    'the language-switch labels name the other language, in that language',
    () {
      expect(en.switchToFrench, 'Passer au français');
      expect(fr.switchToFrench, 'Passer au français');
      expect(en.switchToEnglish, 'Switch to English');
      expect(fr.switchToEnglish, 'Switch to English');
    },
  );
}
