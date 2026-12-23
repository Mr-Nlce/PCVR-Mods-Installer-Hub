# ===============================================================
# Stable catalog index - the compact maintenance surface for all games.
#
# One line equals one Hub tile. Moving a line changes only the curated
# "Hub order"; the large game definitions in Catalog.ps1 never need to be
# moved. Id is the permanent identity used by sorting, durable state,
# transactions and install manifests. It must never be renamed after
# publication. Title must match Catalog.ps1, Released is the newest verified
# VR-mod release date, and Added is the first Hub release
# date. Unknown historical dates stay empty instead of being guessed.
#
# SAFETY: the index is applied only when every source title occurs exactly
# once, every id is unique, each category matches, and all dates are valid.
# On any mismatch the original Catalog.ps1 arrays remain intact. Tests make
# such a fallback a release blocker, while users can still open the Hub.
# ===============================================================

$script:CatalogIndexSpec = [ordered]@{
    Motion = @(
        @{ Id = 'cloudpunk-vr'; Title = 'Cloudpunk VR'; Released = '2026-11-20'; Added = '' }
        @{ Id='call-of-duty-2-vr'; Title='Call of Duty 2 VR'; Released='2026-11-06'; Added='2026-12-02' }
        @{ Id='kingdom-come-deliverance-ii-kcd2vr'; Title='Kingdom Come: Deliverance II Motion VR'; Released='2026-11-23'; Added='2026-12-03' }
        @{ Id='sulfur-sanctum-vr'; Title='SULFUR: Sanctum VR'; Released='2026-12-02'; Added='2026-12-02' }
        @{ Id = 'uncharted-kharvox-thief-vr'; Title = 'Uncharted: Legacy of Thieves Motion VR'; Released = '2026-12-01'; Added = '2026-12-03' }
        @{Id='ghostbusters-remastered-vr';Title='Ghostbusters: The Video Game Remastered VR';Released='2026-11-06';Added='2026-12-02'}
        @{Id='the-coin-game-vr';Title='The Coin Game VR';Released='2026-11-27';Added='2026-12-02'}
        @{Id='mimesis-vr';Title='MIMESIS VR';Released='2026-11-22';Added='2026-12-02'}
        @{Id='colin-mcrae-rally-2-vr';Title='Colin McRae Rally 2.0 VR';Released='2026-10-13';Added='2026-12-02'}
        @{ Id = 'dead-space-2008-vr'; Title = 'Dead Space (2008) VR'; Released = '2026-11-07'; Added = '2026-11-08' }
        @{Id='darkwatch-darker-vr';Title='Darkwatch Darker VR';Released='2026-11-10';Added='2026-11-26'}
        @{Id='blood-dragon-vr';Title='Far Cry 3 Blood Dragon VR';Released='2026-11-24';Added='2026-11-26'}
        @{Id='borderlands-3-trilex-vr';Title='Borderlands 3 VR';Released='2026-11-25';Added='2026-11-26'}
        @{Id='modern-warfare-remastered-vr';Title='Call of Duty: Modern Warfare Remastered VR';Released='2026-11-17';Added='2026-11-27'}
        @{Id='thief-2-darkproject-vr';Title='Thief II: The Metal Age VR';Released='2026-11-27';Added='2026-11-27'}
        @{Id='thief-gold-darkproject-vr';Title='Thief Gold VR';Released='2026-11-27';Added='2026-11-26'}
        @{Id='the-evil-within-2-vr';Title='The Evil Within 2 VR';Released='';Added='2026-11-26'}
        @{Id='liberty-city-vr';Title='Liberty City VR';Released='2026-11-24';Added='2026-11-26'}
        @{Id='transformers-war-for-cybertron-vr'; Title='Transformers: War for Cybertron VR'; Released='2026-11-25'; Added='2026-11-26'}
        @{ Id='fear-perseus-mandate-neuroloc-vr'; Title='F.E.A.R. Perseus Mandate VR'; Released='2026-11-26'; Added='2026-11-26' }

        @{ Id='fear-extraction-point-neuroloc-vr'; Title='F.E.A.R. Extraction Point VR'; Released='2026-11-26'; Added='2026-11-26' }

        @{ Id='fear-neuroloc-vr'; Title='F.E.A.R. VR (NeuroLoc)'; Released='2026-11-26'; Added='2026-11-26' }

        @{ Id='mgs2-pcvr'; Title='Metal Gear Solid 2 VR'; Released='2026-11-29'; Added='2026-11-26' }

        @{ Id = '7-days-to-die-vr'; Title = '7 Days to Die VR'; Released = '2026-07-06'; Added = '' }
        @{ Id = 'a-kingdom-for-keflings-vr'; Title = 'A Kingdom for Keflings VR'; Released = '2026-10-28'; Added = '2026-10-03' }
        @{ Id = 'agent-64-spies-never-die-vr'; Title = 'Agent 64: Spies Never Die VR'; Released = '2026-09-28'; Added = '2026-10-31' }
        @{ Id = 'alan-wake-vr'; Title = 'Alan Wake VR'; Released = '2026-11-13'; Added = '2026-10-17' }
        @{ Id = 'alien-isolation-vr'; Title = 'Alien: Isolation VR'; Released = '2020-12-28'; Added = '' }
        @{ Id = 'aliens-versus-predator-vr'; Title = 'Aliens versus Predator VR'; Released = '2026-10-29'; Added = '2026-10-03' }
        @{ Id = 'aliens-versus-predator-2-vr'; Title = 'Aliens versus Predator 2 VR'; Released = '2026-11-08'; Added = '2026-10-28' }
        @{ Id = 'amnesia-vr'; Title = 'Amnesia VR'; Released = ''; Added = '' }
        @{ Id = 'among-the-sleep-vr'; Title = 'Among the Sleep VR'; Released = '2026-10-26'; Added = '2026-10-26' }
        @{ Id = 'anomaly-vr'; Title = 'Anomaly VR'; Released = ''; Added = '' }
        @{ Id = 'anomaly-gamma'; Title = 'Anomaly GAMMA'; Released = '2026-10-04'; Added = '' }
        @{ Id = 'arma-3-vr'; Title = 'Arma 3 VR'; Released = '2026-08-29'; Added = '' }
        @{ Id = 'arx-fatalis-vr'; Title = 'Arx Fatalis VR'; Released = '2026-11-10'; Added = '2026-10-12' }
        @{ Id = 'ashes-2063-vr'; Title = 'Ashes 2063 VR'; Released = '2025-01-26'; Added = '' }
        @{ Id = 'away-vr'; Title = 'AWAY VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'balatro-vr'; Title = 'Balatro VR'; Released = '2026-10-31'; Added = '2026-10-25' }
        @{ Id = 'battlefield-1942-vr'; Title = 'Battlefield 1942 VR'; Released = '2026-10-25'; Added = '' }
        @{Id='bf2142-vr'; Title='Battlefield 2142 VR'; Released='2026-10-13'; Added='2026-11-17'}
        @{ Id = 'beyond-two-souls-vr'; Title = 'Beyond: Two Souls VR'; Released = '2026-11-21'; Added = '2026-10-17' }
        @{ Id = 'bendy-vr'; Title = 'Bendy VR'; Released = '2026-10-28'; Added = '' }
        @{ Id = 'big-walk-vr'; Title = 'Big Walk VR'; Released = '2026-08-18'; Added = '' }
        @{ Id = 'bioshock-remastered'; Title = 'BioShock Remastered'; Released = '2026-09-10'; Added = '' }
        @{ Id = 'bioshock-2-remastered'; Title = 'BioShock 2 Remastered'; Released = '2026-09-10'; Added = '' }
        @{ Id = 'bioshock-infinite-vr'; Title = 'BioShock Infinite VR'; Released = '2026-09-10'; Added = '' }
        @{ Id = 'black-white-vr'; Title = 'Black & White VR'; Released = '2026-11-21'; Added = '2026-10-25' }
        @{ Id = 'black-mesa'; Title = 'Black Mesa VR'; Released = '2026-11-25'; Added = '2026-09-06' }
        @{ Id = 'black-mesa-source-vr'; Title = 'Black Mesa Source VR'; Released = '2023-05-04'; Added = '' }
        @{ Id = 'blood-vr'; Title = 'Blood VR'; Released = '2026-10-31'; Added = '2026-09-11' }
        @{ Id = 'blood-west-vr'; Title = 'Blood West VR'; Released = '2026-10-21'; Added = '2026-10-25' }
        @{ Id = 'borderlands-goty-enhanced'; Title = 'Borderlands GOTY Enhanced'; Released = '2026-11-12'; Added = '2026-09-08' }
        @{ Id = 'brutal-legend-vr'; Title = 'Brütal Legend VR'; Released = '2026-10-21'; Added = '2026-10-20' }
        @{ Id = 'breath-of-the-wild-vr'; Title = 'Breath of the Wild VR'; Released = '2026-11-21'; Added = '' }
        @{ Id = 'c-c-generals-zero-hour'; Title = 'C&C Generals: Zero Hour'; Released = '2026-08-12'; Added = '' }
        @{ Id = 'call-of-duty-black-ops-vr'; Title = 'Call of Duty: Black Ops VR'; Released = '2026-11-18'; Added = '2026-10-26' }
        @{ Id = 'call-of-duty-2003-vr'; Title = 'Call of Duty (2003) VR'; Released = '2026-10-30'; Added = '2026-10-22' }
        @{ Id = 'call-of-duty-4-vr'; Title = 'Call of Duty 4 VR'; Released = '2026-09-23'; Added = '' }
        @{ Id = 'modern-warfare-2-campaign-remastered-vr'; Title = 'Call of Duty: Modern Warfare 2 Campaign Remastered VR'; Released = '2026-11-15'; Added = '2026-10-22' }
        @{ Id = 'call-of-duty-united-offensive-vr'; Title = 'Call of Duty: United Offensive VR'; Released = '2026-10-30'; Added = '2026-10-26' }
        @{ Id = 'call-of-duty-world-at-war-vr'; Title = 'Call of Duty: World at War VR'; Released = '2026-10-28'; Added = '2026-11-17' }
        @{ Id = 'call-of-juarez-vr'; Title = 'Call of Juarez VR'; Released = '2026-12-02'; Added = '2026-10-21' }
        @{ Id = 'content-warning-vr'; Title = 'Content Warning VR'; Released = '2025-11-19'; Added = '' }
        @{ Id = 'cruelty-squad-vr'; Title = 'Cruelty Squad VR'; Released = '2023-07-25'; Added = '' }
        @{ Id = 'cyberpunk-2077'; Title = 'Cyberpunk 2077'; Released = '2026-12-01'; Added = '' }
        @{ Id = 'daggerfall-vr'; Title = 'Daggerfall VR'; Released = '2025-10-05'; Added = '' }
        @{ Id = 'dark-souls-ii-motion-vr'; Title = 'Dark Souls II: Scholar'; Released = '2026-10-06'; Added = '2026-10-07' }
        @{ Id = 'dead-space-2-vr'; Title = 'Dead Space 2 VR'; Released = '2026-11-12'; Added = '2026-10-25' }
        @{ Id = 'dementium-ii-hd-vr'; Title = 'Dementium II HD VR'; Released = '2026-10-23'; Added = '2026-10-25' }
        @{ Id = 'descent-2-vr'; Title = 'Descent 2 VR'; Released = '2026-10-23'; Added = '2026-10-07' }
        @{ Id = 'descent-vr'; Title = 'Descent VR'; Released = '2026-10-23'; Added = '2026-10-07' }
        @{ Id = 'deep-rock-galactic-vr'; Title = 'Deep Rock Galactic VR'; Released = ''; Added = '' }
        @{ Id = 'deus-ex-human-revolution-directors-cut-vr'; Title = 'Deus Ex: Human Revolution - DC'; Released = '2026-09-21'; Added = '2026-09-18' }
        @{ Id = 'diablo-ii-resurrected-vr'; Title = 'Diablo II: Resurrected'; Released = ''; Added = '2026-10-07' }
        @{ Id = 'dishonored-vr'; Title = 'Dishonored VR'; Released = '2026-10-08'; Added = '2026-08-31' }
        @{ Id = 'dishonored-2-vr'; Title = 'Dishonored 2 VR'; Released = '2026-10-24'; Added = '2026-10-23' }
        @{ Id = 'dungeon-keeper-2-vr'; Title = 'Dungeon Keeper 2 VR'; Released = '2026-10-11'; Added = '2026-10-21' }
        @{ Id = 'doom-2016-vr'; Title = 'DOOM (2016) VR'; Released = '2026-11-25'; Added = '2026-09-12' }
        @{ Id = 'doom-eternal-motion-vr'; Title = 'DOOM Eternal VR - Motion'; Released = '2026-11-23'; Added = '2026-10-03' }
        @{ Id = 'doom-vr'; Title = 'Doom VR'; Released = '2026-11-25'; Added = '' }
        @{ Id = 'doom-2-vr'; Title = 'Doom 2 VR'; Released = '2026-11-25'; Added = '' }
        @{ Id = 'doom-3-bfg-vr'; Title = 'Doom 3 BFG VR'; Released = '2026-08-29'; Added = '' }
        @{ Id = 'dredge-vr'; Title = 'Dredge VR'; Released = '2024-12-26'; Added = '' }
        @{ Id = 'duke-nukem-3d-vr'; Title = 'Duke Nukem 3D VR'; Released = '2026-10-31'; Added = '2026-09-11' }
        @{ Id = 'dusk-hd-dlc-vr'; Title = 'Dusk HD (DLC) VR'; Released = '2025-12-15'; Added = '' }
        @{ Id = 'dying-light-vr'; Title = 'Dying Light VR'; Released = '2026-11-26'; Added = '2026-11-16' }
        @{ Id = 'earth-defense-force-6-vr'; Title = 'EARTH DEFENSE FORCE 6 VR'; Released = '2026-11-20'; Added = '2026-09-13' }
        @{ Id = 'elden-ring-motion-controls'; Title = 'Elden Ring VR'; Released = '2026-11-26'; Added = '2026-09-03' }
        @{ Id = 'elderborn-vr'; Title = 'ELDERBORN VR'; Released = '2026-08-28'; Added = '2026-09-15' }
        @{ Id = 'enshrouded-vr'; Title = 'Enshrouded VR'; Released = '2026-11-24'; Added = '2026-10-22' }
        @{ Id = 'escape-from-tarkov-vr'; Title = 'Escape from Tarkov VR'; Released = '2026-11-23'; Added = '' }
        @{ Id = 'f-e-a-r-vr'; Title = 'F.E.A.R. VR'; Released = '2026-11-14'; Added = '' }
        @{ Id = 'fallout-3-vr'; Title = 'Fallout 3 VR'; Released = '2026-11-09'; Added = '2026-10-17' }
        @{ Id = 'far-cry-2-vr'; Title = 'Far Cry 2 VR'; Released = '2026-12-05'; Added = '2026-10-23' }
        @{ Id = 'fallout-new-vegas-vr'; Title = 'Fallout: New Vegas VR'; Released = '2026-11-26'; Added = '2026-10-17' }
        @{ Id = 'final-fantasy-xiv-vr'; Title = 'Final Fantasy XIV VR'; Released = '2026-11-11'; Added = '' }
        @{Id='time-crisis-vr'; Title='Time Crisis VR'; Released='2026-11-13'; Added='2026-11-19'}
        @{Id='time-crisis-2-vr'; Title='Time Crisis II VR'; Released='2026-11-13'; Added='2026-11-19'}
        @{Id='mgs4-pcvr'; Title='Metal Gear Solid 4 VR'; Released='2026-11-05'; Added='2026-11-19'}
        @{Id='wobbly-life-vr'; Title='Wobbly Life VR'; Released='2026-10-04'; Added='2026-11-19'}
        @{Id='flatout-2-vr'; Title='FlatOut 2 VR'; Released='2026-11-12'; Added='2026-11-17'}
        @{ Id = 'flower-vr'; Title = 'Flower VR'; Released = '2026-10-15'; Added = '2026-10-03' }
        @{ Id = 'gears-of-war-e-day-vr'; Title = 'Gears of War: E-Day VR'; Released = '2026-11-17'; Added = '2026-10-31' }
        @{ Id = 'gears-of-war-reloaded-vr'; Title = 'Gears of War: Reloaded VR'; Released = '2026-12-05'; Added = '2026-12-05' }
        @{ Id = 'ghost-of-tsushima-tsushimavr'; Title = 'Ghost of Tsushima DIRECTOR''S CUT VR'; Released = '2026-12-05'; Added = '2026-12-05' }
        @{ Id = 'armored-core-6-rubicon-eyes'; Title = 'Armored Core VI: Fires of Rubicon VR'; Released = '2026-12-22'; Added = '2026-12-23' }
        @{ Id = 'hitman-contracts-vr'; Title = 'Hitman: Contracts VR'; Released = '2026-11-05'; Added = '2026-10-28' }
        @{ Id = 'i-hate-this-place-vr'; Title = 'I Hate This Place VR'; Released = '2026-10-03'; Added = '2026-10-31' }
        @{ Id = 'journey-vr'; Title = 'Journey VR'; Released = '2026-10-15'; Added = '2026-10-17' }
        @{ Id = 'forsaken-vr'; Title = 'Forsaken VR'; Released = '2026-11-02'; Added = '2026-10-16' }
        @{ Id = 'garry-s-mod-vr'; Title = 'Garry''s Mod VR'; Released = '2025-06-17'; Added = '' }
        @{ Id = 'gloomhaven-vr'; Title = 'Gloomhaven VR'; Released = '2026-11-22'; Added = '2026-09-16' }
        @{ Id = 'goldeneye-007-vr'; Title = 'GoldenEye 007 VR'; Released = '2026-10-23'; Added = '2026-09-18' }
        @{ Id = 'gothic-ii-vr'; Title = 'Gothic II VR'; Released = '2026-11-08'; Added = '2026-09-24' }
        @{ Id = 'gothic-3-vr'; Title = 'Gothic 3 VR'; Released = '2026-11-19'; Added = '2026-11-11' }
        @{ Id = 'gran-turismo-2-pcvr'; Title = 'Gran Turismo 2 PCVR'; Released = '2026-11-03'; Added = '2026-10-03' }
        @{Id='gran-turismo-2-pcvr-092'; Title='Gran Turismo 2 PCVR – Current'; Released='2026-11-24'; Added='2026-11-17'}
        @{ Id = 'grand-theft-auto-v-vr'; Title = 'Grand Theft Auto V VR'; Released = '2026-11-18'; Added = '' }
        @{ Id = 'gta-iv-vr'; Title = 'GTA IV VR'; Released = '2026-11-09'; Added = '' }
        @{ Id = 'gta-vice-city-vr'; Title = 'GTA Vice City VR'; Released = '2026-09-06'; Added = '' }
        @{ Id = 'gtfo-vr'; Title = 'GTFO VR'; Released = '2024-01-06'; Added = '' }
        @{ Id = 'gunfire-reborn'; Title = 'Gunfire Reborn'; Released = '2025-01-22'; Added = '' }
        @{ Id = 'halo-3-mcc-vr'; Title = 'Halo Master Chief Collection VR'; Released = '2026-09-19'; Added = '' }
        @{ Id = 'heretic-vr'; Title = 'Heretic VR'; Released = '2026-11-25'; Added = '' }
        @{ Id = 'hexen-vr'; Title = 'Hexen VR'; Released = '2026-11-25'; Added = '' }
        @{ Id = 'hexen-ii-vr'; Title = 'Hexen II VR'; Released = ''; Added = '' }
        @{ Id = 'high-entropy-challenges-vr'; Title = 'High Entropy: Challenges VR'; Released = '2026-09-28'; Added = '2026-10-03' }
        @{ Id = 'hitman-blood-money-vr'; Title = 'Hitman: Blood Money VR'; Released = '2026-10-31'; Added = '2026-10-22' }
        @{ Id = 'mass-effect-1-le-vr'; Title = 'Mass Effect 1 LE VR'; Released = '2026-11-21'; Added = '' }
        @{ Id = 'how-to-fish-xr'; Title = 'How to Fish XR'; Released = '2026-09-07'; Added = '2026-09-07' }
        @{ Id = 'house-of-the-dead-remake-vr'; Title = 'House of the Dead Remake VR'; Released = '2026-08-07'; Added = '' }
        @{ Id = 'house-of-the-dead-2-remake-vr'; Title = 'House of the Dead 2 Remake VR'; Released = ''; Added = '' }
        @{ Id = 'ratchet-clank-1-vr'; Title = 'Ratchet & Clank 1 VR'; Released = '2026-10-31'; Added = '2026-10-28' }
        @{ Id = 'resident-evil-5-vr'; Title = 'Resident Evil 5 VR'; Released = '2026-09-29'; Added = '2026-10-31' }
        @{ Id = 'resident-evil-code-veronica-x-vr'; Title = 'Resident Evil Code: Veronica X VR'; Released = '2026-11-22'; Added = '2026-10-31' }
        @{ Id = 'house-of-the-dead-2-original-vr'; Title = 'The House of the Dead 2'; Released = '2026-10-27'; Added = '2026-10-07' }
        @{ Id = 'hytale-vr'; Title = 'Hytale VR'; Released = '2026-08-24'; Added = '' }
        @{ Id = 'i-can-gun-vr'; Title = 'I Can Gun VR'; Released = ''; Added = '' }
        @{ Id = 'idols-of-ash-vr'; Title = 'Idols of Ash VR'; Released = '2026-05-07'; Added = '' }
        @{ Id = 'iron-lung-vr'; Title = 'Iron Lung VR'; Released = ''; Added = '' }
        @{ Id = 'judgment-vr'; Title = 'Judgment VR'; Released = '2026-10-08'; Added = '2026-10-07' }
        @{ Id = 'kerbal-space-program'; Title = 'Kerbal Space Program'; Released = '2025-10-14'; Added = '' }
        @{ Id = 'killing-floor-2-vr'; Title = 'Killing Floor 2 VR'; Released = '2026-11-06'; Added = '2026-10-16' }
        @{ Id = 'left-4-dead-2-vr'; Title = 'Left 4 Dead 2 VR'; Released = '2026-08-13'; Added = '' }
        @{ Id = 'legend-of-zelda-ocarina-of-time-vr'; Title = 'Legend of Zelda: Ocarina of Time VR'; Released = '2026-10-06'; Added = '' }
        @{ Id = 'legend-of-zelda-twilight-princess'; Title = 'Legend of Zelda: Twilight Princess'; Released = '2026-11-18'; Added = '' }
        @{ Id = 'lethal-company-vr'; Title = 'Lethal Company VR'; Released = ''; Added = '' }
        @{ Id = 'life-is-strange-bts'; Title = 'Life is Strange: BtS'; Released = '2026-05-14'; Added = '' }
        @{ Id = 'little-witch-nobeta-vr'; Title = 'Little Witch Nobeta VR'; Released = '2026-10-01'; Added = '2026-09-26' }
        @{ Id = 'lunacid-vr'; Title = 'Lunacid VR'; Released = ''; Added = '' }
        @{ Id = 'mafia-ii-classic-vr'; Title = 'Mafia II (Classic) VR'; Released = '2026-11-13'; Added = '2026-11-11' }
        @{ Id = 'mage-arena-vr'; Title = 'Mage Arena VR'; Released = ''; Added = '' }
        @{ Id = 'mario-kart-wii-vr'; Title = 'Mario Kart Wii VR'; Released = '2026-11-14'; Added = '2026-10-03' }
        @{ Id = 'max-payne-1-vr'; Title = 'Max Payne 1 VR'; Released = '2026-11-26'; Added = '2026-11-16' }
        @{ Id = 'max-payne-2-vr'; Title = 'Max Payne 2 VR'; Released = '2026-11-14'; Added = '2026-09-07' }
        @{ Id = 'metal-gear-solid-v-the-phantom-pain-vr'; Title = 'Metal Gear Solid V: The Phantom Pain VR'; Released = '2026-11-12'; Added = '2026-09-11' }
        @{ Id = 'metal-hellsinger-vr'; Title = 'Metal: Hellsinger VR'; Released = '2023-03-29'; Added = '' }
        @{ Id = 'metro-exodus-vr'; Title = 'Metro Exodus VR'; Released = '2026-11-17'; Added = '2026-11-17' }
        @{ Id = 'metroid-prime-vr'; Title = 'Metroid Prime VR'; Released = '2026-11-21'; Added = '' }
        @{ Id = 'metroid-prime-2-vr'; Title = 'Metroid Prime 2: Echoes VR'; Released = '2026-11-21'; Added = '2026-11-27' }
        @{ Id = 'mirrors-edge-vr'; Title = "Mirror's Edge VR"; Released = '2026-09-19'; Added = '2026-09-20' }
        @{ Id = 'miside-vr'; Title = 'MiSide VR'; Released = '2026-09-28'; Added = '2026-10-03' }
        @{ Id = 'moon-sweepers-vr'; Title = 'Moon Sweepers VR'; Released = '2026-11-25'; Added = '2026-11-17' }
        @{ Id = 'no-one-lives-forever-vr'; Title = 'No One Lives Forever VR'; Released = '2026-10-15'; Added = '2026-10-03' }
        @{ Id = 'bannerlord-vr'; Title = 'Mount & Blade II: Bannerlord VR'; Released = '2026-11-26'; Added = '2026-09-24' }
        @{ Id = 'moros-protocol-vr'; Title = 'Moros Protocol VR'; Released = ''; Added = '' }
        @{ Id = 'mouse-p-i-for-hire-vr'; Title = 'Mouse P.I. For Hire VR'; Released = ''; Added = '' }
        @{ Id = 'my-friendly-neighborhood-vr'; Title = 'My Friendly Neighborhood VR'; Released = '2026-08-29'; Added = '' }
        @{ Id = 'nam-vr'; Title = 'NAM VR'; Released = '2026-10-31'; Added = '2026-09-11' }
        @{ Id = 'outer-wilds-vr'; Title = 'Outer Wilds VR'; Released = '2026-05-13'; Added = '' }
        @{ Id = 'outward-de-vr'; Title = 'Outward DE VR'; Released = '2023-05-23'; Added = '' }
        @{ Id = 'painkiller-black-edition'; Title = 'Painkiller Black Edition'; Released = '2026-09-07'; Added = '' }
        @{ Id = 'painkiller-overdose-vr'; Title = 'Painkiller: Overdose VR'; Released = '2026-09-19'; Added = '2026-09-20' }
        @{ Id = 'panzer-dragoon-remake'; Title = 'Panzer Dragoon Remake'; Released = '2026-08-06'; Added = '' }
        @{ Id = 'pathfinder-kingmaker'; Title = 'Pathfinder: Kingmaker'; Released = '2025-01-13'; Added = '' }
        @{ Id = 'peak-vr'; Title = 'PEAK VR'; Released = '2026-11-19'; Added = '' }
        @{ Id = 'penumbra-black-plague-vr'; Title = 'Penumbra: Black Plague VR'; Released = '2026-10-29'; Added = '2026-10-13' }
        @{ Id = 'penumbra-overture-vr'; Title = 'Penumbra: Overture VR'; Released = '2026-10-29'; Added = '' }
        @{ Id = 'penumbra-requiem-vr'; Title = 'Penumbra: Requiem VR'; Released = '2026-10-29'; Added = '2026-10-13' }
        @{ Id = 'perfect-dark-vr'; Title = 'Perfect Dark VR'; Released = '2026-10-11'; Added = '' }
        @{ Id = 'pokemon-gen-1-vr'; Title = 'Pokemon Dramatic Shape VR'; Released = '2026-09-21'; Added = '' }
        @{ Id = 'portal-2-vr'; Title = 'Portal 2 VR'; Released = '2026-11-23'; Added = '' }
        @{ Id = 'powerslave-exhumed-vr'; Title = 'PowerSlave / Exhumed VR'; Released = '2026-10-31'; Added = '2026-09-11' }
        @{ Id = 'powerwash-simulator-vr'; Title = 'PowerWash Simulator VR'; Released = '2026-10-03'; Added = '2026-10-07' }
        @{ Id = 'powerwash-simulator-2-vr'; Title = 'PowerWash Simulator 2 VR'; Released = '2026-10-10'; Added = '2026-09-20' }
        @{ Id = 'prey-2006-vr'; Title = 'Prey (2006) VR'; Released = '2026-11-10'; Added = '2026-09-17' }
        @{ Id = 'project-zomboid-vr'; Title = 'Project Zomboid VR'; Released = '2026-10-16'; Added = '2026-10-17' }
        @{ Id = 'quake-vr'; Title = 'Quake VR'; Released = '2026-11-16'; Added = '2026-09-03' }
        @{ Id = 'quake-2-vr'; Title = 'Quake 2 VR'; Released = '2026-10-28'; Added = '' }
        @{ Id = 'quake-3-vr'; Title = 'Quake 3 VR'; Released = '2026-02-07'; Added = '' }
        @{ Id = 'r-e-p-o-vr'; Title = 'R.E.P.O. VR'; Released = '2026-07-03'; Added = '' }
        @{ Id = 'raft-vr'; Title = 'Raft VR'; Released = ''; Added = '' }
        @{ Id = 'ratchet-clank-vr'; Title = 'Ratchet & Clank VR'; Released = ''; Added = '' }
        @{ Id = 'ready-or-not-vr'; Title = 'Ready Or Not VR'; Released = '2026-06-15'; Added = '' }
        @{ Id = 'receiver-vr'; Title = 'Receiver VR'; Released = '2020-06-26'; Added = '' }
        @{ Id = 'red-dead-redemption-vr'; Title = 'Red Dead Redemption VR'; Released = '2026-11-24'; Added = '2026-10-08' }
        @{ Id = 'red-faction-vr'; Title = 'Red Faction VR'; Released = '2026-08-29'; Added = '' }
        @{ Id = 'redneck-rampage-vr'; Title = 'Redneck Rampage VR'; Released = '2026-10-31'; Added = '2026-09-11' }
        @{ Id = 'return-to-castle-wolfenstein-vr'; Title = 'Return to Castle Wolfenstein VR'; Released = '2026-10-10'; Added = '2026-10-13' }
        @{ Id = 'richard-burns-rally-vr'; Title = 'Richard Burns Rally VR'; Released = ''; Added = '' }
        @{ Id = 'risk-of-rain-2'; Title = 'Risk of Rain 2'; Released = '2026-12-01'; Added = '' }
        @{ Id = 'road-to-vostok-vr'; Title = 'Road to Vostok VR'; Released = '2026-05-02'; Added = '' }
        @{ Id = 'rustler-vr'; Title = 'Rustler VR'; Released = ''; Added = '2026-10-20' }
        @{ Id = 'saints-row-the-third-vr'; Title = 'Saints Row: The Third VR'; Released = ''; Added = '' }
        @{ Id = 'scrap-mechanic-vr'; Title = 'Scrap Mechanic VR'; Released = '2026-11-18'; Added = '' }
        @{ Id = 'selaco-vr'; Title = 'Selaco VR'; Released = '2025-06-01'; Added = '' }
        @{ Id = 'shadow-warrior-vr'; Title = 'Shadow Warrior VR'; Released = '2026-10-31'; Added = '2026-09-11' }
        @{ Id = 'silent-hill-3-vr'; Title = 'Silent Hill 3 VR'; Released = '2026-09-20'; Added = '2026-09-03' }
        @{ Id = 'sin-episodes-emergence'; Title = 'SiN Episodes: Emergence'; Released = '2026-10-18'; Added = '2026-09-09' }
        @{ Id = 'singularity-vr'; Title = 'Singularity VR'; Released = '2026-08-19'; Added = '' }
        @{ Id = 'slime-rancher-vr'; Title = 'Slime Rancher VR'; Released = '2025-04-12'; Added = '' }
        @{ Id = 'slyders-vr'; Title = 'Slyders VR'; Released = ''; Added = '' }
        @{ Id = 'sons-of-the-forest'; Title = 'Sons of the Forest'; Released = '2026-08-24'; Added = '' }
        @{ Id = 'soma-vr'; Title = 'SOMA VR'; Released = '2026-11-05'; Added = '2026-10-03' }
        @{ Id = 'spec-ops-the-line-vr'; Title = 'Spec Ops: The Line VR'; Released = '2026-11-01'; Added = '2026-10-17' }
        @{ Id = 'spiderman-remastered-spidy-vr'; Title = 'Spider-Man Remastered VR'; Released = '2026-11-25'; Added = '2026-10-08' }
        @{ Id = 'star-wars-episode-i-racer'; Title = 'Star Wars Episode I Racer'; Released = '2026-10-28'; Added = '2026-09-03' }
        @{ Id = 'x-wing-alliance-vr'; Title = 'Star Wars: X-Wing Alliance VR'; Released = '2026-11-02'; Added = '2026-11-17' }
        @{ Id = 'stardew-valley-vr'; Title = 'Stardew Valley VR'; Released = '2026-08-22'; Added = '' }
        @{ Id = 'strife-vr'; Title = 'Strife VR'; Released = '2026-11-25'; Added = '' }
        @{ Id = 'subnautica-vr'; Title = 'Subnautica VR'; Released = '2026-10-15'; Added = '' }
        @{ Id = 'subnautica-below-zero'; Title = 'Subnautica: Below Zero'; Released = '2025-08-15'; Added = '' }
        @{ Id = 'super-mario-3d-world-vr'; Title = 'Super Mario 3D World VR'; Released = '2026-10-11'; Added = '2026-10-03' }
        @{ Id = 'teardown-vr'; Title = 'Teardown VR'; Released = '2026-10-17'; Added = '2026-10-17' }
        @{ Id = 'techtonica-vr'; Title = 'Techtonica VR'; Released = '2024-05-03'; Added = '' }
        @{ Id = 'the-darkness-ii-vr'; Title = 'The Darkness II VR'; Released = '2026-11-09'; Added = '2026-11-11' }
        @{ Id = 'the-witness'; Title = 'The Witness'; Released = '2026-09-01'; Added = '2026-09-08' }
        @{ Id = 'tiny-tinas-wonderlands-vr'; Title = "Tiny Tina's Wonderlands"; Released = '2026-11-10'; Added = '2026-11-11' }
        @{ Id = 'wind-waker-hd-vr'; Title = 'The Legend of Zelda: The Wind Waker HD VR'; Released = '2026-11-21'; Added = '2026-11-17' }
        @{ Id = 'titanfall-2-vr'; Title = 'Titanfall 2 VR'; Released = '2026-09-12'; Added = '2026-09-13' }
        @{ Id = 'tomb-raider-1-vr'; Title = 'Tomb Raider 1 VR'; Released = '2024-10-04'; Added = '' }
        @{ Id = 'tomb-raider-legend-vr'; Title = 'Tomb Raider: Legend VR'; Released = '2026-10-28'; Added = '2026-10-25' }
        @{ Id = 'tormented-souls-vr'; Title = 'Tormented Souls VR'; Released = '2023-06-06'; Added = '' }
        @{ Id = 'total-chaos-vr'; Title = 'Total Chaos VR'; Released = '2025-01-26'; Added = '' }
        @{ Id = 'trombone-champ-vr'; Title = 'Trombone Champ VR'; Released = ''; Added = '' }
        @{ Id = 'tribes-2-vr'; Title = 'Tribes 2 VR'; Released = '2026-09-15'; Added = '2026-09-18' }
        @{ Id = 'turok-vr'; Title = 'Turok VR'; Released = '2026-10-05'; Added = '2026-09-24' }
        @{Id='twisted-tower-vr'; Title='Twisted Tower VR'; Released='2026-10-04'; Added='2026-11-17'}
        @{ Id = 'ultrakill-vr'; Title = 'ULTRAKILL VR'; Released = '2026-11-26'; Added = '' }
        @{ Id = 'unreal-revived-vr'; Title = 'Unreal Revived'; Released = '2026-09-25'; Added = '2026-09-25' }
        @{Id='bloodrush-pcvr'; Title='Until Dawn: Rush of Blood VR'; Released='2026-11-03'; Added='2026-11-17'}
        @{ Id = 'valheim-vr'; Title = 'Valheim VR'; Released = '2026-10-19'; Added = '' }
        @{ Id = 'vampire-bloodlines-vr'; Title = 'Vampire: The Masquerade - Bloodlines VR'; Released = '2026-10-20'; Added = '2026-10-22' }
        @{ Id = 'vampire-hunters-vr'; Title = 'Vampire Hunters VR'; Released = '2026-10-17'; Added = '2026-10-22' }
        @{ Id = 'virtua-cop-2-vr'; Title = 'Virtua Cop 2 VR'; Released = '2026-09-02'; Added = '' }
        @{ Id = 'warhammer-40k-darktide-vr'; Title = 'Warhammer 40K: Darktide VR'; Released = '2026-11-26'; Added = '2026-09-13' }
        @{ Id = 'warhammer-40k-rogue-trader-vr'; Title = 'Warhammer 40K: Rogue Trader VR'; Released = '2026-10-03'; Added = '' }
        @{ Id = 'white-knuckle-vr'; Title = 'White Knuckle VR'; Released = '2026-10-18'; Added = '' }
        @{ Id = 'wolfenstein-3d-vr'; Title = 'Wolfenstein 3D VR'; Released = ''; Added = '' }
        @{ Id = 'wwii-gi-vr'; Title = 'World War II GI VR'; Released = '2026-10-31'; Added = '2026-09-11' }
        @{ Id = 'world-of-warcraft-vr'; Title = 'World of Warcraft VR'; Released = '2024-05-24'; Added = '' }
        @{ Id = 'xiii-remake-vr'; Title = 'XIII Remake VR'; Released = '2026-10-10'; Added = '2026-10-12' }
    )
    Gamepad = @(
        @{ Id = 'granblue-fantasy-relink-vr'; Title = 'Granblue Fantasy: Relink VR'; Released = '2026-10-24'; Added = '2026-12-05' }
        @{ Id = 'kingdoms-of-amalur-re-reckoning-vr'; Title = 'Kingdoms of Amalur: Re-Reckoning VR'; Released = '2026-11-23'; Added = '2026-12-05' }
        @{ Id = 'assassins-creed-iv-black-flag-vr'; Title = "Assassin's Creed IV Black Flag VR"; Released = '2026-11-26'; Added = '2026-12-02' }
        @{Id='witcher-2-vr';Title='The Witcher 2: Assassins of Kings VR';Released='2026-11-19';Added='2026-12-02'}
        @{ Id = 'alba-vr'; Title = 'Alba VR'; Released = '2023-01-03'; Added = '' }
        @{ Id = 'another-crab-s-treasure'; Title = 'Another Crab''s Treasure'; Released = ''; Added = '' }
        @{ Id = 'apollo-justice-ace-attorney-trilogy-vr'; Title = 'Apollo Justice: Ace Attorney Trilogy VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'art-of-rally-vr'; Title = 'Art of Rally VR'; Released = '2026-11-16'; Added = '' }
        @{ Id = 'assassin-s-creed-mirage-vr'; Title = 'Assassin''s Creed Mirage VR'; Released = '2026-01-25'; Added = '' }
        @{ Id = 'assassin-s-creed-odyssey-vr'; Title = 'Assassin''s Creed Odyssey VR'; Released = '2026-01-25'; Added = '' }
        @{ Id = 'assassin-s-creed-valhalla-vr'; Title = 'Assassin''s Creed Valhalla VR'; Released = '2026-01-25'; Added = '' }
        @{ Id = 'astrodogs-vr'; Title = 'Astrodogs VR'; Released = ''; Added = '' }
        @{ Id = 'atomic-heart-vr'; Title = 'Atomic Heart VR'; Released = ''; Added = '' }
        @{ Id = 'avatar-frontiers-of-pandora-vr'; Title = 'Avatar: Frontiers of Pandora VR'; Released = ''; Added = '' }
        @{ Id = 'banjo-kazooie-vr'; Title = 'Banjo-Kazooie VR'; Released = '2026-08-20'; Added = '' }
        @{Id='batman-arkham-knight-vr'; Title='Batman: Arkham Knight VR'; Released='2026-10-18'; Added='2026-11-17'}
        @{ Id = 'blade-of-darkness-vr'; Title = 'Blade of Darkness VR'; Released = '2026-10-17'; Added = '2026-10-03' }
        @{ Id = 'blur-vr'; Title = 'Blur VR'; Released = '2026-11-07'; Added = '2026-10-28' }
        @{ Id = 'bomb-rush-cyberfunk'; Title = 'Bomb Rush Cyberfunk'; Released = '2025-01-24'; Added = '' }
        @{ Id = 'circuit-superstars-vr'; Title = 'Circuit Superstars VR'; Released = '2024-12-30'; Added = '' }
        @{ Id = 'cloudpunk-city-of-ghosts-vr'; Title = 'Cloudpunk: City of Ghosts VR'; Released = '2025-04-20'; Added = '' }
        @{ Id = 'dark-souls-ii-vr'; Title = 'Dark Souls II VR'; Released = ''; Added = '' }
        @{ Id = 'dark-souls-iii-vr'; Title = 'Dark Souls III VR'; Released = ''; Added = '' }
        @{ Id = 'dark-souls-remastered'; Title = 'Dark Souls Remastered'; Released = ''; Added = '' }
        @{ Id = 'days-gone-vr'; Title = 'Days Gone VR'; Released = ''; Added = '' }
        @{ Id = 'death-stranding-vr'; Title = 'Death Stranding VR'; Released = ''; Added = '' }
        @{ Id = 'decimate-drive-vr'; Title = 'Decimate Drive VR'; Released = ''; Added = '' }
        @{ Id = 'descenders-vr'; Title = 'Descenders VR'; Released = '2026-08-11'; Added = '' }
        @{ Id = 'devil-may-cry-5-vr'; Title = 'Devil May Cry 5 VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'diddy-kong-racing-vr'; Title = 'Diddy Kong Racing VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'dinkum-vr'; Title = 'Dinkum VR'; Released = '2026-07-26'; Added = '' }
        @{ Id = 'dino-trauma-vr'; Title = 'Dino Trauma VR'; Released = ''; Added = '' }
        @{ Id = 'doom-eternal-vr'; Title = 'Doom Eternal VR'; Released = ''; Added = '' }
        @{ Id = 'dragons-dogma-2-dd2vr'; Title = 'Dragon''s Dogma 2 VR'; Released = '2026-12-02'; Added = '2026-12-05' }
        @{ Id = 'dragons-dogma-dark-arisen-vr'; Title = 'Dragon''s Dogma: Dark Arisen VR'; Released = '2026-12-01'; Added = '2026-12-05' }
        @{ Id = 'driftwood-vr'; Title = 'Driftwood VR'; Released = '2024-10-15'; Added = '' }
        @{ Id = 'echo-generation-vr'; Title = 'Echo Generation VR'; Released = '2026-11-21'; Added = '2026-11-21' }
        @{ Id = 'echo-generation-2-vr'; Title = 'Echo Generation 2 VR'; Released = '2026-11-21'; Added = '' }
        @{ Id = 'elden-ring-real-vr'; Title = 'Elden Ring'; Released = ''; Added = '' }
        @{ Id = 'f-zero-x-vr'; Title = 'F-Zero X VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'far-cry-4-vr'; Title = 'Far Cry 4 VR'; Released = ''; Added = '' }
        @{ Id = 'far-cry-5-vr'; Title = 'Far Cry 5 VR'; Released = ''; Added = '' }
        @{ Id = 'far-cry-6-vr'; Title = 'Far Cry 6 VR'; Released = ''; Added = '' }
        @{ Id = 'far-cry-new-dawn-vr'; Title = 'Far Cry New Dawn VR'; Released = ''; Added = '' }
        @{ Id = 'far-cry-primal-vr'; Title = 'Far Cry Primal VR'; Released = ''; Added = '' }
        @{ Id = 'ff-vii-rebirth-vr'; Title = 'FF VII Rebirth VR'; Released = ''; Added = '' }
        @{ Id = 'ff-vii-remake-vr'; Title = 'FF VII Remake VR'; Released = ''; Added = '' }
        @{ Id = 'ff7-remake-intergrade-vr'; Title = 'Final Fantasy VII Remake Intergrade VR'; Released = '2026-11-04'; Added = '2026-10-25' }
        @{ Id = 'grid-2019-vr'; Title = 'GRID (2019) VR'; Released = '2026-10-15'; Added = '2026-10-25' }
        @{ Id = 'grid-legends-vr'; Title = 'GRID Legends VR'; Released = '2026-11-02'; Added = '2026-10-25' }
        @{ Id = 'dirt-4-vr'; Title = 'DiRT 4 VR'; Released = '2026-11-22'; Added = '2026-10-25' }
        @{ Id = 'forza-horizon-4-grayhorizon-vr'; Title = 'Forza Horizon 4 VR - GrayHorizon'; Released = '2026-11-26'; Added = '2026-10-24' }
        @{ Id = 'forza-horizon-5-grayhorizon-vr'; Title = 'Forza Horizon 5 VR - GrayHorizon'; Released = '2026-11-26'; Added = '2026-10-24' }
        @{ Id = 'forza-horizon-6-grayhorizon-vr'; Title = 'Forza Horizon 6 VR - GrayHorizon'; Released = '2026-11-26'; Added = '2026-10-24' }
        @{ Id = 'forza-horizon-5-vr'; Title = 'Forza Horizon 5 VR'; Released = '2026-10-18'; Added = '' }
        @{ Id = 'forza-horizon-6-vr'; Title = 'Forza Horizon 6 VR'; Released = '2026-12-03'; Added = '' }
        @{ Id = 'ghost-of-tsushima-vr'; Title = 'Ghost of Tsushima VR'; Released = ''; Added = '' }
        @{ Id = 'ghost-recon-wildlands-vr'; Title = 'Ghost Recon Wildlands VR'; Released = '2026-11-25'; Added = '' }
        @{ Id = 'ghosts-n-goblins-resurrection-vr'; Title = 'Ghosts n Goblins Resurrection VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'ghostwire-tokyo-vr'; Title = 'Ghostwire: Tokyo VR'; Released = ''; Added = '' }
        @{ Id = 'grounded-vr'; Title = 'Grounded VR'; Released = ''; Added = '' }
        @{ Id = 'high-on-life-vr'; Title = 'High on Life VR'; Released = ''; Added = '' }
        @{ Id = 'hogwarts-legacy-vr'; Title = 'Hogwarts Legacy VR'; Released = ''; Added = '' }
        @{ Id = 'hollow-knight-silksong'; Title = 'Hollow Knight Silksong'; Released = ''; Added = '' }
        @{ Id = 'hollow-knight-vr'; Title = 'Hollow Knight VR'; Released = ''; Added = '' }
        @{ Id = 'horizon-chase-turbo'; Title = 'Horizon Chase Turbo'; Released = '2025-04-16'; Added = '' }
        @{ Id = 'horizon-forbidden-west-vr'; Title = 'Horizon Forbidden West VR'; Released = ''; Added = '' }
        @{ Id = 'horizon-zero-dawn-vr'; Title = 'Horizon Zero Dawn VR'; Released = ''; Added = '' }
        @{ Id = 'horizon-zero-dawn-remastered-vr'; Title = 'Horizon Zero Dawn Remastered VR'; Released = ''; Added = '' }
        @{ Id = 'hypogea-vr'; Title = 'Hypogea VR'; Released = ''; Added = '' }
        @{ Id = 'indiana-jones-great-circle-vr'; Title = 'Indiana Jones: Great Circle VR'; Released = ''; Added = '' }
        @{ Id = 'kingdom-come-deliverance-vr'; Title = 'Kingdom Come: Deliverance VR'; Released = '2026-09-26'; Added = '2026-09-21' }
        @{ Id = 'kingdom-come-deliverance-ii-vr'; Title = 'Kingdom Come: Deliverance II VR'; Released = ''; Added = '' }
        @{ Id = 'kunitsu-gami-path-of-the-goddess-vr'; Title = 'Kunitsu-Gami: Path of the Goddess VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'lunistice-vr'; Title = 'Lunistice VR'; Released = '2026-01-30'; Added = '' }
        @{ Id = 'mario-kart-64-vr'; Title = 'Mario Kart 64 VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'mass-effect-2-le-vr'; Title = 'Mass Effect 2 LE VR'; Released = '2026-11-21'; Added = '' }
        @{ Id = 'mass-effect-3-le-vr'; Title = 'Mass Effect 3 LE VR'; Released = '2026-11-21'; Added = '' }
        @{ Id = 'mega-man-star-force-legacy-vr'; Title = 'Mega Man Star Force Legacy VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'mirage-feathers-vr'; Title = 'Mirage Feathers VR'; Released = ''; Added = '' }
        @{ Id = 'mirrors-edge-catalyst-vr'; Title = "Mirror's Edge Catalyst VR"; Released = '2026-10-20'; Added = '2026-10-21' }
        @{ Id = 'monster-hunter-rise-vr'; Title = 'Monster Hunter Rise VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'monster-hunter-stories-3-vr'; Title = 'Monster Hunter Stories 3 VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'monster-hunter-wilds'; Title = 'Monster Hunter Wilds'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'moto-rush-reborn-vr'; Title = 'Moto Rush Reborn VR'; Released = ''; Added = '' }
        @{ Id = 'muck-vr'; Title = 'Muck VR'; Released = '2024-06-28'; Added = '2026-09-07' }
        @{ Id = 'nfsmw-2005-immersion-vr'; Title = 'Need for Speed: Most Wanted (2005) VR – Immersion Pack'; Released = '2026-10-28'; Added = '2026-11-17' }
        @{ Id = 'nfsmw-2005-nexus-vr'; Title = 'Need for Speed: Most Wanted (2005) VR – underskincho'; Released = ''; Added = '2026-11-17' }
        @{ Id = 'nfs-hot-pursuit-remastered-vr'; Title = 'Need for Speed: Hot Pursuit Remastered VR'; Released = '2026-10-11'; Added = '2026-11-19' }
        @{ Id = 'nfsmw-2012-sqofer-vr'; Title = 'Need for Speed: Most Wanted (2012) VR – sqofer'; Released = '2026-10-21'; Added = '2026-11-17' }
        @{ Id = 'new-star-gp-vr'; Title = 'New Star GP VR'; Released = ''; Added = '' }
        @{ Id = 'no-one-lives-forever-2-vr'; Title = 'No One Lives Forever 2 VR'; Released = '2018-02-13'; Added = '' }
        @{ Id = 'nuclear-option-vr'; Title = 'Nuclear Option VR'; Released = '2026-09-09'; Added = '2026-09-03' }
    @{ Id = 'oblivion-2006-vr'; Title = 'Oblivion (2006)'; Released = '2026-10-16'; Added = '2026-09-21' }
        @{ Id = 'onimusha-2-vr'; Title = 'Onimusha 2 VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'ori-blind-forest-vr'; Title = 'Ori and the Blind Forest: Definitive Edition VR'; Released = '2026-11-12'; Added = '2026-11-17' }
        @{ Id = 'outbound-vr'; Title = 'Outbound VR'; Released = '2026-08-29'; Added = '' }
        @{ Id = 'outlast-vr'; Title = 'Outlast VR'; Released = '2026-10-22'; Added = '' }
        @{ Id = 'outlast-2-vr'; Title = 'Outlast 2 VR'; Released = '2026-09-14'; Added = '2026-09-25' }
        @{ Id = 'paperklay-vr'; Title = 'Paperklay VR'; Released = ''; Added = '' }
        @{ Id = 'paranoia-place-vr'; Title = 'Paranoia Place VR'; Released = ''; Added = '' }
        @{ Id = 'persona-5-royal-vr'; Title = 'Persona 5 Royal VR'; Released = '2026-11-05'; Added = '2026-11-17' }
        @{ Id = 'pragmata-vr'; Title = 'Pragmata VR'; Released = '2026-11-23'; Added = '' }
        @{ Id = 'rebel-galaxy-vr'; Title = 'Rebel Galaxy VR'; Released = '2026-08-15'; Added = '' }
        @{ Id = 'retrowave-2-vr'; Title = 'Retrowave 2 VR'; Released = '2026-08-25'; Added = '' }
        @{ Id = 'ring-racers-vr'; Title = 'Ring Racers VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'road-redemption-vr'; Title = 'Road Redemption VR'; Released = '2025-10-05'; Added = '' }
        @{ Id = 'rogue-flight-vr'; Title = 'Rogue Flight VR'; Released = ''; Added = '' }
        @{ Id = 'sayonara-wild-hearts'; Title = 'Sayonara Wild Hearts'; Released = ''; Added = '' }
        @{ Id = 'shenmue-i-ii'; Title = 'Shenmue I & II'; Released = '2026-09-10'; Added = '' }
        @{ Id = 'silent-hill-vr'; Title = 'Silent Hill VR'; Released = ''; Added = '2026-09-03' }
        @{ Id = 'skate-story-vr'; Title = 'Skate Story VR'; Released = ''; Added = '' }
        @{ Id = 'sonic-p-06-vr'; Title = 'Sonic P-06 VR'; Released = '2024-12-11'; Added = '' }
        @{ Id = 'sonic-robo-blast-2-vr'; Title = 'Sonic Robo Blast 2 VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'snowrunner-vr'; Title = 'SnowRunner VR'; Released = '2026-11-11'; Added = '2026-09-09' }
        @{ Id = 'spiderman-2-vr'; Title = 'Spiderman 2 VR'; Released = ''; Added = '' }
        @{ Id = 'spiderman-miles-morales-vr'; Title = 'Spiderman Miles Morales VR'; Released = ''; Added = '' }
        @{ Id = 'spiderman-remastered'; Title = 'Spiderman Remastered'; Released = ''; Added = '' }
        @{ Id = 'star-fox-64-vr'; Title = 'Star Fox 64 VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'star-fox-enhanced-vr'; Title = 'Star Fox Enhanced PCVR'; Released = '2026-11-01'; Added = '2026-10-03' }
        @{ Id = 'star-racer-vr'; Title = 'Star Racer VR'; Released = ''; Added = '' }
        @{ Id = 'star-trucker-vr'; Title = 'Star Trucker VR'; Released = '2026-08-18'; Added = '' }
        @{ Id = 'star-wars-outlaws-vr'; Title = 'Star Wars Outlaws VR'; Released = ''; Added = '' }
        @{ Id = 'starfield-vr'; Title = 'Starfield VR'; Released = '2026-05-05'; Added = '' }
        @{ Id = 'stray-vr'; Title = 'Stray VR'; Released = ''; Added = '' }
        @{ Id = 'street-fighter-6-vr'; Title = 'Street Fighter 6 VR'; Released = '2026-09-12'; Added = '' }
        @{ Id = 'streetdog-bmx-vr'; Title = 'StreetDog BMX VR'; Released = ''; Added = '' }
        @{ Id = 'sunrise-gp-vr'; Title = 'Sunrise GP VR'; Released = ''; Added = '' }
        @{ Id = 'super-mario-64-vr'; Title = 'Super Mario 64 VR'; Released = '2026-08-20'; Added = '' }
        @{ Id = 'the-dark-mod-vr'; Title = 'The Dark Mod VR'; Released = '2022-05-23'; Added = '' }
        @{ Id = 'thehunter-call-of-the-wild-vr'; Title = 'theHunter: Call of the Wild VR'; Released = '2026-09-28'; Added = '' }
        @{ Id = 'thief-2014-vr'; Title = 'Thief (2014) VR'; Released = '2026-09-18'; Added = '2026-09-21' }
        @{ Id = 'tinykin-vr'; Title = 'Tinykin VR'; Released = ''; Added = '' }
        @{ Id = 'tlou-part-i-vr'; Title = 'TLOU Part I VR'; Released = ''; Added = '' }
        @{ Id = 'tlou-part-ii-vr'; Title = 'TLOU Part II VR'; Released = ''; Added = '' }
        @{ Id = 'trackmania-nations-forever'; Title = 'TrackMania Nations Forever'; Released = '2026-11-10'; Added = '2026-09-15' }
        @{ Id = 'trackmania-united-forever'; Title = 'TrackMania United Forever'; Released = '2026-11-10'; Added = '2026-09-15' }
        @{ Id = 'uncharted-legacy-of-thieves-vr'; Title = 'Uncharted: Legacy of Thieves VR'; Released = ''; Added = '' }
        @{ Id = 'unmourned-vr'; Title = 'Unmourned VR'; Released = ''; Added = '' }
        @{ Id = 'watch-dogs-vr'; Title = 'Watch Dogs VR'; Released = ''; Added = '' }
        @{ Id = 'watch-dogs-2-vr'; Title = 'Watch Dogs 2 VR'; Released = ''; Added = '' }
        @{ Id = 'watch-dogs-legion-vr'; Title = 'Watch Dogs Legion VR'; Released = ''; Added = '' }
        @{ Id = 'witcher-3-vr'; Title = 'Witcher 3 VR'; Released = '2026-10-04'; Added = '' }
        @{ Id = 'wreckfest-2-vr'; Title = 'Wreckfest 2 VR'; Released = '2026-10-28'; Added = '2026-10-28' }
        @{ Id = 'wreckfest-vr'; Title = 'Wreckfest VR'; Released = '2026-10-31'; Added = '2026-10-28' }
        @{ Id = 'x4-foundations-vr'; Title = 'X4: Foundations VR'; Released = '2026-11-26'; Added = '2026-10-02' }
        @{ Id = 'yooka-laylee-vr'; Title = 'Yooka-Laylee VR'; Released = '2017-04-18'; Added = '' }
    )
    External = @(
        @{ Id = 'crysis-vr'; Title = 'Crysis VR'; Released = '2026-02-04'; Added = '' }
        @{ Id = 'dolphin-vr-redux'; Title = 'Dolphin VR + ReduX'; Released = ''; Added = '' }
        @{ Id = 'fallout-4-vr'; Title = 'Fallout 4 VR'; Released = '2026-09-13'; Added = '' }
        @{ Id = 'far-cry-vr'; Title = 'Far Cry VR'; Released = '2023-11-21'; Added = '' }
        @{ Id = 'firewatch-vr'; Title = 'Firewatch VR'; Released = ''; Added = '' }
        @{ Id = 'freespace-2-vr'; Title = 'Freespace 2 VR'; Released = '2026-09-11'; Added = '' }
        @{ Id = 'half-life-vr'; Title = 'Half-Life VR'; Released = ''; Added = '' }
        @{ Id = 'half-life-2-vr'; Title = 'Half-Life 2 VR'; Released = ''; Added = '' }
        @{ Id = 'hl2-vr-ep-one'; Title = 'HL2 VR Ep. One'; Released = ''; Added = '' }
        @{ Id = 'hl2-vr-ep-two'; Title = 'HL2 VR Ep. Two'; Released = ''; Added = '' }
        @{ Id = 'halo-ce-vr'; Title = 'Halo CE VR'; Released = '2026-01-10'; Added = '' }
        @{ Id = 'jedi-knight-jedi-academy-vr'; Title = 'Jedi Knight: Jedi Academy VR'; Released = '2024-04-21'; Added = '' }
        @{ Id = 'jedi-knight-jedi-outcast-vr'; Title = 'Jedi Knight: Jedi Outcast VR'; Released = '2024-04-21'; Added = '' }
        @{ Id = 'morrowind-vr'; Title = 'Morrowind VR'; Released = '2026-05-30'; Added = '' }
        @{ Id = 'neon-white-vr'; Title = 'Neon White VR'; Released = ''; Added = '' }
        @{ Id = 'portal-2-community-edition-vr'; Title = 'Portal 2: Community Edition VR'; Released = ''; Added = '' }
        @{ Id = 'receiver-2-vr'; Title = 'Receiver 2 VR'; Released = ''; Added = '' }
        @{ Id = 'resident-evil-2r-vr'; Title = 'Resident Evil 2R VR'; Released = ''; Added = '' }
        @{ Id = 'resident-evil-3r-vr'; Title = 'Resident Evil 3R VR'; Released = ''; Added = '' }
        @{ Id = 'resident-evil-4r-vr'; Title = 'Resident Evil 4R VR'; Released = ''; Added = '' }
        @{ Id = 'resident-evil-7-vr'; Title = 'Resident Evil 7 VR'; Released = ''; Added = '' }
        @{ Id = 're-village-vr'; Title = 'RE Village VR'; Released = ''; Added = '' }
        @{ Id = 're-requiem-vr'; Title = 'RE Requiem VR'; Released = ''; Added = '' }
        @{ Id = 'rpcs3-vr'; Title = 'RPCS3 VR'; Released = '2026-10-02'; Added = '2026-10-03' }
        @{ Id = 'shipbreaker-vr'; Title = 'Shipbreaker VR'; Released = ''; Added = '' }
        @{ Id = 'skyrim-vr'; Title = 'Skyrim VR'; Released = ''; Added = '' }
        @{ Id = 'stanley-parable-vr'; Title = 'Stanley Parable VR'; Released = ''; Added = '' }
        @{ Id = 'star-wars-x-wing-vr'; Title = 'Star Wars: X-Wing VR'; Released = ''; Added = '' }
        @{ Id = 'uevr-deluxe'; Title = 'UEVR Deluxe'; Released = '2026-08-16'; Added = '' }
        @{ Id = 'uuvr-rai-pal'; Title = 'UUVR / Rai Pal'; Released = '2026-07-16'; Added = '' }
        @{ Id = 'vivecraft'; Title = 'Vivecraft'; Released = ''; Added = '' }
    )
}

function ConvertTo-CatalogIndexDate {
    param([AllowNull()]$Value)
    $text = ([string]$Value).Trim()
    if (-not $text) { return $null }
    try {
        return [DateTime]::ParseExact(
            $text,
            'yyyy-MM-dd',
            [System.Globalization.CultureInfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::None)
    } catch {
        return $null
    }
}

function Initialize-CatalogIndex {
    param(
        [object[]]$Motion,
        [object[]]$Gamepad,
        [object[]]$External
    )

    $sourceGroups = [ordered]@{
        Motion   = @($Motion)
        Gamepad  = @($Gamepad)
        External = @($External)
    }
    $sourceByTitle = @{}
    $sourceGroupByTitle = @{}
    $errors = [System.Collections.Generic.List[string]]::new()

    foreach ($groupName in $sourceGroups.Keys) {
        foreach ($game in $sourceGroups[$groupName]) {
            $title = ([string]$game.Title).Trim()
            if (-not $title) {
                $errors.Add("$groupName contains a game without a title.")
                continue
            }
            if ($sourceByTitle.ContainsKey($title)) {
                $errors.Add("Duplicate catalog title: $title")
                continue
            }
            $sourceByTitle[$title] = $game
            $sourceGroupByTitle[$title] = $groupName
        }
    }

    $seenIds = @{}
    $seenTitles = @{}
    foreach ($groupName in $script:CatalogIndexSpec.Keys) {
        foreach ($record in $script:CatalogIndexSpec[$groupName]) {
            $id = ([string]$record.Id).Trim()
            $title = ([string]$record.Title).Trim()
            if ($id -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$') {
                $errors.Add("Invalid stable id '$id' for '$title'.")
            } elseif ($seenIds.ContainsKey($id)) {
                $errors.Add("Duplicate stable id: $id")
            } else {
                $seenIds[$id] = $true
            }
            if (-not $title) {
                $errors.Add("Empty title in $groupName index.")
            } elseif ($seenTitles.ContainsKey($title)) {
                $errors.Add("Duplicate index title: $title")
            } else {
                $seenTitles[$title] = $true
            }
            if (-not $sourceByTitle.ContainsKey($title)) {
                $errors.Add("Index title is missing from Catalog.ps1: $title")
            } elseif ($sourceGroupByTitle[$title] -ne $groupName) {
                $errors.Add("'$title' is indexed as $groupName but defined as $($sourceGroupByTitle[$title]).")
            }
            foreach ($field in @('Released', 'Added')) {
                $stamp = ([string]$record[$field]).Trim()
                if ($stamp -and -not (ConvertTo-CatalogIndexDate $stamp)) {
                    $errors.Add("Invalid $field date '$stamp' for '$title'; use yyyy-MM-dd.")
                }
            }
        }
    }
    foreach ($title in $sourceByTitle.Keys) {
        if (-not $seenTitles.ContainsKey($title)) {
            $errors.Add("Catalog title is missing from CatalogIndex.ps1: $title")
        }
    }

    $global:CatalogIndexErrors = @($errors)
    if ($errors.Count -gt 0) {
        $global:CatalogIndexValid = $false
        Write-Warning ("Catalog index rejected; original order kept. " + ($errors -join ' | '))
        return $null
    }

    $resolved = [ordered]@{ Motion = @(); Gamepad = @(); External = @() }
    $global:CatalogGameById = @{}
    $global:CatalogGameByTitle = @{}
    $globalOrder = 0

    foreach ($groupName in $script:CatalogIndexSpec.Keys) {
        $groupOrder = 0
        foreach ($record in $script:CatalogIndexSpec[$groupName]) {
            $game = $sourceByTitle[[string]$record.Title]
            $released = ConvertTo-CatalogIndexDate $record.Released
            $added = ConvertTo-CatalogIndexDate $record.Added

            $game.Id = [string]$record.Id
            $game.CatalogGroup = $groupName
            $game.CatalogOrder = $globalOrder
            $game.CatalogGroupOrder = $groupOrder
            # Retire the old ambiguous field at runtime. Catalog release dates
            # are for sorting only; update detection must use an exact version,
            # reviewed build stamp, version file or structural proof.
            if ($game -is [System.Collections.IDictionary] -and $game.Contains('ModReleasedAt')) {
                [void]$game.Remove('ModReleasedAt')
            }
            $game.ModReleasedDate = $released
            $game.HubAddedDate = $added
            if ($record.Added) { $game.HubAddedAt = [string]$record.Added }

            $resolved[$groupName] += $game
            $global:CatalogGameById[$game.Id] = $game
            $global:CatalogGameByTitle[$game.Title] = $game
            $globalOrder++
            $groupOrder++
        }
    }

    $global:CatalogIndexValid = $true
    [pscustomobject]@{
        Motion   = @($resolved.Motion)
        Gamepad  = @($resolved.Gamepad)
        External = @($resolved.External)
    }
}

$__catalogIndexResult = Initialize-CatalogIndex -Motion $ownGames -Gamepad $ownGamesGP -External $externalGames
if ($__catalogIndexResult) {
    $ownGames = @($__catalogIndexResult.Motion)
    $ownGamesGP = @($__catalogIndexResult.Gamepad)
    $externalGames = @($__catalogIndexResult.External)
}
Remove-Variable __catalogIndexResult -ErrorAction SilentlyContinue
