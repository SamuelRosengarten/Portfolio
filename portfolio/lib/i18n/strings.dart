import 'package:flutter/material.dart';

import '../dungeon/dungeon_engine.dart' show Boon, HeroClass;
import '../game/game_state.dart';
import '../theme/palette.dart';
import 'app_language.dart';

/// All translated copy on the site, keyed by getter name rather than by a
/// lookup string, so a typo in a key is a compile error instead of a silent
/// fallback. Strings that are identical in both languages (proper nouns,
/// URLs, tech names) stay as literals at their call site.
class Strings {
  const Strings(this.lang);

  final AppLanguage lang;

  bool get _fr => lang == AppLanguage.fr;

  // HUD ------------------------------------------------------------------------

  String get openNavigation => _fr ? 'Ouvrir la navigation' : 'Open navigation';
  String get switchToLightMode =>
      _fr ? 'Passer au mode clair' : 'Switch to light mode';
  String get switchToDarkMode =>
      _fr ? 'Passer au mode sombre' : 'Switch to dark mode';
  String get switchToFrench => 'Passer au français';
  String get switchToEnglish => 'Switch to English';
  String get achievementsTooltip =>
      _fr ? 'Voir les succès' : 'See achievements';
  String coinsLabel(int coins) => _fr ? '$coins pièces' : '$coins coins';

  // Title screen -----------------------------------------------------------

  String get titleKicker => _fr
      ? 'UN PORTFOLIO JOUABLE · QUATRE MONDES'
      : 'A PLAYABLE PORTFOLIO · FOUR WORLDS';

  String get heroGreeting => _fr ? 'Salut, je suis Samuel.' : "Hi, I'm Samuel.";

  String get heroTagline => _fr
      ? 'Soudeur devenu ingénieur logiciel. Je crée des applications, des '
            'jeux et des outils que les gens utilisent vraiment.'
      : 'Welder turned software engineer. I build apps, games and tools '
            'that people actually use.';

  String get skipGame => _fr ? 'Voir les projets' : 'See the projects';
  String get introPlay => _fr ? 'Entrer dans le donjon' : 'Enter the dungeon';
  String get introHint => _fr
      ? "N'importe quelle touche lance le jeu. Clique sur un portail pour ouvrir son projet."
      : 'Any key starts the game. Click a portal to open its project.';
  String get contactMe => _fr ? 'Me joindre' : 'Get in touch';

  // Projects gallery -------------------------------------------------------

  String get navProjects => _fr ? 'Projets' : 'Projects';
  String get galleryTitle => _fr
      ? 'Quatre produits, du début à la fin.'
      : 'Four products, start to finish.';
  String get gallerySub => _fr
      ? 'Chacun conçu, testé et mis en ligne par moi. Ouvre un projet pour les '
            'détails, ou joue à son mini-jeu.'
      : 'Each one designed, tested and launched by me. Open a project for the '
            'details, or play its mini-game.';
  String get playMiniGame => _fr ? 'Jouer au mini-jeu' : 'Play the mini-game';

  // Player card -------------------------------------------------------------

  String get playerEyebrow => _fr ? 'JOUEUR 1' : 'PLAYER 1';
  String get playerClass => _fr
      ? 'Classe : Soudeur → Ingénieur logiciel'
      : 'Class: Welder → Software engineer';
  String get homeBase =>
      _fr ? 'Base : Longueuil, QC' : 'Home base: Longueuil, QC';
  String get openToInternships => _fr
      ? 'Disponible · Stage mars 2027'
      : 'Available · Internship March 2027';

  String get aboutBio => _fr
      ? "J'ai passé des années à souder et à réparer des machines avant "
            "d'écrire du code, et je travaille encore de la même façon : "
            'mesurer deux fois, bâtir pour que ça dure, tester jusqu\'à ce '
            'que ça tienne. Aujourd\'hui, je livre des produits complets, de '
            "la base de données jusqu'à l'écran : un espace de travail "
            'pour les équipes de tourisme du Québec, un site d\'histoire en '
            'cinq langues, une application de road trip et un jeu iPhone '
            "pour apprendre à lire l'hébreu."
      : 'I spent years welding and fixing machines before I wrote code, and '
            'I still work the same way: measure twice, build it to last, and '
            'test it until it holds. Today I ship whole products, from the '
            'database to the screen: a workspace for Quebec tourism teams, '
            'a history website in five languages, a road-trip app and an '
            'iPhone game that teaches you to read Hebrew.';

  String get statsLabel => 'STATS';
  String get statWeb => _fr ? 'Web full-stack' : 'Full-stack web';
  String get statMobile => _fr ? 'iOS et Flutter' : 'iOS & Flutter';
  String get statAi => _fr ? 'IA locale' : 'Local AI';
  String get statCraft => _fr ? 'Minutie' : 'Craft';

  String get inventoryLabel =>
      _fr ? 'INVENTAIRE · LANGAGES ET OUTILS' : 'INVENTORY · LANGUAGES & TOOLS';

  String get questLog => _fr ? 'JOURNAL DE QUÊTES' : 'QUEST LOG';
  String get questCleared => _fr ? 'TERMINÉ' : 'CLEARED';
  String get questActive => _fr ? 'EN COURS' : 'IN PROGRESS';
  String get questNext => _fr ? 'SUIVANT' : 'NEXT';
  String get questLocked => _fr ? 'VERROUILLÉ' : 'LOCKED';

  String get pathBeforeTitle =>
      _fr ? 'Soudure et mécanique' : 'Welding & mechanics';
  String get pathBeforeBody => _fr
      ? "Des années en atelier : l'exigence de la précision."
      : 'Years on the shop floor: the discipline of precision.';
  String get pathNowTitle => _fr
      ? 'Cégep et quatre projets livrés'
      : 'Cégep and four shipped projects';
  String get pathNowBody => _fr
      ? 'Des produits complets, conçus, testés et mis en ligne seul.'
      : 'Whole products, designed, tested and launched on my own.';
  String get pathNextTitle =>
      _fr ? 'Stage, mars 2027' : 'Internship, March 2027';
  String get pathNextBody => _fr
      ? 'Rejoindre une équipe qui bâtit des logiciels utiles.'
      : 'Joining a team that builds software people rely on.';
  String get pathAfterTitle => _fr ? 'Ingénieur logiciel' : 'Software engineer';
  String get pathAfterBody => _fr
      ? 'Des systèmes fiables, privés et rapides.'
      : 'Reliable, private, fast systems.';

  // Dungeon ------------------------------------------------------------------

  String get navDungeon => _fr ? 'Donjon' : 'Dungeon';
  String get dungeonLabel => _fr
      ? 'Le donjon. Déplace le chevalier avec WASD jusqu\'à un des quatre '
            'portails. Chacun mène à un jeu différent, et chaque royaume '
            'terminé ouvre son projet.'
      : 'The dungeon. Move the knight with WASD to one of the four portals. '
            'Each leads to a different game, and finishing a realm opens its '
            'project.';
  String get dungeonControls => _fr
      ? 'WASD bouger · Souris viser · Clic frapper · Espace esquive · Clic droit/F talent · Q/R ultime · 1-3 classe · E agir'
      : 'WASD move · Mouse aim · Click strike · Space dash · Right-click/F skill · Q/R ult · 1-3 class · E use';
  String get dungeonClickToPlay =>
      _fr ? 'Clique ici pour jouer' : 'Click here to play';
  String get dungeonSkip => _fr
      ? 'Tu préfères lire ? Va directement à :'
      : 'Rather read? Jump straight to:';
  String roomName(String key) => switch (key) {
    'hall' => _fr ? 'La grande salle' : 'The Great Hall',
    'shrine' => _fr ? 'Le sanctuaire' : 'The Save Shrine',
    'undercroft' => _fr ? 'La crypte' : 'The Undercroft',
    _ => _fr ? 'Les couloirs' : 'The Corridors',
  };
  String dungeonBugs(int n, int total) =>
      _fr ? 'Bogues écrasés $n/$total' : 'Bugs squashed $n/$total';
  String dungeonCoins(int n, int total) =>
      _fr ? 'Pièces $n/$total' : 'Coins $n/$total';
  String dungeonPortals(int n, int total) =>
      _fr ? 'Mondes visités $n/$total' : 'Worlds visited $n/$total';
  String get dungeonEnter => _fr ? 'Entrer' : 'Enter';
  String get dungeonTalk => _fr ? 'Parler' : 'Talk';
  String get dungeonOpen => _fr ? 'Ouvrir' : 'Open';
  String get dungeonSaveAction => _fr ? 'Sauvegarder' : 'Save';
  String get dungeonNext => _fr ? 'Suite' : 'Next';
  String get dungeonCloseDialog => _fr ? 'Fermer' : 'Close';
  String get crystalName => _fr ? 'Cristal de sauvegarde' : 'Save crystal';
  String get crystalKind => _fr ? 'Me joindre' : 'Get in touch';
  String get chestName => _fr ? "Coffre d'inventaire" : 'Inventory chest';
  String get chestKind => _fr ? 'Langages et outils' : 'Languages & tools';
  String get chestFound => _fr
      ? 'Tu as trouvé tout son équipement :'
      : 'You found his whole loadout:';
  String get sageName => _fr ? "L'Archiviste" : 'The Archivist';
  String get sageKind => _fr ? 'Il connaît Samuel' : 'Knows Samuel well';
  List<String> get sageLines => _fr
      ? const [
          'Bienvenue, voyageur. Ce donjon appartient à Samuel Rosengarten, '
              'soudeur devenu ingénieur logiciel.',
          "Il a passé des années à souder et à réparer des machines avant "
              "d'écrire du code. Il travaille encore de la même façon : mesurer "
              'deux fois, bâtir pour que ça dure, tester jusqu\'à ce que ça tienne.',
          'Quatre portails mènent à quatre royaumes, un par produit qu\'il a '
              'conçu et livré. Chacun est un jeu différent : une défense de '
              'tours, un jeu de plateforme, une course et un donjon. Commence '
              'par celui que tu veux ; le terminer ouvre son projet.',
          'Ta lame suit la souris : clic pour frapper, Espace pour esquiver, '
              'K pour le bouclier, Q pour un éclat d\'aube quand la jauge est '
              'pleine.',
          'Il cherche un stage pour mars 2027. Le cristal au nord te '
              'permettra de le joindre. Et écrase les coléoptères ici, '
              'pour t\'échauffer.',
        ]
      : const [
          'Welcome, traveller. This dungeon belongs to Samuel Rosengarten, '
              'a welder turned software engineer.',
          'He spent years welding and fixing machines before he wrote code. '
              'He still works the same way: measure twice, build it to last, '
              'test it until it holds.',
          'Four portals lead to four realms, one for each product he designed '
              'and shipped. Each is a different game: a tower defence, a '
              'platformer, a race and a dungeon. Start with any of them; '
              'finishing one opens its project.',
          'Your blade follows the mouse: click to strike, Space to dash, K '
              'for the shield, Q for a dawn burst once the meter is full.',
          'He is looking for an internship in March 2027. The crystal to the '
              'north will let you reach him. And squash the beetles out here '
              'for practice.',
        ];
  String dungeonRealms(int n, int total) =>
      _fr ? 'Royaumes vaincus $n/$total' : 'Realms cleared $n/$total';
  String chamberKicker(int i, int total) => i == total - 1
      ? (_fr ? 'SALLE FINALE' : 'FINAL CHAMBER')
      : (_fr ? 'SALLE ${i + 1}/$total' : 'CHAMBER ${i + 1}/$total');
  String chamberTitle(int i, int total, World w) {
    if (i == total - 1) return bossName(w);
    return i == 0
        ? (_fr ? "L'antichambre" : 'The Antechamber')
        : (_fr ? "L'arène" : 'The Arena');
  }

  String bossName(World w) => switch (w) {
    World.synapse => _fr ? 'Le Double-Réservation' : 'The Double-Booking',
    World.centuries => _fr ? 'Le Spectre du Paradoxe' : 'The Paradox Wraith',
    World.canada => _fr ? 'La Gardienne du Verglas' : 'The Black-Ice Warden',
    World.alef => _fr ? "L'Archiviste Creux" : 'The Hollow Archivist',
  };
  String get chamberCleared => _fr ? 'SALLE VIDÉE' : 'CHAMBER CLEARED';
  String levelUpTitle(int n) => _fr ? 'NIVEAU $n' : 'LEVEL $n';
  String get levelUpHint => _fr
      ? 'Santé restaurée · plus vif, plus coriace'
      : 'Health restored · faster and sharper';
  String levelLabel(int n) => _fr ? 'NIV $n' : 'LV $n';
  String get realmClearedTitle => _fr ? 'ROYAUME VAINCU' : 'REALM CLEARED';
  String get realmClearedHint => _fr
      ? 'La sortie est ouverte. Franchis-la pour voir le projet.'
      : 'The exit is open. Step through to see the project.';
  String get viewProject => _fr ? 'Voir le projet' : 'View the project';
  String enemiesLeft(int n) => _fr
      ? (n == 1 ? '1 ennemi restant' : '$n ennemis restants')
      : (n == 1 ? '1 enemy left' : '$n enemies left');
  String chambersDone(int n, int total) =>
      _fr ? 'Salles vidées $n/$total' : 'Chambers cleared $n/$total';
  String get statTime => _fr ? 'Temps' : 'Time';
  String get statDefeated => _fr ? 'Vaincus' : 'Defeated';
  String get statHits => _fr ? 'Coups reçus' : 'Hits taken';
  String get dungeonFell => _fr ? 'TU ES TOMBÉ' : 'YOU FELL';
  String get dungeonFellHint => _fr
      ? 'Retour à la dernière porte, la salle est remise à zéro.'
      : 'Back to the last doorway. The room resets.';
  String get abilityBlade => _fr ? 'Lame' : 'Blade';
  String get abilityDash => _fr ? 'Esquive' : 'Dash';
  String get abilityBash => _fr ? 'Bouclier' : 'Shield bash';
  String get abilityNova => _fr ? "Éclat d'aube" : 'Dawn burst';
  String comboStreak(int n) => _fr ? 'Série x$n' : 'Combo x$n';

  String heroClassName(HeroClass c) => switch (c) {
    HeroClass.vanguard => _fr ? 'Avant-garde' : 'Vanguard',
    HeroClass.arcanist => _fr ? 'Arcaniste' : 'Arcanist',
    HeroClass.shadow => _fr ? 'Ombre' : 'Shadow',
  };

  String primaryAbility(HeroClass c) => switch (c) {
    HeroClass.vanguard => abilityBlade,
    HeroClass.arcanist => _fr ? 'Trait astral' : 'Astral bolt',
    HeroClass.shadow => _fr ? 'Lames jumelles' : 'Twin blades',
  };

  String secondaryAbility(HeroClass c) => switch (c) {
    HeroClass.vanguard => abilityBash,
    HeroClass.arcanist => _fr ? 'Onde répulsive' : 'Repulse wave',
    HeroClass.shadow => _fr ? 'Éventail de dagues' : 'Fan of knives',
  };

  String dashAbility(HeroClass c) => switch (c) {
    HeroClass.vanguard => abilityDash,
    HeroClass.arcanist => _fr ? 'Téléportation' : 'Phase blink',
    HeroClass.shadow => _fr ? "Pas de l'ombre" : 'Shadow step',
  };

  String ultAbility(HeroClass c) => switch (c) {
    HeroClass.vanguard => abilityNova,
    HeroClass.arcanist => _fr ? "Pluie d'étoiles" : 'Starfall',
    HeroClass.shadow => _fr ? 'Danse tempête' : 'Tempest dance',
  };
  // Boons, offered between chambers ------------------------------------------

  String get boonTitle => _fr ? 'CHOISIS UNE FAVEUR' : 'CHOOSE A BOON';
  String get boonHint => _fr
      ? "Clique ou appuie sur 1, 2 ou 3. Elle dure jusqu'à la sortie du royaume."
      : 'Click or press 1, 2 or 3. It lasts until you leave the realm.';
  String boonRank(int rank) =>
      _fr ? 'Rang $rank/${Boon.maxStacks}' : 'Rank $rank/${Boon.maxStacks}';

  String boonName(Boon b) => switch (b) {
    Boon.vitality => _fr ? 'Vitalité' : 'Vitality',
    Boon.swiftness => _fr ? 'Célérité' : 'Swiftness',
    Boon.quickstep => _fr ? 'Pas vif' : 'Quickstep',
    Boon.keenEdge => _fr ? 'Fil acéré' : 'Keen edge',
    Boon.fury => _fr ? 'Fureur' : 'Fury',
    Boon.bloodthirst => _fr ? 'Soif de sang' : 'Bloodthirst',
    Boon.emberBrand => _fr ? 'Fer rougi' : 'Ember brand',
    Boon.stormcall => _fr ? 'Appel de la foudre' : 'Stormcall',
    Boon.wardstones => _fr ? 'Pierres de garde' : 'Wardstones',
  };

  String boonText(Boon b) => switch (b) {
    Boon.vitality =>
      _fr
          ? 'Un cœur de plus, et tous tes cœurs reviennent.'
          : 'One more heart, and every heart refilled.',
    Boon.swiftness =>
      _fr ? 'Tu te déplaces 10 % plus vite.' : 'You move 10% faster.',
    Boon.quickstep =>
      _fr
          ? "L'esquive et la compétence se rechargent 20 % plus vite."
          : 'Dash and skill cooldowns are 20% shorter.',
    Boon.keenEdge =>
      _fr
          ? '20 % de chances de coup critique, qui fait 1 dégât de plus.'
          : 'A 20% chance to land a critical blow for 1 extra damage.',
    Boon.fury =>
      _fr
          ? "Ton ultime se charge 40 % plus vite."
          : 'Your ultimate charges 40% faster.',
    Boon.bloodthirst =>
      _fr
          ? 'Les ennemis vaincus lâchent plus souvent un cœur.'
          : 'Fallen enemies drop hearts more often.',
    Boon.emberBrand =>
      _fr
          ? 'Tes coups enflamment : 1 dégât toutes les 0,8 s, plus longtemps à chaque rang.'
          : 'Your blows set enemies alight: 1 damage every 0.8s, for longer each rank.',
    Boon.stormcall =>
      _fr
          ? "Un ennemi vaincu envoie la foudre sur un voisin de plus à chaque rang."
          : 'A fallen enemy sends lightning to one more neighbour each rank.',
    Boon.wardstones =>
      _fr
          ? 'Une pierre de plus tourne autour de toi et frappe ce qu\'elle touche.'
          : 'One more stone circles you, striking whatever it touches.',
  };

  String get pausedTitle => _fr ? 'PAUSE' : 'PAUSED';
  String get pauseResume => _fr ? 'Reprendre' : 'Resume';
  String get pauseLeave => _fr ? 'Quitter le royaume' : 'Leave the realm';
  String get pauseSkip => _fr ? 'Passer au projet' : 'Skip to the project';
  String get desktopOnlyTitle =>
      _fr ? 'Mieux sur ordinateur' : 'Best played on a computer';
  String get desktopOnlyBody => _fr
      ? 'Ce donjon se joue au clavier et à la souris. Ouvre cette page sur un ordinateur pour y jouer, ou va directement aux projets.'
      : 'This dungeon needs a keyboard and a mouse. Open the page on a computer to play it, or jump straight to the projects.';
  String worldNumber(int n) => _fr ? 'MONDE $n' : 'WORLD $n';

  String worldName(World w) => switch (w) {
    World.synapse => 'Synapse OS',
    World.centuries => 'Shared Centuries',
    World.canada => 'Across Canada',
    World.alef => 'Alef Delve',
  };

  String worldKind(World w) => switch (w) {
    World.synapse =>
      _fr
          ? "Espace d'équipe · Web, iPhone, iPad, Mac"
          : 'Team workspace · Web, iPhone, iPad, Mac',
    World.centuries =>
      _fr ? "Site d'histoire · 5 langues" : 'History website · 5 languages',
    World.canada => _fr ? 'Application web de road trip' : 'Road-trip web app',
    World.alef => _fr ? 'Jeu iPhone · v1.2' : 'iPhone game · v1.2',
  };

  String worldBlurb(World w) => switch (w) {
    World.synapse =>
      _fr
          ? "Départs, guides et procédures pour les équipes de tourisme, avec une IA qui reste sur l'ordinateur."
          : 'Departures, guides and procedures for tourism teams, with AI that stays on your own computer.',
    World.centuries =>
      _fr
          ? "L'histoire commune des Juifs et des Musulmans, chaque affirmation étiquetée selon les preuves."
          : 'The shared history of Jews and Muslims, every claim labelled by its evidence.',
    World.canada =>
      _fr
          ? 'Suivi GPS, haltes, photos, dépenses et réparations pour un voyage à travers les dix provinces.'
          : 'GPS tracking, stays, photos, expenses and repairs for a trip through all ten provinces.',
    World.alef =>
      _fr
          ? "Un jeu de donjon où chaque combat est une question de lecture en hébreu."
          : 'A dungeon game where every fight is a Hebrew reading question.',
  };

  /// What kind of game waits behind each portal.
  String worldGenre(World w) => switch (w) {
    World.synapse => _fr ? 'Défense de tours' : 'Tower defence',
    World.centuries => _fr ? 'Jeu de plateforme' : 'Platformer',
    World.canada => _fr ? 'Course' : 'Racing',
    World.alef => _fr ? 'Exploration de donjon' : 'Dungeon crawler',
  };

  /// What a realm's score counts.
  String scoreLabel(World w) => switch (w) {
    World.synapse => _fr ? 'Conflits réglés' : 'Conflicts fixed',
    World.centuries => _fr ? 'Pages trouvées' : 'Pages found',
    World.canada => _fr ? 'Photos' : 'Photos',
    World.alef => statDefeated,
  };

  // The race across Canada -------------------------------------------------

  String get raceReady => _fr ? 'PRÊTS ?' : 'READY?';
  String get raceGo => _fr ? 'PARTEZ !' : 'GO!';
  String get raceControls => _fr
      ? '← → ou A D diriger · ↑ ou W accélérer · ↓ freiner · Espace turbo au sirop'
      : '← → or A D steer · ↑ or W full speed · ↓ brake · Space syrup boost';
  String racePlace(int n, int of) {
    if (_fr) return '${n == 1 ? '1re' : '${n}e'} place / $of';
    final end = switch (n) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    };
    return '$n$end of $of';
  }

  String get raceWarden => _fr
      ? 'Elle sème de la glace. Dépasse-la avant la côte.'
      : 'She trails ice behind her. Pass her before the coast.';
  String get raceWardenBeaten =>
      _fr ? 'GARDIENNE DÉPASSÉE !' : 'WARDEN PASSED!';
  String get raceFinish => _fr ? "D'UN OCÉAN À L'AUTRE !" : 'COAST TO COAST!';

  // The relic each realm drops when it is cleared ----------------------------

  String get uniqueDrop => _fr ? 'BUTIN UNIQUE' : 'UNIQUE DROP';

  String relicName(World w) => switch (w) {
    World.synapse => _fr ? 'La Lanterne du foyer' : 'The Hearthbound Lantern',
    World.centuries => _fr ? 'Les Chroniques jumelles' : 'The Twin Chronicles',
    World.canada =>
      _fr ? 'La Boussole des dix provinces' : 'Compass of the Ten Provinces',
    World.alef => _fr ? 'Le Chandelier du repos' : 'The Candelabra of Rest',
  };

  String relicFlavour(World w) => switch (w) {
    World.synapse =>
      _fr
          ? "Sa lumière ne quitte jamais la pièce où on l'a allumée."
          : 'Its light never leaves the room it was lit in.',
    World.centuries =>
      _fr
          ? 'Aucune affirmation ne quitte ces pages sans sa preuve.'
          : 'No claim leaves these pages without its evidence.',
    World.canada =>
      _fr
          ? 'Elle se souvient de chaque kilomètre et de chaque réparation.'
          : 'It remembers every kilometre, and every repair along the way.',
    World.alef =>
      _fr
          ? 'Même la série observe le septième jour.'
          : 'Even the streak keeps the seventh day.',
  };

  /// What each project offers, the same lines its page lists as loot.
  List<String> worldLoot(World w) => switch (w) {
    World.synapse => synLoot,
    World.centuries => scLoot,
    World.canada => acLoot,
    World.alef => adLoot,
  };

  // Shared world labels -------------------------------------------------------

  String get lootLabel => _fr ? 'BUTIN' : 'LOOT';
  String get stackLabel => 'STACK';
  String get backToDungeon => _fr ? 'Retour au donjon' : 'Back to the dungeon';

  // World 1: Synapse OS ------------------------------------------------------

  String get synTitle => _fr
      ? 'Toute la saison au même endroit.'
      : 'Run the season from one place.';
  String get synSub => _fr
      ? "Synapse OS est un espace de travail pensé d'abord en français pour "
            "les équipes de tourisme et d'activités du Québec : départs, "
            "guides, procédures et trousses d'accueil, partagés en direct. "
            "Son IA tourne sur l'ordinateur de chaque personne grâce à Synapse "
            'Bridge : les requêtes ne passent jamais par mes serveurs.'
      : 'Synapse OS is a French-first workspace for Quebec tour and activity '
            'teams: departures, guides, procedures and welcome packs, shared '
            "live. Its AI runs on each person's own computer through Synapse "
            'Bridge, so prompts never pass through my servers.';
  String get synGameTitle =>
      _fr ? 'MINI-JEU · RÉPARTITION' : 'MINI-GAME · DISPATCH';
  String get synGameHint => _fr
      ? 'Touche un guide pour changer qui mène chaque départ. Règle chaque '
            'alerte pour ouvrir la saison.'
      : 'Tap a guide to change who leads each departure. Clear every warning '
            'to open the season.';
  String synConflict(String name) => _fr
      ? '$name est déjà sur un autre départ'
      : '$name is already on another departure';
  String get synNoLead => _fr ? 'Aucun guide principal' : 'No lead guide';
  String get synOk => _fr ? 'Prêt' : 'Ready';
  String get synUnassigned => _fr ? 'Personne' : 'Nobody';
  String synWarnings(int n) => _fr
      ? (n == 1 ? '1 alerte' : '$n alertes')
      : (n == 1 ? '1 warning' : '$n warnings');
  String get synReady => _fr ? 'SAISON PRÊTE !' : 'SEASON READY!';
  String get synLeadLabel => _fr ? 'Guide' : 'Lead';
  List<String> get synDepartures => _fr
      ? const [
          'Visite à pied du Vieux-Montréal',
          'Kayak sur le canal de Lachine',
          'Tournée gourmande à Québec',
        ]
      : const [
          'Old Montréal walking tour',
          'Kayak on the Lachine Canal',
          'Québec City food tour',
        ];
  String synDay(int n, int total) => _fr ? 'JOUR $n/$total' : 'DAY $n/$total';
  String get synNextDay => _fr ? 'Jour suivant' : 'Next day';
  String get synReplay => _fr ? 'Recommencer' : 'Start over';
  String get synTaps => _fr ? 'Changements' : 'Changes';

  /// More departures, for the busier days of the mini-game.
  List<String> get synMoreDepartures => _fr
      ? const [
          'Autobus vers la chute Montmorency',
          'Baleines à Tadoussac',
          'Dîner à la cabane à sucre',
          'Coucher de soleil sur le mont Royal',
          'Vélo sur la Route verte',
        ]
      : const [
          'Bus to Montmorency Falls',
          'Whale watching in Tadoussac',
          'Sugar shack lunch',
          'Mount Royal at sunset',
          'Cycling the Route Verte',
        ];
  List<String> get synLoot => _fr
      ? const [
          'IA privée avec Synapse Bridge (Tauri) ou Ollama',
          'Postgres Supabase avec sécurité par ligne, données à Montréal',
          'Conçu autour de la Loi 25 et de la LPRPDE',
          'Plus de 1 300 tests automatisés',
          'Web, iPhone, iPad et Mac',
          'Bêta sur invitation',
        ]
      : const [
          'Private AI through Synapse Bridge (Tauri) or Ollama',
          'Supabase Postgres with row-level security, data in Montréal',
          'Designed around Law 25 and PIPEDA',
          '1,300+ automated tests',
          'Web, iPhone, iPad and Mac',
          'Invite-only beta',
        ];
  String get synVisit => _fr ? 'Visiter synapse-os.ca' : 'Visit synapse-os.ca';
  String get synShot =>
      _fr ? "L'écran Aujourd'hui sur iPhone" : 'The Today screen on iPhone';

  // World 2: Shared Centuries -------------------------------------------------

  String get scHeadline => _fr
      ? 'Quatre mille ans, racontés honnêtement.'
      : 'Four thousand years, told honestly.';
  String get scSubhead => _fr
      ? "Shared Centuries retrace l'histoire commune des Juifs et des "
            "Musulmans, des patriarches à aujourd'hui, en anglais, français, "
            'hébreu, arabe et espagnol. Chaque affirmation porte une étiquette '
            'qui dit ce que les preuves permettent vraiment d\'affirmer.'
      : 'Shared Centuries traces the shared history of Jews and Muslims, from '
            'the patriarchs to today, in English, French, Hebrew, Arabic and '
            'Spanish. Every claim carries a label that says what the evidence '
            'can actually support.';
  String get scGameTitle =>
      _fr ? 'MINI-JEU · SAUT DANS LE TEMPS' : 'MINI-GAME · TIME WARP';
  String get scGameHint => _fr
      ? 'Saute à travers les huit époques, puis remets-les en ordre.'
      : 'Warp through all eight eras, then put them in order.';
  String scSeen(int n) => _fr ? '$n/8 ÉPOQUES VUES' : '$n/8 ERAS SEEN';
  String get scAiNote =>
      _fr ? 'Illustrations générées par IA' : 'AI illustrations';
  String get scPrevious => _fr ? 'Époque précédente' : 'Previous era';
  String get scNext => _fr ? 'Époque suivante' : 'Next era';
  String scEraButton(int n) => _fr ? 'Aller à l\'époque $n' : 'Go to era $n';

  String get scExplore => _fr ? 'Explorer' : 'Explore';
  String get scOrder => _fr ? 'Remettre en ordre' : 'Put in order';
  String get scOrderHint => _fr
      ? 'Touche les époques de la plus ancienne à la plus récente.'
      : 'Tap the eras from the oldest to the most recent.';
  String get scOrderWrong => _fr
      ? 'Pas encore : une autre vient avant.'
      : 'Not yet: another one comes first.';
  String scOrderWon(int misses) => _fr
      ? (misses == 0 ? 'SANS FAUTE !' : 'CHRONOLOGIE RÉTABLIE !')
      : (misses == 0 ? 'FLAWLESS!' : 'TIMELINE RESTORED!');
  String get scShuffle => _fr ? 'Nouveau mélange' : 'Shuffle again';

  List<({String title, String date})> get scEras => _fr
      ? const [
          (title: "L'âge des patriarches", date: 'v. 2000–1700 av. è. c.'),
          (
            title: "Royaumes d'Israël et de Juda",
            date: 'v. 1200–586 av. è. c.',
          ),
          (
            title: 'Rome, les révoltes et la diaspora',
            date: '63 av. – 324 è. c.',
          ),
          (title: 'Les conquêtes et les premiers califats', date: '632 – 1031'),
          (
            title: 'Les taïfas, les croisades et les Mamelouks',
            date: '1031 – 1492',
          ),
          (
            title: "L'expulsion d'Espagne et l'âge ottoman",
            date: '1492 – 1798',
          ),
          (
            title: 'Le mandat britannique et la Seconde Guerre mondiale',
            date: '1917 – 1947',
          ),
          (title: "De l'an 2000 à aujourd'hui", date: "2000 – aujourd'hui"),
        ]
      : const [
          (title: 'Age of the patriarchs', date: 'c. 2000–1700 BCE'),
          (title: 'Kingdoms of Israel and Judah', date: 'c. 1200–586 BCE'),
          (
            title: 'Rome, the revolts and the diaspora',
            date: '63 BCE – 324 CE',
          ),
          (
            title: 'The conquests and the early caliphates',
            date: '632 – 1031 CE',
          ),
          (
            title: 'The taifas, the Crusades and the Mamluks',
            date: '1031 – 1492 CE',
          ),
          (
            title: 'The expulsion from Spain and the Ottoman age',
            date: '1492 – 1798 CE',
          ),
          (
            title: 'The British Mandate and the Second World War',
            date: '1917 – 1947 CE',
          ),
          (title: 'From 2000 to today', date: '2000 – today'),
        ];

  List<String> get scLoot => _fr
      ? const [
          'Affirmations vérifiées contre les sources',
          'Torah et Coran, côte à côte',
          'Une carte interactive à travers le temps',
          '21 fêtes, chacune avec sa page',
          'Cinq langues, dont deux de droite à gauche',
          'Une app iOS en préparation',
        ]
      : const [
          'Common claims checked against the sources',
          'Torah and Quran, side by side',
          'An interactive map through time',
          '21 holidays, each with its own page',
          'Five languages, two of them right-to-left',
          'An iOS app in the works',
        ];
  String get scLegendLabel =>
      _fr ? 'CHAQUE AFFIRMATION EST ÉTIQUETÉE' : 'EVERY CLAIM IS LABELLED';
  String get scLabelEstablished => _fr ? 'Établi' : 'Established';
  String get scLabelDebated => _fr ? 'Débattu' : 'Debated';
  String get scLabelTradition => 'Tradition';
  String get scLabelNotSupported => _fr ? 'Non étayé' : 'Not supported';
  String get scVisit =>
      _fr ? 'Visiter sharedcenturies.ca' : 'Visit sharedcenturies.ca';

  // World 3: Across Canada -----------------------------------------------------

  String get acTitle =>
      _fr ? 'Dix provinces, une voiture.' : 'Ten provinces, one car.';
  String get acSub => _fr
      ? 'Une application web pour un road trip à travers les dix provinces : '
            'suivi GPS en direct depuis le téléphone, haltes détectées toutes '
            'seules, photos placées sur le trajet, dépenses, réparations, météo '
            'et sécurité, et un garage pour la voiture.'
      : 'A web app for a road trip through all ten provinces: live GPS '
            'tracking from the phone, stays found automatically, photos placed '
            'on the route, expenses, repairs, weather and safety, and a garage '
            'for the car.';
  String get acGameTitle =>
      _fr ? "MINI-JEU · D'UN OCÉAN À L'AUTRE" : 'MINI-GAME · COAST TO COAST';
  String get acGameHint => _fr
      ? "Roule de Victoria à St. John's : dirige avec ← → (ou touche un côté "
            "de l'image), prends des photos et évite les orignaux."
      : "Drive from Victoria to St. John's: steer with ← → (or press a side "
            'of the picture), take photos and mind the moose.';
  String get acStart => _fr ? '← → POUR PARTIR' : '← → TO SET OFF';
  String get acGas => _fr ? 'GAZ' : 'GAS';
  String get acAgain => _fr ? 'ENCORE' : 'AGAIN';
  String get acArrived =>
      _fr ? 'ARRIVÉ ! 10/10 TAMPONS' : 'ARRIVED! 10/10 STAMPS';
  String get acPassport => _fr ? 'PASSEPORT' : 'PASSPORT';
  String get acNow => _fr ? 'EN ROUTE' : 'NOW IN';
  List<String> get acProvinces => _fr
      ? const [
          'Colombie-Britannique',
          'Alberta',
          'Saskatchewan',
          'Manitoba',
          'Ontario',
          'Québec',
          'Nouveau-Brunswick',
          'Nouvelle-Écosse',
          'Île-du-Prince-Édouard',
          'Terre-Neuve-et-Labrador',
        ]
      : const [
          'British Columbia',
          'Alberta',
          'Saskatchewan',
          'Manitoba',
          'Ontario',
          'Quebec',
          'New Brunswick',
          'Nova Scotia',
          'Prince Edward Island',
          'Newfoundland and Labrador',
        ];
  List<String> get acLoot => _fr
      ? const [
          'GPS du iPhone (Overland) vers Supabase',
          'Haltes et jours par province calculés à partir des points bruts',
          'Carte MapLibre, export GPX et relecture du trajet',
          'Météo hors ligne et portefeuille de documents',
          'Garage 3D en Three.js',
          'Bâti en TDD : les tests de chaque tâche avant le code',
        ]
      : const [
          'iPhone GPS (Overland) into Supabase',
          'Stays and days per province computed from raw points',
          'MapLibre map, GPX export and trip replay',
          'Offline forecast and document wallet',
          'A 3D garage in Three.js',
          "Built test-first: each task's tests come before its code",
        ];
  String get acPrivate => _fr
      ? 'Version privée : elle suit mon propre voyage.'
      : 'Private build: it tracks my own trip.';

  // World 4: Alef Delve --------------------------------------------------------

  String get adTitle => _fr
      ? "Apprendre à lire l'hébreu en combattant des Ombres."
      : 'Learn to read Hebrew by fighting Shades.';
  String get adSub => _fr
      ? "Un jeu de donjon pour iPhone où chaque combat est une question de "
            'lecture sur une lettre, un mot ou une ligne de la Torah. Chaque '
            'bonne réponse frappe ; les mots ratés reviennent plus tard pour '
            'rester en mémoire.'
      : 'An iPhone dungeon game where every fight is a reading question about '
            'a letter, a word or a line of the Torah. Each right answer is a '
            'hit, and the words you miss come back later so they stick.';
  String get adGameTitle => _fr ? 'MINI-JEU · COMBAT' : 'MINI-GAME · BATTLE';
  String get adQuestion =>
      _fr ? 'Quelle est cette lettre ?' : 'Which letter is this?';
  String get adShade => _fr ? 'OMBRE' : 'SHADE';
  String get adHero => _fr ? 'TOI' : 'YOU';
  String get adHit => _fr ? 'TOUCHÉ !' : 'HIT!';
  String adMiss(String name) =>
      _fr ? "Raté : c'était $name." : 'Missed: it was $name.';
  String get adWin => _fr ? 'OMBRE VAINCUE !' : 'SHADE DEFEATED!';
  String get adLose => _fr ? "L'OMBRE GAGNE…" : 'THE SHADE WINS…';
  String get adAgain => _fr ? 'REJOUER' : 'FIGHT AGAIN';
  String adHearts(int n) => _fr ? '$n cœurs' : '$n hearts';
  String adShadeHp(int n) => _fr ? "Vie de l'Ombre : $n" : 'Shade health: $n';
  String adOption(String name) => _fr ? 'Réponse : $name' : 'Answer: $name';
  List<String> get adLoot => _fr
      ? const [
          'Répétition espacée : les mots ratés reviennent en Némésis',
          'Lire la vraie Torah et le siddour, un mot à la fois',
          'Repos le Chabbat : la série n\'est jamais pénalisée',
          'VoiceOver, texte dynamique, mouvement réduit, mode détente',
          'Sans pub, sans compte, sans pistage ; fonctionne hors ligne',
          'Lecture à voix haute reconnue sur l\'appareil',
        ]
      : const [
          'Spaced repetition: missed words return as your Nemesis',
          'Read the real Torah and siddur, one tap per word',
          'Rests on Shabbat: streaks are never penalised',
          'VoiceOver, Dynamic Type, Reduce Motion, Relaxed mode',
          'No ads, no accounts, no tracking; works offline',
          'Reading aloud is recognised on the phone itself',
        ];
  String get adPlatform =>
      _fr ? 'Jeu iPhone · version 1.2' : 'iPhone game · version 1.2';

  // Save point (contact) ------------------------------------------------------

  String get saveEyebrow => _fr ? 'POINT DE SAUVEGARDE' : 'SAVE POINT';
  String get contactHeadline => _fr ? 'Discutons.' : "Let's talk.";
  String get contactSubhead => _fr
      ? "À la recherche d'un stage en mars 2027, et ouvert aux "
            'collaborations et aux discussions sur les produits, les '
            "applications et l'IA locale."
      : 'Looking for an internship in March 2027, and open to '
            'collaborations and conversations about products, apps and '
            'local AI.';
  String get continueLabel => _fr ? 'CONTINUER ?' : 'CONTINUE?';
  String get locationLabel => _fr ? 'Localisation' : 'Location';
  String progress(int got, int total) => _fr
      ? 'PROGRESSION : $got/$total SUCCÈS'
      : 'PROGRESS: $got/$total ACHIEVEMENTS';
  String get thanks => _fr
      ? 'Merci d\'avoir joué. Conçu avec Flutter.'
      : 'Thanks for playing. Built with Flutter.';

  // Achievements ----------------------------------------------------------------

  String get achievementUnlocked =>
      _fr ? 'SUCCÈS DÉBLOQUÉ' : 'ACHIEVEMENT UNLOCKED';
  String get achievementsTitle => _fr ? 'SUCCÈS' : 'ACHIEVEMENTS';
  String get close => _fr ? 'FERMER' : 'CLOSE';
  String get lockedTitle => '???';

  String achievementTitle(Achievement a) => switch (a) {
    Achievement.pressStart => _fr ? 'Joueur 1 prêt' : 'Player 1 ready',
    Achievement.explorer => _fr ? 'Tour du monde' : 'World tour',
    Achievement.dispatcher => _fr ? 'Saison prête' : 'Season ready',
    Achievement.timeTraveler => _fr ? 'Voyageur du temps' : 'Time traveller',
    Achievement.coastToCoast => _fr ? "D'un océan à l'autre" : 'Coast to coast',
    Achievement.scribe => _fr ? "Chasseur d'Ombres" : 'Shade slayer',
    Achievement.savePoint => _fr ? 'Sauvegardé' : 'Saved',
    Achievement.secretCode => 'Old school',
    Achievement.debugger => _fr ? 'Débogueur' : 'Debugger',
    Achievement.treasure => _fr ? 'Chasseur de trésors' : 'Treasure hunter',
    Achievement.champion => _fr ? 'Briseur de royaumes' : 'Realm breaker',
  };

  String achievementBody(Achievement a) => switch (a) {
    Achievement.pressStart => _fr ? 'A appuyé sur START.' : 'Pressed START.',
    Achievement.explorer =>
      _fr ? 'Entré dans les quatre mondes.' : 'Entered all four worlds.',
    Achievement.dispatcher =>
      _fr
          ? 'Réglé chaque alerte de répartition.'
          : 'Cleared every dispatch warning.',
    Achievement.timeTraveler =>
      _fr ? 'Vu les huit époques.' : 'Saw all eight eras.',
    Achievement.coastToCoast =>
      _fr ? 'Traversé les dix provinces.' : 'Drove through all ten provinces.',
    Achievement.scribe =>
      _fr
          ? 'Gagné un combat de lettres hébraïques.'
          : 'Won a Hebrew letter battle.',
    Achievement.savePoint =>
      _fr ? 'Atteint le point de sauvegarde.' : 'Reached the save point.',
    Achievement.secretCode =>
      _fr ? 'Entré le code secret.' : 'Entered the secret code.',
    Achievement.debugger =>
      _fr
          ? 'Écrasé chaque bogue du donjon.'
          : 'Squashed every bug in the dungeon.',
    Achievement.treasure =>
      _fr
          ? 'Ramassé chaque pièce du donjon.'
          : 'Picked up every coin in the dungeon.',
    Achievement.champion =>
      _fr ? 'Vidé les quatre royaumes.' : 'Cleared all four realm dungeons.',
  };

  /// A hint shown in place of a locked achievement's description.
  String achievementHint(Achievement a) => switch (a) {
    Achievement.secretCode => '▲ ▲ ▼ ▼ ◀ ▶ ◀ ▶ B A',
    _ => achievementBody(a),
  };
}

Strings stringsOf(BuildContext context) => Strings(languageOf(context));
