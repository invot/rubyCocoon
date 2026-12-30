#!/bin/bash
# Runs the game's checks and test scenes, headless (no windows), serially by default, and prints one line per test:
# "ok" or "FAIL" with the first line that went wrong. Full logs go to build/test_logs/<test>.log. A test that fails is
# run once more before it counts, except after a memory cutoff.
#
#   bash tools/run_tests.sh              everything (runtime depends on scene fixtures)
#   bash tools/run_tests.sh quick        the fast checks only: scripts, data, maps, beasts (under a minute)
#   bash tools/run_tests.sh flow ringedit    just the tests named
#   JOBS=2 bash tools/run_tests.sh       how many run at once (default 1)
#   GODOT=/path/to/godot.exe bash tools/run_tests.sh
#
# Exits 0 when everything passed. The tests (name | Godot arguments | what a pass prints):

TESTS=(
	"journal|-- --scene=journal --save_dir=res://build/journal_test/saves/ --prefs_path=res://build/journal_test/settings.cfg|JOURNAL DONE: 0 problem"
	"journal-touch|--resolution 2400x1080 -- --scene=journal --touch --save_dir=res://build/journal_touch_test/saves/ --prefs_path=res://build/journal_touch_test/settings.cfg|JOURNAL DONE: 0 problem"
	"island-updates|-- --scene=island-updates --save_dir=res://build/island_update_test_saves/|ISLAND UPDATES DONE: 0 problem"
	"island-updates-touch|--resolution 2400x1080 -- --scene=island-updates --touch --save_dir=res://build/island_update_touch_test_saves/|ISLAND UPDATES DONE: 0 problem"
	"shop-paths|-- --scene=shop-paths --save_dir=res://build/shop_paths_saves/|SHOP PATHS DONE: 0 problem"
	"desktop-audit|-- --scene=desktop-audit --prefs_path=res://build/audit/settings.cfg --save_dir=res://build/audit_saves/|DESKTOP AUDIT DONE: 0 problem"
	"desktop-audit-touch|--resolution 2400x1080 -- --scene=desktop-audit --touch --prefs_path=res://build/audit_touch/settings.cfg --save_dir=res://build/audit_touch_saves/|DESKTOP AUDIT DONE: 0 problem"
	"polish|-- --scene=polish --prefs_path=res://build/polish/settings.cfg --save_dir=res://build/polish_saves/|POLISH DONE: 0 problem"
	"polish-touch|--resolution 2400x1080 -- --scene=polish --touch --prefs_path=res://build/polish_touch/settings.cfg --save_dir=res://build/polish_touch_saves/|POLISH DONE: 0 problem"
	"demo|-- --demo --scene=mechanic-lessons --part=dance --save_dir=res://build/demo_test_saves/|MECHANIC LESSONS DONE: 0 problem"
	"demo-touch|--resolution 2400x1080 -- --demo --scene=mechanic-lessons --part=dance --touch --save_dir=res://build/demo_touch_test_saves/|MECHANIC LESSONS DONE: 0 problem"
	"mechanic-lessons|-- --scene=mechanic-lessons --save_dir=res://build/mechanic_lesson_saves/|MECHANIC LESSONS DONE: 0 problem"
	"mechanic-lessons-touch|--resolution 2400x1080 -- --scene=mechanic-lessons --touch --save_dir=res://build/mechanic_lesson_touch_saves/|MECHANIC LESSONS DONE: 0 problem"
	"item-icons|-- --scene=item-icons --prefs_path=res://build/item_icon_test/settings.cfg --save_dir=res://build/item_icon_test_saves/|ITEM ICONS DONE: 0 problem"
	"item-icons-touch|--resolution 2400x1080 -- --scene=item-icons --touch --prefs_path=res://build/item_icon_touch_test/settings.cfg --save_dir=res://build/item_icon_touch_test_saves/|ITEM ICONS DONE: 0 problem"
	"controllers|-- --scene=controllers --prefs_path=res://build/controller_test/settings.cfg --save_dir=res://build/controller_test_saves/|CONTROLLERS DONE: 0 problem"
	"controllers-touch|--resolution 2400x1080 -- --scene=controllers --touch --prefs_path=res://build/controller_touch_test/settings.cfg --save_dir=res://build/controller_touch_test_saves/|CONTROLLERS DONE: 0 problem"
	"weapon-slingshot|-- --scene=weapon-walk --weapon=slingshot --save_dir=res://build/weapon_slingshot_saves/|WEAPON WALK DONE: 0 problem"
	"weapon-boomerang|-- --scene=weapon-walk --weapon=boomerang --save_dir=res://build/weapon_boomerang_saves/|WEAPON WALK DONE: 0 problem"
	"weapon-bat|-- --scene=weapon-walk --weapon=bat --save_dir=res://build/weapon_bat_saves/|WEAPON WALK DONE: 0 problem"
	"weapon-touch|--resolution 2400x1080 -- --scene=weapon-walk --touch --save_dir=res://build/weapon_touch_saves/|WEAPON WALK DONE: 0 problem"
	"sky-courier|-- --scene=sky-courier --save_dir=res://build/courier_test_saves/|SKY COURIER DONE: 0 problem"
	"sky-courier-touch|--resolution 2400x1080 -- --scene=sky-courier --touch --save_dir=res://build/courier_touch_test_saves/|SKY COURIER DONE: 0 problem"
	"bag-limit|-- --scene=bag-limit --save_dir=res://build/bag_limit_tests/|BAG LIMIT DONE: 0 problem"
	"bag-limit-touch|--resolution 2400x1080 -- --scene=bag-limit --touch --save_dir=res://build/bag_limit_touch_tests/|BAG LIMIT DONE: 0 problem"
	"item-chests|-- --scene=item-chests --save_dir=res://build/item_chest_tests/|ITEM CHESTS DONE: 0 problem"
	"bag-actions|-- --scene=bag-actions --save_dir=res://build/bag_actions_tests/|BAG ACTIONS DONE: 0 problem"
	"bag-actions-touch|--resolution 2400x1080 -- --scene=bag-actions --touch --save_dir=res://build/bag_actions_touch_tests/|BAG ACTIONS DONE: 0 problem"
	"video-settings|-- --scene=video-settings --prefs_path=res://build/video_settings_test/settings.cfg --save_dir=res://build/video_settings_saves/|VIDEO SETTINGS DONE: 0 problem"
	"video-settings-touch|--resolution 2400x1080 -- --scene=video-settings --touch --prefs_path=res://build/video_settings_touch_test/settings.cfg --save_dir=res://build/video_settings_touch_saves/|VIDEO SETTINGS DONE: 0 problem"
	"performance|-- --scene=stalls --save_dir=res://build/performance_test_saves/|PERFORMANCE AUDIT DONE: 0 problem"
	"vo-perf-route|-- --scene=vo-perf --verify=1 --report=res://build/perf/vo/route-check.json|VO PERF DONE: 0 problem"
	"vo-shadow-route|-- --scene=vo-perf --verify=1 --shadow_sweep=on,off,on --report=res://build/perf/vo/008/route-check.json --prefs_path=res://build/vo_shadow_test/settings.cfg --save_dir=res://build/vo_shadow_test/saves/|VO PERF DONE: 0 problem"
	"vo-lighting|-- --scene=vo-lighting --verify=1 --report=res://build/perf/vo/008b/route-check.json --prefs_path=res://build/vo_lighting_test/settings.cfg --save_dir=res://build/vo_lighting_test/saves/|VO PERF DONE: 0 problem"
	"vo-alpha|-- --scene=vo-alpha --part=suite --verify=1 --report=res://build/perf/vo/007/route-check.json --prefs_path=res://build/vo_alpha_test/settings.cfg --save_dir=res://build/vo_alpha_test/saves/|VO PERF DONE: 0 problem"
	"vo-alpha-aa|-- --scene=vo-alpha --part=aa --verify=1 --report=res://build/perf/vo/007/aa-check.json --prefs_path=res://build/vo_alpha_aa_test/settings.cfg --save_dir=res://build/vo_alpha_aa_test/saves/|VO PERF DONE: 0 problem"
	"vo-budget|-- --scene=vo-budget --report=res://build/perf/vo/011/test-desktop.json --prefs_path=res://build/vo_budget_test/settings.cfg --save_dir=res://build/vo_budget_test/saves/|VO BUDGET DONE: 0 problem"
	"vo-budget-touch|--resolution 2400x1080 -- --scene=vo-budget --touch --report=res://build/perf/vo/011/test-touch.json --prefs_path=res://build/vo_budget_touch_test/settings.cfg --save_dir=res://build/vo_budget_touch_test/saves/|VO BUDGET DONE: 0 problem"
	"budget-inventory|--script res://tools/check_budget_inventory.gd|BUDGET INVENTORY DONE: 0 problem"
	"vo-gpu-trial|-- --scene=vo-budget --record=1 --trial=suite --report=res://build/perf/vo/011/trial-check.json --prefs_path=res://build/vo_gpu_trial_test/settings.cfg --save_dir=res://build/vo_gpu_trial_test/saves/|VO BUDGET DONE: 0 problem"
	"scenery-lods|--script res://tools/check_scenery_lods.gd|SCENERY LODS DONE: 0 problem"
	"vo-scenery|-- --scene=vo-scenery --verify=1 --part=lod --report=res://build/perf/vo/006/route-check.json|VO PERF DONE: 0 problem"
	"vo-scenery-pads|-- --scene=vo-scenery --verify=1 --part=pads --report=res://build/perf/vo/006/pad-route-check.json|VO PERF DONE: 0 problem"
	"vo-scenery-occlusion|-- --scene=vo-scenery --verify=1 --part=occlusion --report=res://build/perf/vo/006/occlusion-route-check.json|VO PERF DONE: 0 problem"
	"vo-scenery-distance|-- --scene=vo-scenery --verify=1 --part=distance --report=res://build/perf/vo/006/distance-route-check.json|VO PERF DONE: 0 problem"
	"vo-mesh-merger|-- --scene=vo-mesh-merger --verify=1 --report=res://build/perf/vo/006/merger-route-check.json|VO PERF DONE: 0 problem"
	"ground|-- --scene=bake-ground --verify=1 --save_dir=res://build/ground_test_saves/|GROUND BAKE DONE: .*, 0 problem"
	"meshes|-- --scene=bake-meshes --verify=1 --save_dir=res://build/mesh_test_saves/|MESH BAKE DONE: .*, 0 problem"
	"textures|-- --scene=texture-audit --verify=1 --save_dir=res://build/texture_test_saves/|TEXTURE AUDIT DONE: 0 problem"
	"transitions|-- --scene=transitions --passes=1 --save_dir=res://build/transition_test_saves/|TRANSITIONS DONE: 0 problem"
	"hero-maker|-- --scene=creator --save_dir=res://build/creator_test_saves/|HERO MAKER DONE: 0 problem"
	"hero-maker-touch|-- --scene=creator --touch --save_dir=res://build/creator_touch_test_saves/|HERO MAKER DONE: 0 problem"
	"creator-confirm|-- --scene=creator --confirm=1|HERO MAKER DONE: 0 problem"
	"creator-confirm-touch|--resolution 2400x1080 -- --scene=creator --confirm=1 --touch|HERO MAKER DONE: 0 problem"
	"wardrobe|-- --scene=wardrobe --save_dir=res://build/wardrobe_test_saves/|WARDROBE DONE: 0 problem"
	"wardrobe-touch|-- --scene=wardrobe --touch --save_dir=res://build/wardrobe_touch_saves/|WARDROBE DONE: 0 problem"
	"character-easter-eggs|--script res://tools/check_character_easter_eggs.gd|CHARACTER EASTER EGGS DONE: 0 problem"
	"spells|--script res://tools/check_spells.gd|SPELLS DONE: 0 problem"
	"name-easter-eggs|-- --scene=name-easter-eggs --save_dir=res://build/name_easter_eggs/saves/|NAME EASTER EGGS DONE: 0 problem"
	"name-easter-eggs-touch|--resolution 2400x1080 -- --scene=name-easter-eggs --touch --save_dir=res://build/name_easter_eggs_touch/saves/|NAME EASTER EGGS DONE: 0 problem"
	"house-measurements|--script res://tools/bake/bake_house_measurements.gd -- --verify|HOUSE MEASUREMENTS DONE: 0 problem"
	"battle-visuals|--script res://tools/check_battle_visuals.gd|BATTLE VISUALS DONE: 0 problem"
	"battle-stage|-- --scene=battle-stage --setting=coast --save_dir=res://build/battle_stage_saves/|BATTLE STAGE DONE: 0 problem"
	"battle-stage-touch|--resolution 2400x1080 -- --scene=battle-stage --setting=temple_water --touch --save_dir=res://build/battle_stage_touch_saves/|BATTLE STAGE DONE: 0 problem"
	"battle-art|--script res://tools/bake/bake_battle_art.gd -- --verify|BATTLE ART DONE: 0 problem"
	"desert-layout|-- --scene=desert-layout --save_dir=res://build/desert_layout_saves/|DESERT LAYOUT DONE: 0 problem"
	"scaraba-route|-- --scene=scaraba-route --save_dir=res://build/scaraba_route_saves/|SCARABA ROUTE DONE: 0 problem"
"mesa-trail|-- --scene=mesa-trail --save_dir=res://build/mesa_trail_test/saves/ --prefs_path=res://build/mesa_trail_test/settings.cfg|MESA TRAIL DONE: 0 problem"
	"scaraba-return|-- --scene=scaraba-return --save_dir=res://build/scaraba_return_saves/|SCARABA RETURN DONE: 0 problem"
	"riposo|-- --scene=riposo --save_dir=res://build/riposo_saves/|RIPOSO DONE: 0 problem"
	"scaraba-town|-- --scene=scaraba-town --save_dir=res://build/scaraba_town_saves/|SCARABA TOWN DONE: 0 problem"
	"shellhaven-marina|-- --scene=shellhaven-marina --wait=0.3|SHELLHAVEN MARINA DONE: 0 problem"
	"shellhaven-marina-touch|-- --scene=shellhaven-marina --touch --wait=0.3|SHELLHAVEN MARINA DONE: 0 problem"
	"island-towns|-- --scene=island-towns --wait=0.3|ISLAND TOWNS DONE: 0 problem"
	"island-towns-touch|-- --scene=island-towns --touch --wait=0.3|ISLAND TOWNS DONE: 0 problem"
	"kelpwick-tower|-- --scene=kelpwick-tower --wait=0.1|KELPWICK TOWER DONE: 0 problem"
	"kelpwick-tower-touch|--resolution 2400x1080 -- --scene=kelpwick-tower --touch --wait=0.1|KELPWICK TOWER DONE: 0 problem"
	"kelpwick-huts|-- --scene=island-towns --huts=1 --save_dir=res://build/hut_test_saves/|ISLAND TOWNS DONE: 0 problem"
	"kelpwick-huts-touch|-- --scene=island-towns --huts=1 --touch --save_dir=res://build/hut_touch_test_saves/|ISLAND TOWNS DONE: 0 problem"
	"action-icons|-- --scene=action-icons --save_dir=res://build/action_icon_saves/|ACTION ICONS DONE: 0 problem"
	"scripts|--script res://tools/check_scripts.gd|SCRIPTS CHECK DONE: 0 of"
	"pending-requests|--script res://tools/check_pending_requests.gd|PENDING REQUESTS DONE: 0 problem"
	"well|-- --scene=well --save_dir=res://build/well_test/saves/ --prefs_path=res://build/well_test/settings.cfg|WELL DONE: 0 problem"
	"story-revision|-- --scene=story-revision --save_dir=res://build/story_revision/saves/ --prefs_path=res://build/story_revision/settings.cfg|STORY REVISION DONE: 0 problem"
	"story-revision-touch|--resolution 2400x1080 -- --scene=story-revision --touch --save_dir=res://build/story_revision_touch/saves/ --prefs_path=res://build/story_revision_touch/settings.cfg|STORY REVISION DONE: 0 problem"
	"story-films|-- --scene=story-revision --films=1 --save_dir=res://build/story_films/saves/ --prefs_path=res://build/story_films/settings.cfg|STORY FILMS DONE: 0 problem"
	"story-films-touch|--resolution 2400x1080 -- --scene=story-revision --films=1 --touch --save_dir=res://build/story_films_touch/saves/ --prefs_path=res://build/story_films_touch/settings.cfg|STORY FILMS DONE: 0 problem"
	"data|--script res://tools/check_data.gd|DATA CHECK DONE: 0 problem"
	"audio|--script res://tools/check_audio.gd|AUDIO CHECK DONE: 0 problem"
	"maps|--script res://tools/check_maps.gd|MAPS WITH PROBLEMS: 0"
	"terrain|--script res://tools/check_terrain.gd|TERRAIN CHECK DONE: 0 problem"
	"beasts|--script res://tools/check_beasts.gd|BEASTS CHECK DONE: 0 problem"
	"beast-growth|-- --scene=growth --save_dir=res://build/growth_test_saves/|BEAST GROWTH DONE: 0 problem"
	"nature|--script res://tools/check_nature.gd|HEDGE/GRASS CHECK DONE: 0 problem"
	"plant-paving|--script res://tools/check_plant_paving.gd|PLANT PAVING DONE: 0 problem"
	"review-fixes|--script res://tools/check_review_fixes.gd|REVIEW FIXES DONE: 0 problem"
	"egg-sales|--script res://tools/check_egg_sales.gd|EGG SALES DONE: 0 problem"
	"egg-sale-hud|-- --scene=egg-sale-hud|EGG SALE HUD DONE: 0 problem"
	"egg-sale-hud-touch|--resolution 2400x1080 -- --scene=egg-sale-hud --touch|EGG SALE HUD DONE: 0 problem"
	"kennel|--script res://tools/check_kennel.gd|KENNEL DONE: 0 problem"
	"kennel-ui|-- --scene=kennel --touch --verify=1 --wait=0.3|KENNEL UI DONE: 0 problem"
	"mobile-menus|-- --scene=mobile-menus --touch --verify=1 --wait=0.3|MOBILE MENUS DONE: 0 problem"
	"maker|-- --scene=maker --touch --verify=1 --wait=0.3|MAKER TEST DONE: 0 problem"
	"desktop-menus|-- --scene=mobile-menus --verify=1 --wait=0.3|MOBILE MENUS DONE: 0 problem"
	"title-startup|-- --scene=title --saves=0 --verify=1 --save_dir=res://build/title_test_saves/ --wait=0.3|TITLE STARTUP DONE: 0 problem"
	"title-startup-touch|-- --scene=title --touch --saves=0 --verify=1 --save_dir=res://build/title_test_saves/ --wait=0.3|TITLE STARTUP DONE: 0 problem"
	"title-startup-gamepad|-- --scene=title --skip=gamepad --fixture=1 --verify=1 --save_dir=res://build/title_pad_test_saves/ --wait=0.3|TITLE STARTUP DONE: 0 problem"
	"title-startup-mouse|-- --scene=title --skip=mouse --saves=0 --verify=1 --save_dir=res://build/title_test_saves/ --wait=0.3|TITLE STARTUP DONE: 0 problem"
	"title-startup-touch-a|-- --scene=title --touch --skip=touch-a --saves=0 --verify=1 --save_dir=res://build/title_test_saves/ --wait=0.3|TITLE STARTUP DONE: 0 problem"
	"title-startup-natural|-- --scene=title --skip=none --saves=0 --verify=1 --save_dir=res://build/title_test_saves/ --wait=0.3|TITLE STARTUP DONE: 0 problem"
	"intro|-- --scene=intro --verify=1|INTRO TEST DONE: 0 problem"
	"coastal-path|-- --scene=coastal-path --save_dir=res://build/coastal_path_test_saves/|COASTAL PATH DONE: 0 problem"
	"coastal-path-touch|--resolution 2400x1080 -- --scene=coastal-path --touch --save_dir=res://build/coastal_path_touch_test_saves/|COASTAL PATH DONE: 0 problem"
	"intro-touch|--resolution 2400x1080 -- --scene=intro --verify=1 --touch --save_dir=res://build/intro_touch_test_saves/|INTRO TEST DONE: 0 problem"
	"cocoon|-- --scene=cocoon --verify=1 --save_dir=res://build/cocoon_saves/|COCOON DONE: 0 problem"
	"cove-exteriors|--script res://tools/check_cove_exteriors.gd|COVE EXTERIORS DONE: .*0 problem"
	"fences|-- --scene=fences --save_dir=res://build/fence_saves/|FENCES DONE: 0 problem"
	"fences-touch|-- --scene=fences --touch --save_dir=res://build/fence_touch_saves/|FENCES DONE: 0 problem"
	"door-voices|-- --scene=door-voices --verify=1 --save_dir=res://build/door_voice_test_saves/|DOOR BUBBLES DONE: 0 problem"
	"door-voices-touch|--resolution 2400x1080 -- --scene=door-voices --touch --verify=1 --save_dir=res://build/door_voice_touch_saves/|DOOR BUBBLES DONE: 0 problem"
	"cocoon-touch|-- --scene=cocoon --verify=1 --touch --save_dir=res://build/cocoon_touch_saves/|COCOON DONE: 0 problem"
	"rescue|-- --scene=rescue|RESCUE TEST DONE: 0 problem"
	"tidewater-arrival|-- --scene=tidewater-arrival --verify=1|TIDEWATER ARRIVAL DONE: 0 problem"
	"flow|-- --scene=flow --save_dir=res://build/flow_test_saves/ --wait=0.3|FLOW TEST DONE"
	"walk|-- --scene=walk4 --wait=0.3|WALK TEST DONE: 0 problem"
	"diagonal|-- --scene=diagonal --save_dir=res://build/diagonal_test/saves/ --prefs_path=res://build/diagonal_test/settings.cfg|DIAGONAL DONE: 0 problem"
	"diagonal-input|-- --scene=diagonal-input --save_dir=res://build/diagonal_input/saves/ --prefs_path=res://build/diagonal_input/settings.cfg|DIAGONAL INPUT DONE: 0 problem"
	"diagonal-input-touch|--resolution 2400x1080 -- --scene=diagonal-input --touch --save_dir=res://build/diagonal_input_touch/saves/ --prefs_path=res://build/diagonal_input_touch/settings.cfg|DIAGONAL INPUT DONE: 0 problem"
	"diagonal-input-reference|--resolution 1280x720 -- --scene=diagonal-input --touch --reference=1 --save_dir=res://build/diagonal_input_reference/saves/ --prefs_path=res://build/diagonal_input_reference/settings.cfg|DIAGONAL INPUT DONE: 0 problem"
	"diagonal-touch|--resolution 2400x1080 -- --scene=diagonal --touch --save_dir=res://build/diagonal_touch_test/saves/ --prefs_path=res://build/diagonal_touch_test/settings.cfg|DIAGONAL DONE: 0 problem"
	"walk-diagonal-on|-- --scene=walk4 --diagonal_core=1 --wait=0.3|WALK TEST DONE: 0 problem"
	"walk-touch-diagonal-on|--resolution 2400x1080 -- --scene=walk4 --touch --diagonal_core=1 --wait=0.3|WALK TEST DONE: 0 problem"
	"wild-grace-diagonal-on|-- --scene=wild-grace --diagonal_core=1 --wait=0.3|WILD GRACE DONE: 0 problem"
	"flow-diagonal-on|-- --scene=flow --diagonal_core=1 --wait=0.3|FLOW TEST DONE"
	"lessons-diagonal-on|-- --scene=lessons --diagonal_core=1 --wait=0.3|lessons DONE: 0 problem"
	"walk-touch|-- --scene=walk4 --touch --wait=0.3|WALK TEST DONE: 0 problem"
	"battlecmd|-- --scene=battlecmd --touch --wait=0.3|BATTLE COMMANDS DONE: 0 problem"
	"top-bar|-- --scene=top-bar --save_dir=res://build/top_bar_test_saves/|TOP BAR DONE: 0 problem"
	"top-bar-touch|-- --scene=top-bar --touch --save_dir=res://build/top_bar_test_saves/|TOP BAR DONE: 0 problem"
	"battle-focus|-- --scene=battle-focus --wait=0.3 --save_dir=res://build/battle_focus_saves/|BATTLE FOCUS DONE: 0 problem"
	"battle-focus-touch|--resolution 2400x1080 -- --scene=battle-focus --touch --wait=0.3 --save_dir=res://build/battle_focus_saves/|BATTLE FOCUS DONE: 0 problem"
	"battle-focus-wild|-- --scene=battle-focus --wild=1 --wait=0.3 --save_dir=res://build/cinematic_wild_saves/|BATTLE FOCUS DONE: 0 problem"
	"tutorial-sling|-- --scene=tutorial --lesson=sling --auto=1 --save_dir=res://build/cinematic_lesson_saves/|lesson result: won=true"
	"battle-redirect|-- --scene=battle-redirect --wait=0.3 --save_dir=res://build/battle_redirect_saves/|BATTLE REDIRECT DONE: 0 problem"
	"battle-poses|-- --scene=battle-poses --wait=0 --save_dir=res://build/battle_poses_saves/|BATTLE POSES DONE: 0 problem"
	"guest-battle|-- --scene=guest-battle --save_dir=res://build/guest_battle_saves/ --prefs_path=res://build/guest_battle_prefs/settings.cfg|GUEST BATTLE DONE: 0 problem"
	"valkoog|-- --scene=valkoog --save_dir=res://build/valkoog_saves/ --prefs_path=res://build/valkoog_prefs/settings.cfg|VALKOOG DONE: 0 problem"
	"scaraba-after|-- --scene=scaraba-after --save_dir=res://build/scaraba_after_saves/ --prefs_path=res://build/scaraba_after_prefs/settings.cfg|AFTER VALKOOG DONE: 0 problem"
	"church-after|-- --scene=church-after --save_dir=res://build/church_saves/ --prefs_path=res://build/church_prefs/settings.cfg|CHURCH DONE: 0 problem"
	"scaraba-flow|res://tools/check_scaraba_flow.tscn -- --scene=check --save_dir=res://build/scaraba_flow_saves/ --prefs_path=res://build/scaraba_flow_prefs/settings.cfg|SCARABA FLOW DONE: 0 problem"
	"dungeon-stairs|-- --scene=dungeon-stairs --save_dir=res://build/stairs_saves/ --prefs_path=res://build/stairs_prefs/settings.cfg|DUNGEON STAIRS DONE: 0 problem"
	"ringedit|-- --scene=ringedit --touch --wait=0.3|RING EDIT DONE: 0 problem"
	"ring-start|-- --scene=ring-start --battle=1 --save_dir=res://build/ring_start_test_saves/ --wait=0.3|RING START DONE: 0 problem"
	"ring-start-touch|-- --scene=ring-start --touch --battle=1 --save_dir=res://build/ring_start_touch_test_saves/ --wait=0.3|RING START DONE: 0 problem"
	"lessons|-- --scene=lessons --wait=0.3|lessons DONE: 0 problem"
	"coaches|-- --scene=coaches --wait=0.3|coaches DONE: 0 problem"
	"teacher-gates|-- --scene=teacher-gates --save_dir=res://build/teacher_gates_saves/|TEACHER GATES DONE: 0 problem"
	"wild-grace|-- --scene=wild-grace --wait=0.3|WILD GRACE DONE: 0 problem"
	"beast-turn|-- --scene=beast-turn --wait=0.3|BEAST TURN DONE: 0 problem"
	"trainer-actions|-- --scene=trainer-actions --save_dir=res://build/trainer_actions_saves/ --prefs_path=res://build/trainer_actions_prefs/settings.cfg|TRAINER ACTIONS DONE: 0 problem"
	"building-fade|-- --scene=building-fade --wait=0.3|BUILDING FADE DONE: 0 problem"
	"exteriors|-- --scene=exteriors --wait=0.3|EXTERIORS DONE: .* building(s), 0 problem"
	"arena-entry|-- --scene=arena-entry --wait=0.3|ARENA ENTRY DONE: 0 problem"
	"arena-ladder|-- --scene=arena-ladder --touch --verify=1 --wait=0.3|ARENA LADDER DONE: 0 problem"
	"mascot|-- --scene=mascot --wait=0.3|MASCOT TEST DONE: 0 problem"
	"waterfront|-- --scene=waterfront --wait=0.3|WATERFRONT DONE: 0 problem"
	"dustwell|-- --scene=dustwell --wait=0.3|DUSTWELL DONE: 0 problem"
	"gravenmoor|-- --scene=gravenmoor --save_dir=res://build/gravenmoor_test_saves/|GRAVENMOOR DONE: 0 problem"
	"gravenmoor-touch|--resolution 2400x1080 -- --scene=gravenmoor --touch --save_dir=res://build/gravenmoor_touch_test_saves/|GRAVENMOOR DONE: 0 problem"
	"tidewater-layout|--script res://tools/check_tidewater_layout.gd|TIDEWATER LAYOUT DONE: 0 problem"
	"maps-built|-- --scene=maps --wait=0.3|MAP TOUR DONE: .*, 0 porch"
	"phone-pose|--script res://tools/check_phone_pose.gd|PHONE POSE DONE: 0 problem"
	"phone|-- --scene=phone --wait=0.3|PHONE TEST DONE: 0 problem"
	"counter-phones|-- --scene=counter-phones --wait=0.3|COUNTER PHONES DONE: 0 problem"
	"counter-phones-touch|-- --scene=counter-phones --touch --wait=0.3|COUNTER PHONES DONE: 0 problem"
	"phone-save|-- --scene=phone-save --save_dir=res://build/phone_save_tests/ --wait=0.3|PHONE SAVE DONE: 0 problem"
	"phone-save-touch|-- --scene=phone-save --touch --save_dir=res://build/phone_save_touch_tests/ --wait=0.3|PHONE SAVE DONE: 0 problem"
	"speech|-- --scene=speech --save_dir=res://build/speech_test_saves/|SPEECH DONE: 0 problem"
	"speech-touch|--resolution 2400x1080 -- --scene=speech --touch --save_dir=res://build/speech_touch_test_saves/|SPEECH DONE: 0 problem"
	"save-ui|-- --scene=saveui --save_dir=res://build/save_ui_saves/ --wait=0.3|SAVE UI TEST DONE: 0 problem"
	"save-ui-touch|-- --scene=saveui --touch --save_dir=res://build/save_ui_touch_saves/ --wait=0.3|SAVE UI TEST DONE: 0 problem"
	"doorway|-- --scene=doorway --wait=0.3|DOORWAY TEST DONE: 0 problem"
	"shelf-doors|-- --scene=shelf-doors --save_dir=res://build/shelf_test/saves/ --prefs_path=res://build/shelf_test/settings.cfg|SHELF DOORS DONE: 0 problem"
	"shelf-doors-touch|--resolution 2400x1080 -- --scene=shelf-doors --touch --save_dir=res://build/shelf_touch_test/saves/ --prefs_path=res://build/shelf_touch_test/settings.cfg|SHELF DOORS DONE: 0 problem"
	"temple-water|-- --scene=guardian --temple=water --wait=0.3|GUARDIAN water: captured true"
	"tides-walk|-- --scene=tides-walk|TIDES WALK DONE: 0 problem"
	"temple-air|-- --scene=guardian --temple=air --wait=0.3|GUARDIAN air: captured true"
	"temple-fire|-- --scene=guardian --temple=fire --wait=0.3|GUARDIAN fire: captured true"
	"temple-earth|-- --scene=guardian --temple=earth --wait=0.3|GUARDIAN earth: captured true"
	"temple-ghost|-- --scene=guardian --temple=ghost --wait=0.3|GUARDIAN ghost: captured true"
)
QUICK="scripts data maps beasts"
## what in a test's log fails it whatever else it printed: a script error, or a model, texture or sound missing
BAD="SCRIPT ERROR|Error calling deferred method|Failed loading resource|Resource file not found|Cannot open file|asset missing|model missing|GUARD MEMORY|GUARD TIMEOUT"

cd "$(dirname "$0")/.." || exit 2
GODOT="${GODOT:-$(python tools/godot_toolchain.py)}"
JOBS="${JOBS:-1}"
LOGS="${TEST_LOG_DIR:-build/test_logs}"
mkdir -p "$LOGS"
rm -f "$LOGS"/*.log "$LOGS"/*.result

want=()
if [ "$1" = "quick" ]; then
	want=($QUICK)
elif [ $# -gt 0 ]; then
	want=("$@")
fi

# one test: run it (and once more if it fails), write "<status>|<seconds>|<detail>" to its .result
run_one() {
	local name="$1" args="$2" pass="$3" log="$LOGS/$1.log" start=$SECONDS status="FAIL" detail="" try code
	# Scripts and legacy scenarios also get isolated defaults. Explicit per-test overrides win.
	[[ " $args " != *" -- "* ]] && args="$args --"
	[[ "$args" != *"--save_dir="* ]] && args="$args --save_dir=res://build/test_saves/$name/"
	[[ "$args" != *"--prefs_path="* ]] && args="$args --prefs_path=res://build/test_prefs/$name/settings.cfg"
	for try in 1 2; do
		# shellcheck disable=SC2086
		python tools/run_guarded.py --timeout 900 -- "$GODOT" --headless --path . $args > "$log" 2>&1
		code=$?
		# (a missing model, texture or sound counts as a failure too)
		if [ "$code" = 0 ] && grep -q "$pass" "$log" && ! grep -qE "$BAD" "$log"; then
			status="ok"
			[ "$try" = 2 ] && detail="(passed on the second try)"
			break
		fi
		# A memory cutoff must not immediately launch the same failing test again.
		[ "$code" = 125 ] && break
	done
	if [ "$status" = "FAIL" ]; then
		detail=$(grep -E "$BAD|FAIL|problem|captured false|Error" "$log" | grep -v "0 problem" | head -n1 | cut -c1-160)
		[ -z "$detail" ] && detail="didn't print \"$pass\""
	fi
	echo "$status|$((SECONDS - start))|$detail" > "$LOGS/$name.result"
}

names=()
started=$SECONDS
for t in "${TESTS[@]}"; do
	IFS='|' read -r name args pass <<< "$t"
	if [ ${#want[@]} -gt 0 ] && [[ ! " ${want[*]} " =~ " $name " ]]; then
		continue
	fi
	names+=("$name")
	while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do
		wait -n
	done
	run_one "$name" "$args" "$pass" &
done
wait

failed=0
for name in "${names[@]}"; do
	IFS='|' read -r status secs detail < "$LOGS/$name.result"
	if [ "$status" = "ok" ]; then
		printf "ok    %-13s %4ss %s\n" "$name" "$secs" "$detail"
	else
		failed=$((failed + 1))
		printf "FAIL  %-13s %4ss %s  (log: %s)\n" "$name" "$secs" "$detail" "$LOGS/$name.log"
	fi
done
took=$((SECONDS - started))
if [ "$failed" = 0 ]; then
	echo "ALL ${#names[@]} PASSED in $((took / 60))m$((took % 60))s"
else
	echo "$failed OF ${#names[@]} FAILED in $((took / 60))m$((took % 60))s"
fi
[ "$failed" = 0 ]
