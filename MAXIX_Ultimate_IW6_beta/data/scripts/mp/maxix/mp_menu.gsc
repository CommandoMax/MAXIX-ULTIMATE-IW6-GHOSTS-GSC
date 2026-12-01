/*
    MAXIX ULTIMATE IW6 - AlterWare PC MP
    Version: beta - Restart-Safe HUD / 10 Colored Classes / LUI Custom Rank 999 / Full Arsenal

    Updates (beta):
      - Fixed LUI clcState=4 error & extended Colored Custom Classes to ALL 10 slots (1..6 + Equip. sup. 1..4)
        with new Gold & Red and Cyber palettes + Unlock All Class Slots.
      - Fixed menu text vanishing on match restart / flush (proper cache reset, threshold 45, game_ended cleanup,
        fast_restart purge, .archived=false / .hideWhenInMenu=true, HUD integrity auto-heal & Refresh Menu HUD).
      - Fixed Custom Rank (e.g. 999) via companion LUI module (data/ui_scripts/maxix_ui/__init__.lua) + respawn re-apply.
      - Fixed GSC audit issues: Aimbot FFA support + spectator filter, 20Hz tick, game_ended endons on loops,
        weapon page cursor reset bug, true aimassist restore, full ammo on Armory weapons, self.pers array fix.
      - Added new modules:
        * SELF -> FUN & POWERS (Super Soldier, Invisibility, No Target, Exo Jetpack, Multi-Jump, Player Clone, All Perks)
        * WEAPONS -> SPECIAL WEAPON MODS (Explosive Bullets, Teleport Gun, Bottomless Clip, Drop Weapon, Jugg/Launcher Weapons)
        * COMBAT -> ESP / WALLHACK & CHEATS (Real IW6 Oracle Wallhack Outlines, Constant UAV Radar, One-Shot Kill)
        * MATCH -> TIME & LOBBY FUN (Slow-Mo/Turbo Timescale, Unlimited Time/Score, Teleport/Kill/Freeze All Enemies, K.E.M. Strike)
        * VISUALS -> PRO VISUALS (FOV 110/120, Fullbright, Gun Offset)
*/

#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

init()
{
    // En mode Extinction / Aliens, laisser data/scripts/mp/aliens/maxix_alien.gsc prendre le relais
    if (getDvar("g_gametype") == "aliens")
    {
        return;
    }

    if (isDefined(level.maxix_ultimate_loaded))
    {
        return;
    }

    level.maxix_ultimate_loaded = true;
    level.maxix_ultimate_version = "beta";

    // MAXIX policy: keep sv_cheats enabled for the full lifetime of this server script.
    SetDvar("sv_cheats", 1);
    level thread maxix_keep_sv_cheats_active();
    level thread maxix_watch_game_end();
    if (!isDefined(level.maxix_models_precached))
    {
        precacheModel("test_sphere_silver");
        precacheModel("test_sphere_redchrome");
        level.maxix_models_precached = true;
    }
    level thread maxix_player_connect_loop();
}

maxix_watch_game_end()
{
    level waittill("game_ended");

    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            player = level.players[i];
            if (!isDefined(player)) continue;
            player.maxix_menu_open = false;
            player maxix_destroy_welcome_banner();
            player maxix_destroy_hud();
        }
    }

    if (isDefined(level.maxix_overflow_anchor))
    {
        level.maxix_overflow_anchor clearAllTextAfterHudElem();
        level.maxix_overflow_anchor destroyElem();
        level.maxix_overflow_anchor = undefined;
    }
    level.maxix_string_table = [];
    level.maxix_overflow_flushing = false;
}

maxix_keep_sv_cheats_active()
{
    level endon("game_ended");

    for (;;)
    {
        if (GetDvarInt("sv_cheats") != 1)
            SetDvar("sv_cheats", 1);
        wait 1.0;
    }
}

maxix_player_connect_loop()
{
    level endon("game_ended");

    // Attache immédiatement les joueurs déjà présents (utile après fast_restart)
    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            existing = level.players[i];
            if (isDefined(existing) && (!isDefined(existing.maxix_lifecycle_started) || !existing.maxix_lifecycle_started))
            {
                existing.maxix_lifecycle_started = true;
                existing thread maxix_player_lifecycle();
            }
        }
    }

    for (;;)
    {
        level waittill("connected", player);
        if (isDefined(player) && (!isDefined(player.maxix_lifecycle_started) || !player.maxix_lifecycle_started))
        {
            player.maxix_lifecycle_started = true;
            player thread maxix_player_lifecycle();
        }
    }
}

maxix_player_lifecycle()
{
    self endon("disconnect");
    level endon("game_ended");

    if (!self isHost())
    {
        return;
    }

    self.maxix_menu_open = false;
    self.maxix_menu_page = "main";
    self.maxix_menu_cursor = 0;
    self.maxix_input_started = false;
    self.maxix_welcome_shown = false;
    self.maxix_prematch_handled = false;
    self.maxix_hud_ready = false;

    self.maxix_original_thirdperson = getDvarInt("camera_thirdPerson");
    self.maxix_original_drawgun = getDvarInt("cg_drawGun");
    self.maxix_original_fov = getDvarInt("cg_fov");
    self.maxix_original_compass = getDvar("compass");
    self.maxix_original_crosshair = getDvar("cg_drawCrosshair");
    self.maxix_original_friendly_names = getDvar("cg_drawFriendlyNames");
    self.maxix_original_damage_direction = getDvar("cg_drawDamageDirection");
    self.maxix_original_enemy_compass = getDvar("bg_compassShowEnemies");
    self.maxix_infinite_ammo_active = false;
    self.maxix_jump_allowed = true;
    self.maxix_sprint_allowed = true;
    self.maxix_ads_allowed = true;
    self.maxix_player_page = 0;
    self.maxix_weapon_page = 0;
    self.maxix_weapon_catalog_page = 0;
    self.maxix_weapon_targets = [];
    self.maxix_weapon_menu_map = [];
    self.maxix_weapon_catalog_targets = [];
    self.maxix_weapon_catalog_map = [];
    self.maxix_player_targets = [];
    self.maxix_player_menu_map = [];
    self.maxix_selected_player = undefined;
    self.maxix_player_weapon_page = 0;
    self.maxix_player_weapon_targets = [];
    self.maxix_player_weapon_map = [];
    self.maxix_player_loadout_parent = "player_actions";
    self.maxix_player_loadout_parent_cursor = 10;
    self.maxix_match_rule_dvars = [];

    // Expanded module state.
    self.maxix_dvar_originals = [];
    self.maxix_dvar_touched = [];
    self.maxix_loadout_saved = false;
    self.maxix_loadout_weapons = [];
    self.maxix_loadout_clip = [];
    self.maxix_loadout_stock = [];
    self.maxix_loadout_current = "none";
    self.maxix_weapon_switch_disabled = false;
    self.maxix_position_saved = false;
    self.maxix_saved_origin = undefined;
    self.maxix_world_entities = [];
    self.maxix_thermal_active = false;

    // Entity / vehicle browser state. References are refreshed on demand,
    // not every HUD redraw, to keep frame-time and configstring use stable.
    self.maxix_entity_targets = [];
    self.maxix_entity_page = 0;
    self.maxix_entity_menu_map = [];
    self.maxix_selected_entity = undefined;
    self.maxix_vehicle_targets = [];
    self.maxix_vehicle_page = 0;
    self.maxix_vehicle_menu_map = [];
    self.maxix_selected_vehicle = undefined;
    self.maxix_vehicle_spawner_targets = [];
    self.maxix_vehicle_spawner_page = 0;
    self.maxix_vehicle_spawner_menu_map = [];
    self.maxix_selected_vehicle_spawner = undefined;
    self.maxix_vehicle_node_targets = [];
    self.maxix_vehicle_node_page = 0;
    self.maxix_vehicle_node_menu_map = [];
    self.maxix_selected_vehicle_node = undefined;

    // Advanced module state. Original Dvar strings are retained for exact restoration.
    self.maxix_perk_flags = [];
    self.maxix_vision_mode = "base";
    self.maxix_combat_bullet_damage = false;
    self.maxix_combat_explosion_radius = false;
    self.maxix_combat_penetration = false;
    self.maxix_combat_knockback = false;
    self.maxix_original_bullet_expl_damage = getDvar("bg_bulletExplDmgFactor");
    self.maxix_original_bullet_expl_radius = getDvar("bg_bulletExplRadius");
    self.maxix_original_surface_penetration = getDvar("bg_surfacePenetration");
    self.maxix_original_knockback = getDvar("g_knockback");
    self.maxix_original_gravity = getDvar("g_gravity");
    self.maxix_gravity_active = false;
    self.maxix_speed_scale_active = false;
    self.maxix_health_overdrive = false;
    self.maxix_original_maxhealth = undefined;

    // v5.0.0 Aim + profile progression state.
    self.maxix_aimbot_active = false;
    self.maxix_aimbot_ads_only = true;
    self.maxix_aimbot_target_mode = "head";
    self.maxix_aimbot_fov = 30;
    self.maxix_aimbot_style = "legit";
    self.maxix_aimbot_target_filter = "all";
    self.maxix_aimbot_priority = "crosshair";
    self.maxix_aimbot_activation = "ads";
    self.maxix_aimbot_smoothing = 0.18;
    self.maxix_aimbot_locked_target = undefined;
    self.maxix_custom_prestige_source = "prestige";
    self.maxix_bot_spawn_team = "auto";
    self.maxix_aimassist_enabled = getDvarInt("aimassist_enabled");
    self.maxix_original_aimassist_enabled = self.maxix_aimassist_enabled;
    self.maxix_invisible_active = false;
    self.maxix_notarget_active = false;
    self.maxix_jetpack_active = false;
    self.maxix_multijump_active = false;
    self.maxix_explosive_bullets_active = false;
    self.maxix_teleport_gun_active = false;
    self.maxix_bottomless_clip_active = false;
    self.maxix_esp_mode = "off";
    self.maxix_esp_color = 1;
    self.maxix_uav_active = false;
    self.maxix_oneshot_active = false;
    self.maxix_enemies_frozen = false;
    self.maxix_original_fullbright = getDvarInt("r_fullbright");
    self.maxix_original_gun_x = getDvar("cg_gun_x");
    self.maxix_laser_active = (getDvarInt("cg_laserForceOn") == 1);
    self.maxix_super_melee_active = false;
    self.maxix_moon_mode_active = false;
    self.maxix_norecoil_active = false;
    self.maxix_killaura_active = false;
    self.maxix_rocket_gun_active = false;
    self.maxix_grenade_gun_active = false;

    // Preferences permanentes (STATSGROUP_COMMON -> survit aux redemarrages complets et mises a jour)
    self.maxix_lang = "en";
    self.maxix_menu_theme = "orange";
    self.maxix_theme_rainbow_active = false;
    self.maxix_theme_rainbow_loop_active = false;
    self.maxix_saved_alien_tid = 0;
    self.maxix_saved_class_mode = "";
    self.maxix_profile_snapshot_saved = false;
    self.maxix_profile_snapshot = undefined;
    self.maxix_profile_xp_original = undefined;
    self.maxix_custom_prestige_value = 0;
    self.maxix_custom_rank_value = 1;
    self.maxix_custom_xp_value = 0;
    self.maxix_custom_jump_value = 160;
    self.maxix_numeric_step = 1;
    self.maxix_visual_prestige_value = undefined;
    self.maxix_visual_rank_value = undefined;
    self maxix_load_persistent_prefs();
    self.maxix_player_list_cursor = 1;
    self.maxix_player_filter = "players_all";
    self.maxix_player_list_parent = "players";
    self.maxix_player_list_parent_cursor = 0;
    self.maxix_player_group = "players_all";
    self.maxix_player_group_parent = "players";
    self.maxix_player_group_parent_cursor = 3;

    // Core player abilities (server-side IW6 player methods / tracked Dvars).
    self.maxix_godmode_active = false;
    self.maxix_autoheal_active = false;
    self.maxix_noclip_active = false;
    self.maxix_ufo_active = false;
    self.maxix_jump_height_active = false;

    self.maxix_killstreak_page = 0;
    self.maxix_global_bot_flags = [];
    self.maxix_player_armory_parent = "player_actions3";
    self.maxix_player_armory_parent_cursor = 5;
    self.maxix_killstreak_targets = [];
    self.maxix_killstreak_menu_map = [];
    self.maxix_match_limits_captured = false;
    self.maxix_original_score_limit = "";
    self.maxix_original_time_limit = "";

    // MAXIX Full Edition catalog / engine state.
    self.maxix_fx_catalog_page = 0;
    self.maxix_fx_targets = [];
    self.maxix_fx_menu_map = [];
    self.maxix_audio_catalog_page = 0;
    self.maxix_audio_targets = [];
    self.maxix_audio_menu_map = [];
    self.maxix_selected_dvar = "";
    self.maxix_dvar_group = "";
    self.maxix_dvar_page = 0;
    self.maxix_dvar_targets = [];
    self.maxix_dvar_menu_map = [];
    self.maxix_weapon_stats_target = "";

    for (;;)
    {
        self waittill("spawned_player");

        // Déblocage immédiat pendant le décompte d'avant-match
        if (!self.maxix_prematch_handled)
        {
            self.maxix_prematch_handled = true;
            self thread maxix_prematch_unfreeze();
        }

        wait 0.20;

        // Initialise l'ancre anti-overflow après les chaînes natives de la map
        maxix_init_overflow_fix();

        // Ré-applique le rang/prestige MAXIX après _rank.gsc::onPlayerSpawned
        // (en match privé, _rank.gsc remet sinon self.pers["rankxp"] à 0 à chaque respawn)
        self maxix_restore_session_rank_on_spawn();

        // Ré-applique les états persistants par vie si actifs
        if (isDefined(self.maxix_invisible_active) && self.maxix_invisible_active)
            self Hide();
        if (isDefined(self.maxix_notarget_active) && self.maxix_notarget_active)
            self.ignoreme = true;
        if (isDefined(self.maxix_uav_active) && self.maxix_uav_active)
            self.hasRadar = true;

        if (!isDefined(self.maxix_original_maxhealth) && isDefined(self.maxhealth))
            self.maxix_original_maxhealth = self.maxhealth;
        if (!isDefined(self.maxix_original_speed_scale))
        {
            if (isDefined(self.moveSpeedScaler)) self.maxix_original_speed_scale = self.moveSpeedScaler;
            else self.maxix_original_speed_scale = 1.0;
        }
        if (!isDefined(level.maxix_fx_marker)) level.maxix_fx_marker = loadfx("fx/misc/flare_ambient");
        if (!isDefined(level.maxix_fx_green)) level.maxix_fx_green = loadfx("fx/misc/flare_ambient_green");
        if (!isDefined(level.maxix_fx_smoke)) level.maxix_fx_smoke = loadfx("fx/fire/firelp_barrel_pm_cheap");
        if (!isDefined(level.maxix_fx_impact)) level.maxix_fx_impact = loadfx("fx/impacts/large_metalhit_1");

        if (!self.maxix_input_started)
        {
            self.maxix_input_started = true;
            self thread maxix_input_loop();
        }

        if (!self.maxix_welcome_shown)
        {
            self.maxix_welcome_shown = true;
            self thread maxix_show_welcome_banner();
        }
    }
}

/* --------------------- OVERFLOW PROTECTION ENGINE ---------------------- */

maxix_init_overflow_fix()
{
    if (isDefined(level.maxix_overflow_anchor))
    {
        return;
    }

    level.maxix_overflow_anchor = createServerFontString("default", 1.5);
    level.maxix_overflow_anchor.archived = false;
    level.maxix_overflow_anchor.alpha = 0;
    level.maxix_overflow_anchor setText("maxix_anchor");

    // Purge les éventuelles chaînes MAXIX restantes d'une partie précédente (ex: fast_restart)
    level.maxix_overflow_anchor clearAllTextAfterHudElem();

    level.maxix_string_table = [];
    level.maxix_overflow_flushing = false;
}

maxix_release_flush_guard()
{
    level endon("game_ended");
    wait 0.05;
    level.maxix_overflow_flushing = false;
}

maxix_has_cached_string(text)
{
    if (!isDefined(level.maxix_string_table))
    {
        return false;
    }

    for (i = 0; i < level.maxix_string_table.size; i++)
    {
        if (level.maxix_string_table[i] == text)
        {
            return true;
        }
    }
    return false;
}

maxix_register_string(element, text, force)
{
    if (!isDefined(element) || !isDefined(text) || text == "")
    {
        return;
    }

    if (!isDefined(force))
        force = false;

    if (!isDefined(level.maxix_string_table))
    {
        level.maxix_string_table = [];
    }

    if (!force && isDefined(element.maxix_safe_text) && element.maxix_safe_text == text)
        return;

    if (!maxix_has_cached_string(text))
        level.maxix_string_table[level.maxix_string_table.size] = text;

    element.maxix_safe_text = text;
    element setText(text);
}

maxix_reset_hud_text_caches()
{
    if (isDefined(self.maxix_brand)) self.maxix_brand.maxix_safe_text = undefined;
    if (isDefined(self.maxix_nav_title)) self.maxix_nav_title.maxix_safe_text = undefined;
    if (isDefined(self.maxix_option_title)) self.maxix_option_title.maxix_safe_text = undefined;
    if (isDefined(self.maxix_controls)) self.maxix_controls.maxix_safe_text = undefined;
    if (isDefined(self.maxix_nav_text)) self.maxix_nav_text.maxix_safe_text = undefined;
    if (isDefined(self.maxix_option_text)) self.maxix_option_text.maxix_safe_text = undefined;
    if (isDefined(self.maxix_status)) self.maxix_status.maxix_safe_text = undefined;
}

maxix_reapply_active_hud_texts(skip_elem)
{
    if (!isDefined(self.maxix_hud_ready) || !self.maxix_hud_ready)
    {
        return;
    }

    // Ré-enregistre DE FORCE les 7 textes actifs du menu après un flush ou rafraîchissement
    if (isDefined(self.maxix_brand) && (!isDefined(skip_elem) || self.maxix_brand != skip_elem) && isDefined(self.maxix_brand_str))
        maxix_register_string(self.maxix_brand, self.maxix_brand_str, true);
    if (isDefined(self.maxix_nav_title) && (!isDefined(skip_elem) || self.maxix_nav_title != skip_elem) && isDefined(self.maxix_nav_title_str))
        maxix_register_string(self.maxix_nav_title, self.maxix_nav_title_str, true);
    if (isDefined(self.maxix_controls) && (!isDefined(skip_elem) || self.maxix_controls != skip_elem) && isDefined(self.maxix_controls_str))
        maxix_register_string(self.maxix_controls, self.maxix_controls_str, true);
    if (isDefined(self.maxix_nav_text) && (!isDefined(skip_elem) || self.maxix_nav_text != skip_elem) && isDefined(self.maxix_last_nav_text))
        maxix_register_string(self.maxix_nav_text, self.maxix_last_nav_text, true);
    if (isDefined(self.maxix_option_title) && (!isDefined(skip_elem) || self.maxix_option_title != skip_elem) && isDefined(self.maxix_last_option_title))
        maxix_register_string(self.maxix_option_title, self.maxix_last_option_title, true);
    if (isDefined(self.maxix_option_text) && (!isDefined(skip_elem) || self.maxix_option_text != skip_elem) && isDefined(self.maxix_last_option_text))
        maxix_register_string(self.maxix_option_text, self.maxix_last_option_text, true);
    if (isDefined(self.maxix_status) && (!isDefined(skip_elem) || self.maxix_status != skip_elem) && isDefined(self.maxix_last_status_text))
        maxix_register_string(self.maxix_status, self.maxix_last_status_text, true);
}

maxix_flush_overflow(skip_elem)
{
    if (!isDefined(level.maxix_overflow_anchor))
    {
        return;
    }

    if (isDefined(level.maxix_overflow_flushing) && level.maxix_overflow_flushing)
    {
        return;
    }

    level.maxix_overflow_flushing = true;
    level thread maxix_release_flush_guard();

    // Purge propre + réinitialisation réelle du cache et de tous les éléments HUD
    level.maxix_overflow_anchor clearAllTextAfterHudElem();
    level.maxix_string_table = [];

    if (isDefined(skip_elem))
        skip_elem.maxix_safe_text = undefined;

    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            player = level.players[i];
            if (!isDefined(player)) continue;
            player maxix_reset_hud_text_caches();
            player maxix_reapply_active_hud_texts(skip_elem);
        }
    }
    else
    {
        self maxix_reset_hud_text_caches();
        self maxix_reapply_active_hud_texts(skip_elem);
    }
}

maxix_set_safe_text(element, text)
{
    if (!isDefined(element) || !isDefined(text) || text == "")
    {
        return;
    }

    if (!isDefined(level.maxix_overflow_anchor))
    {
        maxix_init_overflow_fix();
    }

    flushed = false;
    if (!maxix_has_cached_string(text))
    {
        // Seuil confortable à 45 chaînes uniques (évite les purges constantes toutes les 2 actions)
        if (level.maxix_string_table.size >= 45)
        {
            self maxix_flush_overflow(element);
            flushed = true;
        }
    }

    maxix_register_string(element, text, flushed);
}

maxix_refresh_menu_hud()
{
    was_open = self.maxix_menu_open;
    saved_page = self.maxix_menu_page;
    saved_cursor = self.maxix_menu_cursor;

    self maxix_destroy_hud();
    if (isDefined(level.maxix_overflow_anchor))
    {
        level.maxix_overflow_anchor clearAllTextAfterHudElem();
        level.maxix_string_table = [];
    }
    self maxix_create_hud();
    self.maxix_menu_page = saved_page;
    self.maxix_menu_cursor = saved_cursor;
    self.maxix_menu_open = was_open;
    if (was_open)
    {
        self maxix_set_hud_visible(true);
        self maxix_draw_menu(false);
    }
    self iPrintLn("^5[MAXIX HUD]^7 Menu HUD rebuilt and texts refreshed.");
}

/* --------------------- PREMATCH UNFREEZE & WELCOME --------------------- */

maxix_prematch_unfreeze()
{
    self endon("disconnect");
    self endon("death");
    level endon("game_ended");

    start_time = getTime();
    self allowJump(true);
    self allowsprint(true);
    self allowads(true);

    while ((getTime() - start_time) < 18000)
    {
        if (isDefined(level.gameFlag) && isDefined(level.gameFlag["prematch_done"]) && level.gameFlag["prematch_done"])
        {
            break;
        }

        if (!isDefined(self.maxix_frozen_by_maxix) || !self.maxix_frozen_by_maxix)
        {
            self freezeControls(false);
        }

        wait 0.05;
    }

    if (!isDefined(self.maxix_frozen_by_maxix) || !self.maxix_frozen_by_maxix)
    {
        self freezeControls(false);
    }
}

maxix_cleanup_welcome_elems()
{
    if (isDefined(self.maxix_welcome_elems))
    {
        for (i = 0; i < self.maxix_welcome_elems.size; i++)
        {
            if (isDefined(self.maxix_welcome_elems[i]))
            {
                self.maxix_welcome_elems[i] destroyElem();
            }
        }
    }
    self.maxix_welcome_elems = [];
}

maxix_destroy_welcome_banner()
{
    self notify("maxix_kill_welcome");
    self maxix_cleanup_welcome_elems();
}

maxix_show_welcome_banner()
{
    self endon("disconnect");
    level endon("game_ended");

    // Stoppe une éventuelle ancienne bannière AVANT de poser endon()
    self maxix_destroy_welcome_banner();
    self endon("maxix_kill_welcome");

    wait 0.60;

    if (self.maxix_menu_open)
    {
        return;
    }

    if (isDefined(self.maxix_lang) && self.maxix_lang == "fr")
        self iPrintLn("^3[MAXIX]^7 Bienvenue ^5" + self.name + "^7 ! ^3VISER + MELEE^7 pour ouvrir.");
    else
        self iPrintLn("^3[MAXIX]^7 Welcome ^5" + self.name + "^7 ! Press ^3ADS + MELEE^7 to open.");
    self.maxix_welcome_elems = [];

    bg = self createIcon("white", 330, 58);
    bg setPoint("TOP", "TOP", 0, 26);
    bg.color = (0.016, 0.024, 0.038);
    bg.alpha = 0;
    bg.sort = 20;
    bg.archived = false;
    bg.hideWhenInMenu = true;
    self.maxix_welcome_elems[0] = bg;

    bar_top = self createIcon("white", 330, 2);
    bar_top setPoint("TOP", "TOP", 0, 26);
    bar_top.color = (1.0, 0.55, 0.08);
    bar_top.alpha = 0;
    bar_top.sort = 21;
    bar_top.archived = false;
    bar_top.hideWhenInMenu = true;
    self.maxix_welcome_elems[1] = bar_top;

    bar_bot = self createIcon("white", 330, 1);
    bar_bot setPoint("TOP", "TOP", 0, 83);
    bar_bot.color = (1.0, 0.55, 0.08);
    bar_bot.alpha = 0;
    bar_bot.sort = 21;
    bar_bot.archived = false;
    bar_bot.hideWhenInMenu = true;
    self.maxix_welcome_elems[2] = bar_bot;

    txt = self createFontString("default", 1.05);
    txt setPoint("TOP", "TOP", 0, 34);
    txt.color = (0.96, 0.98, 1.0);
    txt.alpha = 0;
    txt.sort = 22;
    txt.archived = false;
    txt.hideWhenInMenu = true;
    // Texte 100% statique (EN par defaut, FR si maxix_lang == "fr")
    if (isDefined(self.maxix_lang) && self.maxix_lang == "fr")
        welcome_str = "^3M^7 MAXIX ULTIMATE ^3//^7 IW6 [beta]\nMenu Hote Actif\n^3VISER + MELEE^7 pour ouvrir le menu";
    else
        welcome_str = "^3M^7 MAXIX ULTIMATE ^3//^7 IW6 [beta]\nHost Menu Active\n^3ADS + MELEE^7 to open menu";
    self maxix_set_safe_text(txt, welcome_str);
    self.maxix_welcome_elems[3] = txt;

    // Entrée animée
    bg moveOverTime(0.30);
    bg.y = 46;
    bg fadeOverTime(0.30);
    bg.alpha = 0.88;

    bar_top moveOverTime(0.30);
    bar_top.y = 46;
    bar_top fadeOverTime(0.30);
    bar_top.alpha = 1.0;

    bar_bot moveOverTime(0.30);
    bar_bot.y = 103;
    bar_bot fadeOverTime(0.30);
    bar_bot.alpha = 0.65;

    txt moveOverTime(0.30);
    txt.y = 54;
    txt fadeOverTime(0.30);
    txt.alpha = 1.0;

    wait 4.50;

    // Sortie en fondu + libération complète des 4 slots HUD
    bg fadeOverTime(0.45);
    bg.alpha = 0;
    bar_top fadeOverTime(0.45);
    bar_top.alpha = 0;
    bar_bot fadeOverTime(0.45);
    bar_bot.alpha = 0;
    txt fadeOverTime(0.45);
    txt.alpha = 0;

    wait 0.50;
    self maxix_cleanup_welcome_elems();
}

/* ----------------------------- HUD LAYOUT ------------------------------ */

maxix_create_hud()
{
    self maxix_destroy_hud();
    self.maxix_hud_elements = [];

    // Calibration native IW6 : default font_scale 1.0 = 12 px par ligne
    self.maxix_ui_font_scale = 1.0;
    self.maxix_ui_line_h = 12;

    x0 = -395;
    y0 = 126;
    panel_w = 396;
    header_h = 30;
    body_h = 204;
    footer_h = 38;
    sidebar_w = 128;

    body_y = y0 + header_h;
    self.maxix_ui_list_y = body_y + 22;
    footer_y = body_y + body_h;
    divider_x = x0 + sidebar_w;

    self.maxix_ui_nav_hl_x = x0 + 5;
    self.maxix_ui_nav_hl_w = sidebar_w - 10;
    self.maxix_ui_opt_hl_x = divider_x + 6;
    self.maxix_ui_opt_hl_w = (panel_w - sidebar_w) - 12;
    self.maxix_hl_w = self.maxix_ui_nav_hl_w;

    self.maxix_brand_str = "^3M^7 MAXIX  ^3//^7  ULTIMATE IW6   ^3" + level.maxix_ultimate_version;
    if (isDefined(self.maxix_lang) && self.maxix_lang == "fr")
    {
        self.maxix_nav_title_str = "^3CATEGORIES";
        self.maxix_option_title_str = "^3FONCTIONS";
        self.maxix_controls_str = "^3VISER^7 HAUT  ^3|^7  ^3TIR^7 BAS  ^3|^7  ^3UTILISER^7 OK  ^3|^7  ^3MELEE^7 RETOUR";
    }
    else
    {
        self.maxix_nav_title_str = "^3CATEGORIES";
        self.maxix_option_title_str = "^3FUNCTIONS";
        self.maxix_controls_str = "^3ADS^7 UP  ^3|^7  ^3FIRE^7 DOWN  ^3|^7  ^3USE^7 OK  ^3|^7  ^3MELEE^7 BACK";
    }

    // --- Rectangles (6 éléments) ---
    self.maxix_panel = self maxix_add_rect("white", panel_w, header_h + body_h + footer_h, x0, y0, (0.016, 0.022, 0.034), 0.88, 1);
    self.maxix_header = self maxix_add_rect("white", panel_w, header_h - 2, x0, y0 + 2, (0.034, 0.048, 0.072), 0.96, 2);
    self.maxix_topline = self maxix_add_rect("white", panel_w, 2, x0, y0, (1.0, 0.55, 0.08), 1.0, 6);
    self.maxix_column_divider = self maxix_add_rect("white", 1, body_h, divider_x, body_y, (0.95, 0.45, 0.08), 0.80, 5);
    self.maxix_footer_line = self maxix_add_rect("white", panel_w, 1, x0, footer_y, (0.95, 0.45, 0.08), 0.65, 5);
    self.maxix_highlight = self maxix_add_rect("white", self.maxix_ui_nav_hl_w, self.maxix_ui_line_h, self.maxix_ui_nav_hl_x, self.maxix_ui_list_y, (1.0, 0.52, 0.08), 0.36, 4);

    // --- Textes (7 éléments -> TOTAL = 13 éléments HUD) ---
    self.maxix_brand = self maxix_add_text(self.maxix_brand_str, 0.94, x0 + 10, y0 + 8, (0.96, 0.98, 1.0), 9);
    self.maxix_nav_title = self maxix_add_text(self.maxix_nav_title_str, 0.72, x0 + 10, body_y + 6, (1.0, 0.60, 0.14), 9);
    self.maxix_option_title = self maxix_add_text(self.maxix_option_title_str, 0.72, divider_x + 12, body_y + 6, (1.0, 0.60, 0.14), 9);

    self.maxix_nav_text = self maxix_add_text("", self.maxix_ui_font_scale, x0 + 10, self.maxix_ui_list_y, (0.92, 0.95, 0.98), 9);
    self.maxix_option_text = self maxix_add_text("", self.maxix_ui_font_scale, divider_x + 12, self.maxix_ui_list_y, (0.92, 0.95, 0.98), 9);

    // Footer : statut coloré (ligne 1) + commandes 100% statiques (ligne 2, zéro fuite de configstrings)
    self.maxix_status = self maxix_add_text("", 0.74, x0 + 10, footer_y + 5, (0.75, 0.86, 0.96), 9);
    self.maxix_controls = self maxix_add_text(self.maxix_controls_str, 0.70, x0 + 10, footer_y + 20, (0.82, 0.88, 0.94), 9);

    self.maxix_last_nav_text = undefined;
    self.maxix_last_option_title = self.maxix_option_title_str;
    self.maxix_last_option_text = undefined;
    self.maxix_last_status_text = undefined;

    self.maxix_hud_ready = true;

    rainbow_was_active = self.maxix_theme_rainbow_active;
    self maxix_apply_menu_theme(self.maxix_menu_theme, true);
    if (rainbow_was_active)
        self maxix_toggle_rainbow_theme(true, true);
}

maxix_add_rect(shader, width, height, x, y, color, alpha, sort_order)
{
    element = self createIcon(shader, width, height);
    element.color = color;
    element.maxix_alpha = alpha;
    element.alpha = 0;
    element.sort = sort_order;
    element.archived = false;
    element.hideWhenInMenu = true;
    element setPoint("TOP_LEFT", "TOPCENTER", x, y);
    self.maxix_hud_elements[self.maxix_hud_elements.size] = element;
    return element;
}

maxix_add_text(text, font_scale, x, y, color, sort_order)
{
    element = self createFontString("default", font_scale);
    element setPoint("TOP_LEFT", "TOPCENTER", x, y);
    element.color = color;
    element.maxix_alpha = 1;
    element.alpha = 0;
    element.sort = sort_order;
    element.archived = false;
    element.hideWhenInMenu = true;
    if (text != "")
    {
        self maxix_set_safe_text(element, text);
    }
    self.maxix_hud_elements[self.maxix_hud_elements.size] = element;
    return element;
}

maxix_destroy_hud()
{
    if (isDefined(self.maxix_hud_elements))
    {
        for (i = 0; i < self.maxix_hud_elements.size; i++)
        {
            if (isDefined(self.maxix_hud_elements[i]))
            {
                self.maxix_hud_elements[i] destroyElem();
            }
        }
    }

    self.maxix_hud_elements = [];
    self.maxix_panel = undefined;
    self.maxix_header = undefined;
    self.maxix_topline = undefined;
    self.maxix_column_divider = undefined;
    self.maxix_footer_line = undefined;
    self.maxix_highlight = undefined;
    self.maxix_brand = undefined;
    self.maxix_nav_title = undefined;
    self.maxix_option_title = undefined;
    self.maxix_nav_text = undefined;
    self.maxix_option_text = undefined;
    self.maxix_status = undefined;
    self.maxix_controls = undefined;

    self.maxix_last_nav_text = undefined;
    self.maxix_last_option_title = undefined;
    self.maxix_last_option_text = undefined;
    self.maxix_last_status_text = undefined;
    self.maxix_hud_ready = false;
}

maxix_set_hud_visible(visible)
{
    if (!isDefined(self.maxix_hud_elements))
    {
        return;
    }

    for (i = 0; i < self.maxix_hud_elements.size; i++)
    {
        elem = self.maxix_hud_elements[i];
        if (!isDefined(elem)) continue;

        if (visible)
        {
            target_alpha = 1;
            if (isDefined(elem.maxix_alpha)) target_alpha = elem.maxix_alpha;
            elem fadeOverTime(0.12);
            elem.alpha = target_alpha;
        }
        else
        {
            elem fadeOverTime(0.10);
            elem.alpha = 0;
        }
    }
}

maxix_position_highlight(target_x, target_w, target_y, animate)
{
    if (!isDefined(self.maxix_highlight)) return;

    column_changed = (!isDefined(self.maxix_hl_w) || self.maxix_hl_w != target_w);
    if (column_changed)
    {
        self.maxix_highlight setShader("white", target_w, self.maxix_ui_line_h);
        self.maxix_hl_w = target_w;
        self.maxix_highlight.x = target_x;
        self.maxix_highlight.y = target_y;
        return;
    }

    self.maxix_highlight.x = target_x;
    if (isDefined(animate) && animate)
    {
        self.maxix_highlight moveOverTime(0.06);
    }
    self.maxix_highlight.y = target_y;
}

/* ----------------------------- MENU DATA -------------------------------- */

maxix_get_categories()
{
    return ["SELF", "AIMBOT", "WEAPONS", "ACCOUNT", "MOVEMENT", "PERKS", "KILLSTREAKS", "PLAYERS", "MATCH", "VISUALS", "WORLD/TOOLS", "THEMES", "LANGUAGE"];
}

maxix_get_menu_items()
{
    switch (self.maxix_menu_page)
    {
        case "main": return self maxix_get_categories();
        case "player": return ["SUPER SOLDIER (ALL ON)", "God Mode", "Auto Heal", "No Fall Damage", "Invisibility (Hide/Show)", "No Target (Bots Ignore)", "Health Overdrive 250", "Heal To Max", "Self Info & Powers >", "Restore Self", "BACK"];
        case "self_info": return ["Player Name", "Team Name", "Current Weapon", "Player Status", "Health Info", "Position Info", "Spawn Player Clone", "Instant Suicide / Respawn", "Protection Settings", "BACK"];
        case "protection": return ["God Mode", "Auto Heal", "No Fall Damage", "Heal To Max", "Health Overdrive 250", "Restore Health Cap", "Restore Protection", "BACK"];
        case "self_powers": return ["SUPER SOLDIER (ALL)", "Invisibility", "No Target (Bots)", "Exo Jetpack", "Multi-Jump", "Moon Gravity", "Spawn Clone", "All Specialist Perks", "Instant Respawn", "Restore Powers", "BACK"];
        case "account": return ["Colored Class Names >", "Rank 999 + Prestige 10", "UNLOCK ALL PROFILE >", "RANK EDITOR >", "Prestige Editor >", "XP EDITOR >", "Weapon XP Editor >", "Unlock Points 5000", "Advanced Profile >", "BACK"];
        case "weapon": return ["Infinite Ammo", "Bottomless Clip", "Explosive Bullets", "Teleport Gun", "Weapon Armory", "Refill All Ammo", "WEAPON MODS >", "Loadout & Tools >", "Disable Weapon Mods", "BACK"];
        case "weapon_mods": return ["Rocket Gun (MAAWS)", "Grenade Gun (MK32)", "Explosive Bullets", "Teleport Gun", "No Recoil & Spread", "Jugg Minigun", "MK32 Launcher", "MAAWS Launcher", "Jugg Riot Shield", "Drop Current Weapon", "Disable Weapon Mods", "BACK"];
        case "weapon_list": return self maxix_build_weapon_list_items();
        case "weapon_catalog": return self maxix_build_weapon_catalog_items();
        case "weapon_tools": return ["Primary Info", "Offhand Info", "Switch Primary", "Next Primary", "Prev Primary", "Take Weapon", "Start Ammo", "Max Ammo", "Lock Switch", "Unlock Switch", "Weapon Stats >", "BACK"];
        case "weapon_stats": return ["Fire Time", "Clip Size", "Maximum Ammo", "Weapon Type", "Weapon Class", "Automatic Fire", "Semi-Automatic", "Bolt Action", "Burst Count", "Model Asset", "Full Weapon Report", "BACK"];
        case "loadout": return ["Owned Weapons", "Weapon Tools", "Save Loadout", "Restore Loadout", "Copy Player Loadout", "Start Ammo All", "Take All Weapons", "Clear Saved Loadout", "BACK"];
        case "colored_classes": return ["Rainbow 10 Classes", "Red Classes (^1)", "Green Classes (^2)", "Yellow Classes (^3)", "Cyan Classes (^5)", "Purple Classes (^6)", "Gold & Red (^3/^1)", "Cyber (^5/^6)", "Unlock All Slots", "Default Names", "BACK"];
        case "themes": return ["Orange MAXIX (Default)", "Crimson Red", "Cyber Cyan", "Neon Green", "Royal Purple", "Gold Tactical", "Ice White", "Toggle Rainbow Theme", "BACK"];
        case "language": return ["English (Default)", "Francais (French)", "BACK"];
        case "killstreaks": return self maxix_build_killstreak_items();
        case "player_killstreaks": return self maxix_build_killstreak_items();
        case "visuals": return ["ESP / WALLHACK & CHEATS >", "Third Person", "Weapon Model", "FOV 90", "FOV 100", "PRO VISUALS >", "HUD / Radar Controls", "Vision Presets", "Color Filters", "Restore Visuals", "BACK"];
        case "visuals_pro": return ["ProMod 1-Click Setup", "FOV 110 (ProMod)", "FOV 120 (Max)", "Fullbright Toggle", "Laser Sight Toggle", "Gun Forward (+1.5)", "Gun Default (0)", "Restore Pro Visuals", "BACK"];
        case "hud": return ["Compass", "Crosshair", "Friendly Names", "Damage Direction", "Enemy Compass", "Restore HUD Settings", "BACK"];
        case "filters": return ["Film Tweaks Toggle", "Desaturation 0.0", "Desaturation 0.5", "Desaturation 1.0", "Contrast 1.0", "Contrast 1.4", "Invert Filter", "Restore Filters", "BACK"];
        case "vision": return ["Black & White", "End Game Vision", "Thermal Vision Toggle", "Thermal Vision OFF", "Restore Base Vision", "BACK"];
        case "movement": return ["Toggle Noclip", "Toggle UFO Fly", "Exo Jetpack", "Multi-Jump", "Moon Gravity", "Super Jump >", "Speed Control >", "Gravity Control >", "Teleport Tools >", "Move Perms >", "Restore Movement", "BACK"];
        case "move_perms": return ["Jump Permission", "Sprint Permission", "Aim Permission", "Forward Burst", "Stop Momentum", "Noclip / UFO Fly", "BACK"];
        case "jump_control": return ["Jump Impulse 450", "Jump Impulse 650", "Jump Impulse 850", "Jump Height 60", "Jump Height 80", "Jump Height 120", "Jump Height 160", "CUSTOM JUMP EDITOR >", "Restore Jump", "BACK"];
        case "jump_custom": return self maxix_build_numeric_editor_items("JUMP", self.maxix_custom_jump_value, "Apply Jump", "BACK", true);
        case "air_control": return ["Toggle Noclip", "Toggle UFO Fly", "Disable Noclip", "Disable UFO Fly", "Disable All Air Modes", "BACK"];
        case "speed": return ["Speed x1.0", "Speed x1.25", "Speed x1.5", "Speed x2.0", "Restore Speed", "BACK"];
        case "gravity": return ["Gravity 800 / Normal", "Gravity 600", "Gravity 400", "Restore Gravity", "BACK"];
        case "teleport": return ["Save Current Position", "Return To Saved Position", "Forward 100", "Forward 250", "Up 100", "Allies Start Spawn", "Axis Start Spawn", "Random Team Spawn", "BACK"];
        case "perks": return ["Give All Specialist Perks", "Fast Reload", "Quickdraw", "Lightweight", "Marathon", "Scavenger", "Stalker", "MORE PERKS II >", "Clear MAXIX Perks", "BACK"];
        case "perks2": return ["Fast Offhand", "Fast Sprint Recovery", "Quick Swap", "More Damage", "Bullet Damage", "Fall Damage Protection", "MORE PERKS III >", "Clear MAXIX Perks", "BACK"];
        case "perks3": return ["Faster Regeneration", "Blind Eye", "GPS Jammer", "No Player Target", "Throwback", "Bullet Accuracy", "MORE PERKS IV >", "Clear MAXIX Perks", "BACK"];
        case "perks4": return ["Extra Ammo", "Hardline", "Cold Blooded", "Incog", "Two Primaries", "Extra Equipment", "MORE PERKS V >", "Clear MAXIX Perks", "BACK"];
        case "perks5": return ["Deadeye", "Explosive Bullets", "Armor Piercing", "Detect Explosives", "Silent Kill", "Sharp Focus", "Clear MAXIX Perks", "BACK"];
        case "players": return ["ALL HUMAN PLAYERS >", "TEAM PLAYERS >", "ENEMY PLAYERS >", "ALL PLAYER ACTIONS >", "TEAM PLAYER ACTIONS >", "ENEMY PLAYER ACTIONS >", "BOT MANAGER >", "Bot Laboratory", "BACK"];
        case "bots": return ["ALL BOTS >", "TEAM BOTS >", "ENEMY BOTS >", "ALL BOT ACTIONS >", "TEAM BOT ACTIONS >", "ENEMY BOT ACTIONS >", "BACK"];
        case "player_list": return self maxix_build_player_list_items();
        case "player_group_actions": return ["Teleport Group To Me", "God Mode Group ON", "God Mode Group OFF", "Auto Heal Group ON", "Auto Heal Group OFF", "Heal Group", "Freeze Group", "Unfreeze Group", "Restore Group Changes", "BACK"];
        case "all_players": return ["TP ALL To Me", "God Mode ALL ON", "God Mode ALL OFF", "Auto Heal ALL ON", "Auto Heal ALL OFF", "Heal ALL Players", "Freeze ALL Players", "Unfreeze ALL", "Restore ALL Players", "BACK"];
        case "player_detail": return self maxix_build_player_detail_items();
        case "player_actions": return self maxix_build_player_action_items();
        case "player_actions2": return ["Heal Target", "Give Start Ammo", "Give Max Ammo", "Take All Weapons", "Join Allies", "Join Axis", "Move To Spectators", "Target Perks", "Bot Controls", "Restore Target Controls", "ADVANCED TARGET TOOLS >", "BACK"];
        case "player_actions3": return ["Target God Mode", "Target Auto Heal", "Target Health 100", "Target Health 150", "Target Health 250", "Give Weapon Armory", "Restore Target", "Target Report", "BACK"];
        case "player_weapon_catalog": return self maxix_build_weapon_catalog_items();
        case "player_perks": return ["Fast Reload", "Lightweight", "Marathon", "Fast Offhand", "Scavenger", "Stalker", "Clear MAXIX Player Perks", "BACK"];
        case "player_bot": return ["Bot Stand", "Bot Crouch", "Bot Prone", "Bot Stance Reset", "Toggle Force Sprint", "Toggle Disable Movement", "Toggle Disable Rotation", "MORE BOT CONTROLS >", "BACK"];
        case "player_bot2": return ["Cautious Mode", "Prefer Melee", "No Enemy Search", "Path Traverse Wait", "Grenade Objectives", "Goal: Follow Host", "Goal: Guard Spot", "Clear Script Goal", "ADVANCED AI >", "BACK"];
        case "player_bot3": return ["Difficulty: Recruit", "Difficulty: Regular", "Difficulty: Hardened", "Difficulty: Veteran", "Personality: Default", "Personality: Run & Gun", "Personality: CQB", "Personality: Camper", "ADVANCED AI TUNING >", "BACK"];
        case "player_bot4": return ["Strategy Level 0", "Strategy Level 1", "Strategy Level 2", "Grenades ENABLED", "Grenades DISABLED", "Throw Knife 0%", "Throw Knife 25%", "Throw Knife 50%", "Throw Knife 75%", "Restore Bot AI Snapshot", "BACK"];
        case "player_loadout": return self maxix_build_player_loadout_items();
        case "match": return ["TIME & LOBBY FUN >", "Fast Restart", "Full Map Restart", "Score Limit +5", "Time Limit +1", "Allies Score +10", "Axis Score +10", "Match Rules >", "Team Admin >", "Combat Tuning >", "Restore Limits", "BACK"];
        case "match_rules": return ["Round Limit +1", "Round Limit -1", "Win Limit +1", "Win Limit -1", "Lives +1", "Lives -1", "Respawn Delay +1", "Respawn Delay -1", "Restore Match Rules", "BACK"];
        case "match_admin": return ["Host Join Allies", "Host Join Axis", "Host Join Spectators", "Allies Score +50", "Axis Score +50", "Reset Team Scores", "Fast Restart Match", "Full Map Restart", "BACK"];
        case "match_fun": return ["Slow-Mo 0.25x", "Slow-Mo 0.50x", "Normal 1.0x", "Turbo 1.5x", "Turbo 2.0x", "Unlimited Match", "TP Enemies To Me", "Pull Enemies Aim", "Kill All Enemies", "Freeze Enemies", "Give K.E.M. Nuke", "BACK"];
        case "world_tools": return ["Map Teleports >", "Bot Laboratory >", "Entity Manager >", "Vehicle Manager >", "FX Effects Lab >", "FX / Audio >", "Dvar Preset Lab >", "Dvar Explorer >", "Debug & Diag >", "Refresh Menu HUD", "Restore All", "BACK"];
        case "world": return ["Map Teleport Tools", "Entity Manager", "Vehicle Manager", "FX Effects Lab", "FX Asset Browser", "Audio Asset Browser", "Map / Gametype Info", "BACK"];
        case "fx_assets": return self maxix_build_fx_catalog_items();
        case "audio_assets": return self maxix_build_audio_catalog_items();
        case "maptools": return ["Save Position", "Return Position", "TP Allies Spawn", "TP Axis Spawn", "TP Random Spawn", "Forward 100", "Forward 250", "BACK"];
        case "entity": return ["Scan & Browse Map Models", "Spawn Silver Marker", "Spawn Red Marker", "Delete Last Marker", "Clear MAXIX Markers", "Print Marker Count", "BACK"];
        case "entity_list": return self maxix_build_entity_list_items();
        case "entity_detail": return ["Print Entity Details", "Teleport Near Entity", "Place Marker At Entity", "BACK"];
        case "vehiclescan": return ["Active Vehicle Browser", "Vehicle Spawner Browser", "Vehicle Path Node Browser", "Vehicle Spawner Count", "Vehicle Node Count", "Refresh Vehicle Data", "BACK"];
        case "vehicle_list": return self maxix_build_vehicle_list_items();
        case "vehicle_detail": return ["Print Vehicle Details", "Teleport Near Vehicle", "Save Vehicle Return Point", "Place Marker At Vehicle", "BACK"];
        case "vehicle_spawners": return self maxix_build_vehicle_spawner_items();
        case "vehicle_spawner_detail": return ["Print Spawner Details", "Teleport Near Spawner", "BACK"];
        case "vehicle_nodes": return self maxix_build_vehicle_node_items();
        case "vehicle_node_detail": return ["Print Node Details", "Teleport Near Node", "Save Node Return Point", "BACK"];
        case "fx": return ["Cyan Marker FX", "Green Marker FX", "Barrel Fire FX", "Metal Impact FX", "Spawn Marker Entity", "Clear Marker Entities", "BACK"];
        case "combat": return ["Explosive Damage x2", "Explosion Radius x2", "Surface Penetration", "Knockback x2", "Advanced Combat Tuning", "AIMBOT ENGINE >", "ESP / WALLHACK & CHEATS >", "Restore Combat Settings", "BACK"];
        case "esp_mods": return ["Oracle ESP (Enemies)", "Oracle ESP (All)", "Cycle ESP Color", "Constant UAV / VSAT", "One-Shot Kill", "Super Melee Range", "Kill Aura (220u)", "Disable ESP & Cheats", "BACK"];
        case "combat2": return ["Explosive Damage +0.5", "Explosive Damage -0.5", "Explosion Radius +50", "Explosion Radius -50", "Knockback +250", "Knockback -250", "Restore Combat Settings", "BACK"];
        case "aimbot": return ["Toggle Aimbot", "AIM STYLE >", "TARGET FILTER >", "TARGET PRIORITY >", "TARGET PART >", "ACTIVATION MODE >", "FOV SETTINGS >", "Toggle Aim Assist", "Restore Aim Settings", "BACK"];
        case "aimbot_style": return ["LEGIT / ASSISTED", "SMOOTH", "DYNAMIC", "PREDICTIVE", "TRACKING", "FLICK", "SNAP", "RAGE", "UNFAIR / SILENT", "BACK"];
        case "aimbot_filter": return ["ALL TARGETS", "HUMAN PLAYERS ONLY", "BOTS ONLY", "BACK"];
        case "aimbot_priority": return ["CROSSHAIR PRIORITY", "CLOSEST DISTANCE", "LOWEST HEALTH", "BACK"];
        case "aimbot_part": return ["AIM AT HEAD", "AIM AT CHEST", "AIM AT BODY", "BACK"];
        case "aimbot_activation": return ["ADS ONLY", "ALWAYS ACTIVE", "BACK"];
        case "aimbot_fov": return ["FOV 15 DEGREES", "FOV 30 DEGREES", "FOV 60 DEGREES", "FOV 90 DEGREES", "FOV 180 DEGREES", "BACK"];
        case "tools": return ["Debug Tools", "Server Diagnostics", "Dvar Preset Lab", "Dvar Explorer", "Bot Laboratory", "Clear World Markers", "PROGRESSION ENGINE >", "Refresh Menu HUD", "Restore All MAXIX Changes", "BACK"];
        case "progression": return ["UNLOCK ALL PROFILE >", "Prestige Editor >", "RANK EDITOR >", "XP EDITOR >", "Weapon XP Editor >", "Unlock Points 5000", "Stats Editor >", "Profile Backup >", "Profile Report", "BACK"];
        case "unlock_confirm": return ["CONFIRM UNLOCK ALL", "CANCEL"];
        case "prestige": return ["Set Prestige 0", "Set Prestige 1", "Set Prestige 2", "Set Prestige 3", "Set Prestige 4", "Set Prestige 5", "Set Prestige 6", "MORE PRESTIGES 7-12 >", "CUSTOM PRESTIGE EDITOR >", "Read Current Prestige", "BACK"];
        case "prestige2": return ["Set Prestige 7", "Set Prestige 8", "Set Prestige 9", "Set Prestige 10", "Set Prestige 11", "Set Prestige 12", "CUSTOM PRESTIGE EDITOR >", "Read Current Prestige", "BACK"];
        case "prestige_custom": return self maxix_build_numeric_editor_items("PRESTIGE", self.maxix_custom_prestige_value, "Apply Prestige", "BACK", false);
        case "progression_rank": return ["Set Rank 1", "Set Rank 20", "Set Rank 40", "Set Rank 50", "Set Rank 60 (MAX)", "Set Custom Rank 100", "Set Custom Rank 500", "Set Custom Rank 999", "Set Custom Rank 1000", "CUSTOM RANK EDITOR >", "Read Current Rank", "BACK"];
        case "rank_custom": return self maxix_build_numeric_editor_items("RANK", self.maxix_custom_rank_value, "Apply Rank", "BACK", false);
        case "progression_xp": return ["Add XP +500", "Add XP +2500", "Add XP +10000", "Add XP +25000", "Set XP 50000", "Set XP 100000", "Set XP MAX", "Restore Captured XP", "Read Current XP", "CUSTOM XP EDITOR >", "BACK"];
        case "xp_custom": return self maxix_build_numeric_editor_items("XP", self.maxix_custom_xp_value, "Apply XP", "BACK", false);
        case "progression_weapon": return ["Current Weapon XP +500", "Current Weapon XP +2500", "Current Weapon XP +10000", "MAX Current Weapon XP", "Reset Current Weapon XP", "Read Current Weapon XP", "BACK"];
        case "progression_stats": return ["Best Kills = 100", "Best Kills = 500", "Most XP = 10000", "Most XP = MAX", "Most Deaths = 0", "Weapon Kills = 1000", "Weapon Headshots 1000", "Weapon Hits = 1000", "Weapon Deaths = 0", "BACK"];
        case "profile_snapshot": return ["Save Profile Snapshot", "Restore Profile Snapshot", "BACK"];
        case "debug": return ["Print Position", "Print Velocity", "Weapon Details", "Match Details", "Loadout Details", "Entity Counts", "Restore All", "BACK"];
        case "diagnostics": return ["Map / Gametype", "Build Version", "Connected Player Count", "Print Connected Players", "Print Bot Count", "Vehicle / Node Counts", "SV_CHEATS ALWAYS ON", "BACK"];
        case "dvarlab": return ["Toggle Bunny Hop Auto", "Toggle Climb Anything", "Toggle Allow Vote", "Inactivity Disabled", "Inactivity 300 Seconds", "Max Dropped Weapons 32", "ADVANCED PRESETS >", "Restore Dvar Lab", "BACK"];
        case "dvarlab2": return ["Gravity 800", "Gravity 650", "Gravity 500", "Gravity 300", "Knockback 0", "Knockback 500", "Knockback 1000", "Knockback 1500", "Knockback 2000", "MORE COMBAT PRESETS >", "BACK"];
        case "dvarlab3": return ["Explosion Damage x0.5", "Explosion Damage x1.0", "Explosion Damage x1.5", "Explosion Damage x2.0", "Explosion Radius 100", "Explosion Radius 200", "Explosion Radius 300", "Explosion Radius 500", "Restore Dvar Lab", "BACK"];
        case "dvar_groups": return ["AIM / AGENT", "BG / PHYSICS", "BOT", "CG / HUD", "UI / CLIENT", "GAMEPLAY", "GAMETYPES", "RENDERING", "VEHICLES", "AUDIO", "OTHER", "BACK"];
        case "dvar_list": return self maxix_build_dvar_items();
        case "dvar_detail": return self maxix_build_dvar_detail_items();
        case "botlab": return ["Bot Spawn Team (Cycle)", "Spawn Bot x1", "Spawn Bots x2", "Spawn Bots x4", "Spawn Bots x8", "Count Bots", "List Bots", "Bot Difficulty Manager", "Bot Personality Manager", "Global Bot AI Flags", "Refresh Player List", "BACK"];
        case "botlab_difficulty": return ["All Bots: Recruit", "All Bots: Regular", "All Bots: Hardened", "All Bots: Veteran", "All Bots: Default", "BACK"];
        case "botlab_personality": return ["All Bots: Default", "All Bots: Run & Gun", "All Bots: CQB", "All Bots: Camper", "BACK"];
        case "botlab_flags": return ["Force Sprint", "Cautious Mode", "Prefer Melee", "No Enemy Search", "Path Traverse Wait", "Grenade Objectives", "Disable Movement", "Disable Rotation", "Restore Bot Flags", "BACK"];
    }
    return ["BACK"];
}

/* ---------------------- CONTROLLER NUMERIC EDITORS ---------------------- */

maxix_build_numeric_editor_items(label, value, apply_label, back_label, include_restore)
{
    // Toutes les lignes sont constantes pour eviter une nouvelle configstring a chaque appui.
    items = [
        label + " EDITOR",
        "+ Increase",
        "- Decrease",
        "Change Step (x1..x1000)",
        "Minimum",
        "Maximum",
        apply_label
    ];
    if (isDefined(include_restore) && include_restore)
        items[items.size] = "Restore";
    items[items.size] = back_label;
    return items;
}

maxix_cycle_numeric_step()
{
    if (!isDefined(self.maxix_numeric_step)) self.maxix_numeric_step = 1;
    if (self.maxix_numeric_step == 1) self.maxix_numeric_step = 10;
    else if (self.maxix_numeric_step == 10) self.maxix_numeric_step = 100;
    else if (self.maxix_numeric_step == 100) self.maxix_numeric_step = 1000;
    else self.maxix_numeric_step = 1;
    self iPrintLn("^5[MAXIX EDITOR]^7 Pas actuel : x" + self.maxix_numeric_step);
}

maxix_set_numeric_editor_bound(editor_name, set_maximum)
{
    if (editor_name == "prestige")
    {
        if (set_maximum) self.maxix_custom_prestige_value = 9999;
        else self.maxix_custom_prestige_value = 0;
        new_val = self.maxix_custom_prestige_value;
    }
    else if (editor_name == "rank")
    {
        if (set_maximum) self.maxix_custom_rank_value = 9999;
        else self.maxix_custom_rank_value = 1;
        new_val = self.maxix_custom_rank_value;
    }
    else if (editor_name == "xp")
    {
        max_xp = self maxix_get_engine_max_xp();
        if (set_maximum) self.maxix_custom_xp_value = max_xp;
        else self.maxix_custom_xp_value = 0;
        new_val = self.maxix_custom_xp_value;
    }
    else if (editor_name == "jump")
    {
        if (set_maximum) self.maxix_custom_jump_value = 9999;
        else self.maxix_custom_jump_value = 39;
        new_val = self.maxix_custom_jump_value;
    }
    else return;

    self iPrintLn("^5[MAXIX EDITOR]^7 " + editor_name + " = " + new_val + " (pas x" + self.maxix_numeric_step + ")");
}

maxix_adjust_numeric_editor_value(editor_name, delta)
{
    if (!isDefined(delta)) return;

    if (editor_name == "prestige")
    {
        self.maxix_custom_prestige_value += delta;
        if (self.maxix_custom_prestige_value < 0) self.maxix_custom_prestige_value = 0;
        if (self.maxix_custom_prestige_value > 9999) self.maxix_custom_prestige_value = 9999;
        new_val = self.maxix_custom_prestige_value;
    }
    else if (editor_name == "rank")
    {
        self.maxix_custom_rank_value += delta;
        if (self.maxix_custom_rank_value < 1) self.maxix_custom_rank_value = 1;
        if (self.maxix_custom_rank_value > 9999) self.maxix_custom_rank_value = 9999;
        new_val = self.maxix_custom_rank_value;
    }
    else if (editor_name == "xp")
    {
        self.maxix_custom_xp_value += delta;
        if (self.maxix_custom_xp_value < 0) self.maxix_custom_xp_value = 0;
        max_xp = self maxix_get_engine_max_xp();
        if (self.maxix_custom_xp_value > max_xp) self.maxix_custom_xp_value = max_xp;
        new_val = self.maxix_custom_xp_value;
    }
    else if (editor_name == "jump")
    {
        self.maxix_custom_jump_value += delta;
        if (self.maxix_custom_jump_value < 39) self.maxix_custom_jump_value = 39;
        if (self.maxix_custom_jump_value > 9999) self.maxix_custom_jump_value = 9999;
        new_val = self.maxix_custom_jump_value;
    }
    else return;

    self iPrintLn("^5[MAXIX EDITOR]^7 " + editor_name + " = " + new_val + " (pas x" + self.maxix_numeric_step + ")");
}

/* ----------------------------- WEAPON ENGINE ---------------------------- */

maxix_refresh_weapon_targets()
{
    self.maxix_weapon_targets = [];
    self.maxix_weapon_menu_map = [];
    weapons = self GetWeaponsListAll();
    if (!isDefined(weapons)) return;

    for (i = 0; i < weapons.size; i++)
    {
        weapon_name = weapons[i];
        if (isDefined(weapon_name) && weapon_name != "none")
            self.maxix_weapon_targets[self.maxix_weapon_targets.size] = weapon_name;
    }

    if (self.maxix_weapon_page < 0) self.maxix_weapon_page = 0;
}

maxix_build_weapon_list_items()
{
    self maxix_refresh_weapon_targets();
    items = [];
    self.maxix_weapon_menu_map = [];
    page_size = 6;
    start_index = self.maxix_weapon_page * page_size;
    total_weapons = self.maxix_weapon_targets.size;
    if (start_index >= total_weapons && self.maxix_weapon_page > 0)
    {
        self.maxix_weapon_page = 0;
        start_index = 0;
    }
    end_index = start_index + page_size;
    if (end_index > total_weapons) end_index = total_weapons;

    if (total_weapons == 0)
    {
        items[items.size] = "NO WEAPONS FOUND";
        self.maxix_weapon_menu_map[self.maxix_weapon_menu_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            weapon_name = self.maxix_weapon_targets[i];
            items[items.size] = weapon_name;
            self.maxix_weapon_menu_map[self.maxix_weapon_menu_map.size] = i;
        }
    }
    if (self.maxix_weapon_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_weapon_menu_map[self.maxix_weapon_menu_map.size] = -1;
    }
    if (end_index < total_weapons)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_weapon_menu_map[self.maxix_weapon_menu_map.size] = -2;
    }
    items[items.size] = "REFRESH LIST";
    self.maxix_weapon_menu_map[self.maxix_weapon_menu_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_weapon_menu_map[self.maxix_weapon_menu_map.size] = -4;
    return items;
}

maxix_refill_current_ammo()
{
    weapon_name = self getCurrentWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX]^7 No current weapon to refill.");
        return;
    }
    clip_max = WeaponClipSize(weapon_name);
    stock_max = WeaponMaxAmmo(weapon_name);
    if (isDefined(clip_max) && clip_max > 0) self SetWeaponAmmoClip(weapon_name, clip_max);
    if (isDefined(stock_max) && stock_max >= 0) self SetWeaponAmmoStock(weapon_name, stock_max);
    self iPrintLn("^3[MAXIX]^7 Ammo refilled: " + weapon_name);
}

maxix_refill_all_ammo()
{
    weapons = self GetWeaponsListAll();
    if (!isDefined(weapons) || weapons.size == 0)
    {
        self iPrintLn("^3[MAXIX]^7 No weapons in inventory.");
        return;
    }
    refilled_count = 0;
    for (i = 0; i < weapons.size; i++)
    {
        weapon_name = weapons[i];
        if (!isDefined(weapon_name) || weapon_name == "none") continue;
        clip_max = WeaponClipSize(weapon_name);
        stock_max = WeaponMaxAmmo(weapon_name);
        if (isDefined(clip_max) && clip_max > 0)
        {
            if (isSubStr(weapon_name, "akimbo"))
            {
                self SetWeaponAmmoClip(weapon_name, clip_max, "left");
                self SetWeaponAmmoClip(weapon_name, clip_max, "right");
            }
            else self SetWeaponAmmoClip(weapon_name, clip_max);
        }
        if (isDefined(stock_max) && stock_max >= 0) self SetWeaponAmmoStock(weapon_name, stock_max);
        refilled_count++;
    }
    self iPrintLn("^3[MAXIX]^7 Ammo refilled for " + refilled_count + " weapons.");
}

maxix_equip_owned_weapon(weapon_name)
{
    if (!isDefined(weapon_name) || weapon_name == "none") return;
    weapons = self GetWeaponsListAll();
    found_weapon = false;
    if (isDefined(weapons))
    {
        for (i = 0; i < weapons.size; i++)
        {
            if (weapons[i] == weapon_name)
            {
                found_weapon = true;
                break;
            }
        }
    }
    if (!found_weapon)
    {
        self iPrintLn("^3[MAXIX]^7 Weapon is no longer in your inventory.");
        return;
    }
    self SwitchToWeapon(weapon_name);
    self iPrintLn("^3[MAXIX]^7 Equipped: " + weapon_name);
}

/* --------------------------- WEAPON ARMORY ------------------------------ */

maxix_refresh_weapon_catalog()
{
    self.maxix_weapon_catalog_targets = [];
    self.maxix_weapon_catalog_map = [];

    if (!isDefined(level.weaponList))
    {
        return;
    }

    for (i = 0; i < level.weaponList.size; i++)
    {
        weapon_name = level.weaponList[i];
        if (isDefined(weapon_name) && weapon_name != "none")
        {
            self.maxix_weapon_catalog_targets[self.maxix_weapon_catalog_targets.size] = weapon_name;
        }
    }
}

maxix_build_weapon_catalog_items()
{
    self maxix_refresh_weapon_catalog();
    items = [];
    self.maxix_weapon_catalog_map = [];
    page_size = 5;
    total = self.maxix_weapon_catalog_targets.size;
    start_index = self.maxix_weapon_catalog_page * page_size;

    if (start_index >= total && self.maxix_weapon_catalog_page > 0)
    {
        self.maxix_weapon_catalog_page = 0;
        start_index = 0;
    }

    end_index = start_index + page_size;
    if (end_index > total) end_index = total;

    if (total == 0)
    {
        items[items.size] = "ARMORY UNAVAILABLE";
        self.maxix_weapon_catalog_map[self.maxix_weapon_catalog_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = self.maxix_weapon_catalog_targets[i];
            self.maxix_weapon_catalog_map[self.maxix_weapon_catalog_map.size] = i;
        }
    }

    if (self.maxix_weapon_catalog_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_weapon_catalog_map[self.maxix_weapon_catalog_map.size] = -1;
    }
    if (end_index < total)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_weapon_catalog_map[self.maxix_weapon_catalog_map.size] = -2;
    }
    items[items.size] = "REFRESH LIST";
    self.maxix_weapon_catalog_map[self.maxix_weapon_catalog_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_weapon_catalog_map[self.maxix_weapon_catalog_map.size] = -4;
    return items;
}

maxix_give_catalog_weapon(weapon_name)
{
    if (!isDefined(weapon_name) || weapon_name == "none") return;

    if (!isDefined(level.weaponList))
    {
        self iPrintLn("^3[MAXIX]^7 Weapon catalogue is not initialized in this gametype.");
        return;
    }

    found = false;
    for (i = 0; i < level.weaponList.size; i++)
    {
        if (level.weaponList[i] == weapon_name)
        {
            found = true;
            break;
        }
    }

    if (!found)
    {
        self iPrintLn("^3[MAXIX]^7 Weapon is not in the current MP weapon table.");
        return;
    }

    self GiveWeapon(weapon_name);
    self GiveMaxAmmo(weapon_name);
    self SwitchToWeapon(weapon_name);
    self iPrintLn("^3[MAXIX]^7 Given and equipped (max ammo): " + weapon_name);
}

/* --------------------------- KILLSTREAK MANAGER ------------------------- */

maxix_refresh_killstreak_targets()
{
    self.maxix_killstreak_targets = [];
    self.maxix_killstreak_menu_map = [];
    if (!isDefined(level.killstreakFuncs)) return;

    foreach (streak_name, streak_function in level.killstreakFuncs)
    {
        if (isDefined(streak_name) && isDefined(streak_function) && streak_name != "none" && getKillstreakIndex(streak_name) != -1)
            self.maxix_killstreak_targets[self.maxix_killstreak_targets.size] = streak_name;
    }

    if (self.maxix_killstreak_page < 0) self.maxix_killstreak_page = 0;
}

maxix_build_killstreak_items()
{
    items = [];
    self.maxix_killstreak_menu_map = [];
    page_size = 6;
    total = self.maxix_killstreak_targets.size;
    start_index = self.maxix_killstreak_page * page_size;
    if (start_index >= total && self.maxix_killstreak_page > 0)
    {
        self.maxix_killstreak_page = 0;
        start_index = 0;
    }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;

    if (total == 0)
    {
        items[items.size] = "NO KILLSTREAKS AVAILABLE";
        self.maxix_killstreak_menu_map[self.maxix_killstreak_menu_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = self.maxix_killstreak_targets[i];
            self.maxix_killstreak_menu_map[self.maxix_killstreak_menu_map.size] = i;
        }
    }
    if (self.maxix_killstreak_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_killstreak_menu_map[self.maxix_killstreak_menu_map.size] = -1;
    }
    if (end_index < total)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_killstreak_menu_map[self.maxix_killstreak_menu_map.size] = -2;
    }
    items[items.size] = "REFRESH LIST";
    self.maxix_killstreak_menu_map[self.maxix_killstreak_menu_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_killstreak_menu_map[self.maxix_killstreak_menu_map.size] = -4;
    return items;
}

maxix_give_selected_killstreak(target, index)
{
    if (!isDefined(target) || !isDefined(target.name))
    {
        self iPrintLn("^3[MAXIX]^7 Killstreak target is unavailable.");
        return;
    }
    if (target.team == "spectator" || target.sessionstate == "spectator")
    {
        self iPrintLn("^3[MAXIX]^7 Spectators cannot receive killstreaks.");
        return;
    }
    if (index < 0 || index >= self.maxix_killstreak_menu_map.size) return;
    map_value = self.maxix_killstreak_menu_map[index];
    if (map_value >= 0)
    {
        if (map_value >= self.maxix_killstreak_targets.size) return;
        streak_name = self.maxix_killstreak_targets[map_value];
        if (!isDefined(level.killstreakFuncs) || !isDefined(level.killstreakFuncs[streak_name]) || getKillstreakIndex(streak_name) == -1)
        {
            self iPrintLn("^3[MAXIX]^7 This killstreak is not available in the current gametype.");
            return;
        }
        target thread maps\mp\killstreaks\_killstreaks::giveKillstreak(streak_name, false, false, target);
        self iPrintLn("^3[MAXIX]^7 Killstreak given: " + streak_name + " -> " + target.name);
    }
    else if (map_value == -1) { self.maxix_killstreak_page--; self.maxix_menu_cursor = 0; }
    else if (map_value == -2) { self.maxix_killstreak_page++; self.maxix_menu_cursor = 0; }
    else if (map_value == -3)
    {
        self maxix_refresh_killstreak_targets();
        self.maxix_menu_cursor = 0;
        self iPrintLn("^3[MAXIX]^7 Killstreak list refreshed.");
    }
    else if (map_value == -4)
    {
        if (self.maxix_menu_page == "player_killstreaks")
        {
            self.maxix_menu_page = "player_actions";
            self.maxix_menu_cursor = 7;
        }
        else
        {
            self.maxix_menu_page = "main";
            self.maxix_menu_cursor = 6;
        }
    }
    self maxix_draw_menu(false);
}

/* -------------------------- PLAYER MANAGER ----------------------------- */

maxix_refresh_player_targets()
{
    self.maxix_player_targets = [];

    if (!isDefined(level.players))
        return;

    filter_name = "players_all";
    if (isDefined(self.maxix_player_filter)) filter_name = self.maxix_player_filter;

    for (i = 0; i < level.players.size; i++)
    {
        target = level.players[i];
        if (!isDefined(target) || !isDefined(target.name) || target == self) continue;
        if (!isDefined(target.team) || target.team == "spectator" || (isDefined(target.sessionstate) && target.sessionstate == "spectator")) continue;

        target_is_bot = IsAI(target);
        same_team = false;
        if (isDefined(target.team) && isDefined(self.team)) same_team = (target.team == self.team);

        include_target = false;
        if (filter_name == "players_all" && !target_is_bot) include_target = true;
        else if (filter_name == "players_team" && !target_is_bot && same_team) include_target = true;
        else if (filter_name == "players_enemy" && !target_is_bot && !same_team) include_target = true;
        else if (filter_name == "bots_all" && target_is_bot) include_target = true;
        else if (filter_name == "bots_team" && target_is_bot && same_team) include_target = true;
        else if (filter_name == "bots_enemy" && target_is_bot && !same_team) include_target = true;

        if (include_target)
            self.maxix_player_targets[self.maxix_player_targets.size] = target;
    }

    if (self.maxix_player_page < 0) self.maxix_player_page = 0;
    self iPrintLn("^5[MAXIX PLAYERS]^7 Filter " + filter_name + " | matching targets: " + self.maxix_player_targets.size);
}

maxix_build_player_list_items()
{
    self maxix_refresh_player_targets();

    items = [];
    self.maxix_player_menu_map = [];
    page_size = 4;
    start_index = self.maxix_player_page * page_size;
    total_players = self.maxix_player_targets.size;

    if (start_index >= total_players && self.maxix_player_page > 0)
    {
        self.maxix_player_page = 0;
        start_index = 0;
    }

    end_index = start_index + page_size;
    if (end_index > total_players)
    {
        end_index = total_players;
    }

    for (i = start_index; i < end_index; i++)
    {
        target = self.maxix_player_targets[i];
        if (isDefined(target) && isDefined(target.name))
        {
            label = target.name;
            if (IsAI(target)) label += " [BOT]";
            if (target == self) label += " [YOU]";
            items[items.size] = label;
            self.maxix_player_menu_map[self.maxix_player_menu_map.size] = i;
        }
    }

    if (self.maxix_player_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_player_menu_map[self.maxix_player_menu_map.size] = -1;
    }

    if (end_index < total_players)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_player_menu_map[self.maxix_player_menu_map.size] = -2;
    }

    items[items.size] = "REFRESH LIST";
    self.maxix_player_menu_map[self.maxix_player_menu_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_player_menu_map[self.maxix_player_menu_map.size] = -4;

    return items;
}

maxix_build_player_detail_items()
{
    target = self.maxix_selected_player;
    if (!isDefined(target) || !isDefined(target.name))
        return ["TARGET DISCONNECTED", "OPEN PLAYER LIST", "BACK"];

    team_name = "UNKNOWN";
    if (isDefined(target.pers) && isDefined(target.pers["team"])) team_name = target.pers["team"];
    score_value = 0;
    if (isDefined(target.score)) score_value = target.score;
    kills_value = 0;
    deaths_value = 0;
    if (isDefined(target.pers) && isDefined(target.pers["kills"])) kills_value = target.pers["kills"];
    if (isDefined(target.pers) && isDefined(target.pers["deaths"])) deaths_value = target.pers["deaths"];
    weapon_name = target getCurrentWeapon();
    if (!isDefined(weapon_name)) weapon_name = "UNKNOWN";
    status_name = "DEAD / SPECTATING";
    if (isAlive(target)) status_name = "ALIVE";
    health_value = "N/A";
    if (isDefined(target.health)) health_value = target.health;

    return [
        "NAME: " + target.name,
        "TEAM: " + team_name,
        "SCORE: " + score_value,
        "K/D: " + kills_value + "/" + deaths_value,
        "HEALTH: " + health_value,
        "WEAPON: " + weapon_name,
        "STATUS: " + status_name,
        "PLAYER ACTIONS",
        "TARGET LOADOUT",
        "REFRESH INFO",
        "BACK"
    ];
}

maxix_build_player_action_items()
{
    target = self.maxix_selected_player;
    if (!isDefined(target) || !isDefined(target.name))
        return ["TARGET DISCONNECTED", "BACK"];
    return [
        "Teleport To Player",
        "Return To Previous Position",
        "Bring Player To Me",
        "Restore Player Position",
        "Freeze Controls",
        "Disable Weapons",
        "Give Current Weapon",
        "Give Killstreak",
        "Refresh Player",
        "MORE PLAYER ACTIONS >",
        "TARGET LOADOUT",
        "BACK"
    ];
}

maxix_build_player_loadout_items()
{
    target = self.maxix_selected_player;
    items = [];
    self.maxix_player_weapon_targets = [];
    self.maxix_player_weapon_map = [];
    if (!isDefined(target) || !isDefined(target.name))
    {
        items[items.size] = "TARGET DISCONNECTED";
        self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = -5;
        items[items.size] = "BACK";
        self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = -4;
        return items;
    }

    weapons = target GetWeaponsListAll();
    if (isDefined(weapons))
    {
        for (i = 0; i < weapons.size; i++)
        {
            if (isDefined(weapons[i]) && weapons[i] != "none")
                self.maxix_player_weapon_targets[self.maxix_player_weapon_targets.size] = weapons[i];
        }
    }

    page_size = 6;
    total = self.maxix_player_weapon_targets.size;
    start_index = self.maxix_player_weapon_page * page_size;
    if (start_index >= total && self.maxix_player_weapon_page > 0)
    {
        self.maxix_player_weapon_page = 0;
        start_index = 0;
    }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;

    if (total == 0)
    {
        items[items.size] = "NO WEAPONS FOUND";
        self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = self.maxix_player_weapon_targets[i];
            self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = i;
        }
    }
    if (self.maxix_player_weapon_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = -1;
    }
    if (end_index < total)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = -2;
    }
    items[items.size] = "REFRESH LIST";
    self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_player_weapon_map[self.maxix_player_weapon_map.size] = -4;
    return items;
}

maxix_get_preview_page()
{
    switch (self.maxix_menu_cursor)
    {
        case 0: return "player";
        case 1: return "aimbot";
        case 2: return "weapon";
        case 3: return "account";
        case 4: return "movement";
        case 5: return "perks";
        case 6: return "killstreaks";
        case 7: return "players";
        case 8: return "match";
        case 9: return "visuals";
        case 10: return "world_tools";
        case 11: return "themes";
        case 12: return "language";
    }
    return "player";
}

maxix_get_page_items(page_name)
{
    switch (page_name)
    {
        case "player": return ["SUPER SOLDIER (ALL ON)", "God Mode", "Auto Heal", "No Fall Damage", "Invisibility (Hide/Show)", "No Target (Bots Ignore)", "Self Info & Powers >"];
        case "aimbot": return ["Toggle Aimbot", "AIM STYLE >", "TARGET FILTER >", "TARGET PRIORITY >", "TARGET PART >", "ACTIVATION MODE >", "FOV SETTINGS >"];
        case "weapon": return ["Infinite Ammo", "Bottomless Clip", "Explosive Bullets", "Teleport Gun", "Weapon Armory", "WEAPON MODS >"];
        case "account": return ["Colored Class Names >", "Rank 999 + Prestige 10", "UNLOCK ALL PROFILE >", "RANK EDITOR >", "Prestige Editor >", "Unlock Points 5000"];
        case "movement": return ["Toggle Noclip", "Toggle UFO Fly", "Exo Jetpack", "Multi-Jump", "Moon Gravity", "Speed Control >"];
        case "perks": return ["Give All Specialist Perks", "Fast Reload", "Quickdraw", "Lightweight", "Marathon", "Scavenger", "MORE PERKS II >"];
        case "killstreaks": return ["Dynamic Killstreak Arsenal", "Refresh Available Killstreaks"];
        case "players": return ["ALL HUMAN PLAYERS >", "TEAM PLAYERS >", "ENEMY PLAYERS >", "BOT MANAGER >", "Bot Laboratory"];
        case "match": return ["TIME & LOBBY FUN >", "Fast Restart Match", "Full Map Restart", "Score Limit +5", "Time Limit +1", "Combat Tuning >"];
        case "visuals": return ["ESP / WALLHACK & CHEATS >", "Third Person", "Weapon Model", "FOV 90", "FOV 100", "PRO VISUALS >"];
        case "world_tools": return ["Map Teleport Tools", "Bot Laboratory", "Entity Manager", "Vehicle Manager", "Dvar Explorer", "Refresh Menu HUD"];
        case "themes": return ["Orange MAXIX (Default)", "Crimson Red", "Cyber Cyan", "Neon Green", "Royal Purple", "Gold Tactical", "Ice White", "Toggle Rainbow Theme"];
        case "language": return ["English (Default)", "Francais (French)"];
    }
    return ["No preview available"];
}

maxix_get_active_category()
{
    if (self.maxix_menu_page == "main") return self.maxix_menu_cursor;
    if (self.maxix_menu_page == "themes") return 11;
    if (self.maxix_menu_page == "language") return 12;
    if (self.maxix_menu_page == "player" || self.maxix_menu_page == "self_info" || self.maxix_menu_page == "protection" || self.maxix_menu_page == "self_powers") return 0;
    if (self.maxix_menu_page == "aimbot" || self.maxix_menu_page == "aimbot_style" || self.maxix_menu_page == "aimbot_filter" || self.maxix_menu_page == "aimbot_priority" || self.maxix_menu_page == "aimbot_part" || self.maxix_menu_page == "aimbot_activation" || self.maxix_menu_page == "aimbot_fov") return 1;
    if (self.maxix_menu_page == "weapon" || self.maxix_menu_page == "weapon_mods" || self.maxix_menu_page == "weapon_list" || self.maxix_menu_page == "weapon_catalog" || self.maxix_menu_page == "weapon_tools" || self.maxix_menu_page == "weapon_stats" || self.maxix_menu_page == "loadout") return 2;
    if (self.maxix_menu_page == "account" || self.maxix_menu_page == "colored_classes" || self.maxix_menu_page == "progression" || self.maxix_menu_page == "unlock_confirm" || self.maxix_menu_page == "prestige" || self.maxix_menu_page == "prestige2" || self.maxix_menu_page == "prestige_custom" || self.maxix_menu_page == "progression_rank" || self.maxix_menu_page == "rank_custom" || self.maxix_menu_page == "progression_xp" || self.maxix_menu_page == "xp_custom" || self.maxix_menu_page == "progression_weapon" || self.maxix_menu_page == "progression_stats" || self.maxix_menu_page == "profile_snapshot") return 3;
    if (self.maxix_menu_page == "movement" || self.maxix_menu_page == "move_perms" || self.maxix_menu_page == "speed" || self.maxix_menu_page == "gravity" || self.maxix_menu_page == "teleport" || self.maxix_menu_page == "jump_control" || self.maxix_menu_page == "jump_custom" || self.maxix_menu_page == "air_control") return 4;
    if (self.maxix_menu_page == "perks" || self.maxix_menu_page == "perks2" || self.maxix_menu_page == "perks3" || self.maxix_menu_page == "perks4" || self.maxix_menu_page == "perks5") return 5;
    if (self.maxix_menu_page == "killstreaks") return 6;
    if (self.maxix_menu_page == "players" || self.maxix_menu_page == "bots" || self.maxix_menu_page == "player_list" || self.maxix_menu_page == "player_group_actions" || self.maxix_menu_page == "all_players" || self.maxix_menu_page == "player_detail" || self.maxix_menu_page == "player_actions" || self.maxix_menu_page == "player_actions2" || self.maxix_menu_page == "player_actions3" || self.maxix_menu_page == "player_weapon_catalog" || self.maxix_menu_page == "player_killstreaks" || self.maxix_menu_page == "player_perks" || self.maxix_menu_page == "player_bot" || self.maxix_menu_page == "player_bot2" || self.maxix_menu_page == "player_bot3" || self.maxix_menu_page == "player_bot4" || self.maxix_menu_page == "player_loadout") return 7;
    if (self.maxix_menu_page == "match" || self.maxix_menu_page == "match_rules" || self.maxix_menu_page == "match_admin" || self.maxix_menu_page == "match_fun" || self.maxix_menu_page == "combat" || self.maxix_menu_page == "combat2") return 8;
    if (self.maxix_menu_page == "visuals" || self.maxix_menu_page == "visuals_pro" || self.maxix_menu_page == "esp_mods" || self.maxix_menu_page == "hud" || self.maxix_menu_page == "vision" || self.maxix_menu_page == "filters") return 9;
    if (self.maxix_menu_page == "world_tools" || self.maxix_menu_page == "world" || self.maxix_menu_page == "maptools" || self.maxix_menu_page == "entity" || self.maxix_menu_page == "entity_list" || self.maxix_menu_page == "entity_detail" || self.maxix_menu_page == "vehiclescan" || self.maxix_menu_page == "vehicle_list" || self.maxix_menu_page == "vehicle_detail" || self.maxix_menu_page == "vehicle_spawners" || self.maxix_menu_page == "vehicle_spawner_detail" || self.maxix_menu_page == "vehicle_nodes" || self.maxix_menu_page == "vehicle_node_detail" || self.maxix_menu_page == "fx" || self.maxix_menu_page == "fx_assets" || self.maxix_menu_page == "audio_assets" || self.maxix_menu_page == "tools" || self.maxix_menu_page == "debug" || self.maxix_menu_page == "diagnostics" || self.maxix_menu_page == "dvarlab" || self.maxix_menu_page == "dvarlab2" || self.maxix_menu_page == "dvarlab3" || self.maxix_menu_page == "dvar_groups" || self.maxix_menu_page == "dvar_list" || self.maxix_menu_page == "dvar_detail" || self.maxix_menu_page == "botlab" || self.maxix_menu_page == "botlab_difficulty" || self.maxix_menu_page == "botlab_personality" || self.maxix_menu_page == "botlab_flags") return 10;
    return 0;
}

maxix_get_page_title()
{
    switch (self.maxix_menu_page)
    {
        case "main": return "OVERVIEW";
        case "player": return "SELF OPTIONS";
        case "self_info": return "SELF INFO & POWERS";
        case "account": return "ACCOUNT & CLASSES";
        case "move_perms": return "MOVE PERMISSIONS";
        case "world_tools": return "WORLD & TOOLS";
        case "protection": return "PLAYER PROTECTION";
        case "self_powers": return "FUN & POWERS";
        case "weapon": return "WEAPON MANAGER";
        case "weapon_mods": return "SPECIAL WEAPON MODS";
        case "weapon_list": return "OWNED WEAPONS";
        case "weapon_catalog": return "WEAPON ARMORY";
        case "weapon_tools": return "WEAPON TOOLS";
        case "weapon_stats": return "WEAPON INTELLIGENCE";
        case "loadout": return "LOADOUT MANAGER";
        case "colored_classes": return "COLORED CLASS NAMES";
        case "themes": return "MENU THEMES";
        case "language": return "LANGUAGE";
        case "killstreaks": return "KILLSTREAK ARSENAL";
        case "player_killstreaks": return "GIVE KILLSTREAK";
        case "visuals": return "VISUAL OPTIONS";
        case "visuals_pro": return "PRO VISUALS";
        case "hud": return "HUD / RADAR";
        case "filters": return "COLOR FILTERS";
        case "vision": return "VISION PRESETS";
        case "movement": return "MOVEMENT CONTROL";
        case "jump_control": return "JUMP / SUPER JUMP";
        case "jump_custom": return "CUSTOM SUPER JUMP";
        case "air_control": return "NOCLIP / UFO FLIGHT";
        case "speed": return "SPEED PRESETS";
        case "gravity": return "SERVER GRAVITY";
        case "teleport": return "TELEPORT TOOLS";
        case "perks": return "PERK MANAGER I";
        case "perks2": return "PERK MANAGER II";
        case "perks3": return "PERK MANAGER III";
        case "perks4": return "PERK MANAGER IV";
        case "perks5": return "PERK MANAGER V";
        case "players": return "PLAYER GROUPS";
        case "bots": return "BOT GROUPS";
        case "player_list": return "FILTERED PLAYER LIST";
        case "player_group_actions": return "GROUP ACTIONS";
        case "all_players": return "ALL PLAYERS MANAGER";
        case "player_detail": return "PLAYER DETAILS";
        case "player_actions": return "PLAYER ACTIONS I";
        case "player_actions2": return "PLAYER ACTIONS II";
        case "player_actions3": return "ADVANCED TARGET TOOLS";
        case "player_weapon_catalog": return "TARGET WEAPON ARMORY";
        case "player_perks": return "TARGET PERKS";
        case "player_bot": return "BOT CONTROLS";
        case "player_bot2": return "BOT AI CONTROLS II";
        case "player_bot3": return "BOT DIFFICULTY / PERSONALITY";
        case "player_bot4": return "BOT AI TUNING";
        case "player_loadout": return "TARGET LOADOUT";
        case "match": return "MATCH CONTROL";
        case "match_rules": return "MATCH RULES";
        case "match_admin": return "TEAM ADMINISTRATION";
        case "match_fun": return "TIME & LOBBY FUN";
        case "esp_mods": return "ESP & WALLHACK";
        case "world": return "WORLD CONTROL";
        case "maptools": return "MAP TELEPORTS";
        case "entity": return "ENTITY MANAGER";
        case "entity_list": return "MAP MODEL BROWSER";
        case "entity_detail": return "ENTITY DETAILS";
        case "vehiclescan": return "VEHICLE MANAGER";
        case "vehicle_list": return "ACTIVE VEHICLES";
        case "vehicle_detail": return "VEHICLE DETAILS";
        case "vehicle_spawners": return "VEHICLE SPAWNERS";
        case "vehicle_spawner_detail": return "SPAWNER DETAILS";
        case "vehicle_nodes": return "VEHICLE PATH NODES";
        case "vehicle_node_detail": return "NODE DETAILS";
        case "fx": return "EFFECTS LAB";
        case "fx_assets": return "FX CATALOG";
        case "audio_assets": return "AUDIO CATALOG";
        case "combat": return "COMBAT TUNING";
        case "combat2": return "ADVANCED COMBAT";
        case "aimbot": return "AIMBOT ENGINE";
        case "aimbot_style": return "AIMBOT STYLE";
        case "aimbot_filter": return "AIMBOT TARGET FILTER";
        case "aimbot_priority": return "AIMBOT TARGET PRIORITY";
        case "aimbot_part": return "AIMBOT HIT LOCATION";
        case "aimbot_activation": return "AIMBOT ACTIVATION";
        case "aimbot_fov": return "AIMBOT FIELD OF VIEW";
        case "tools": return "TOOLS / UTILITIES";
        case "progression": return "PROFILE PROGRESSION";
        case "unlock_confirm": return "CONFIRM PROFILE UNLOCK";
        case "prestige": return "PRESTIGE EDITOR I";
        case "prestige2": return "PRESTIGE EDITOR II";
        case "prestige_custom": return "CUSTOM PRESTIGE EDITOR";
        case "progression_rank": return "RANK EDITOR";
        case "rank_custom": return "CUSTOM RANK EDITOR";
        case "progression_xp": return "XP EDITOR";
        case "xp_custom": return "CUSTOM XP EDITOR";
        case "progression_weapon": return "WEAPON XP EDITOR";
        case "progression_stats": return "PROFILE STAT EDITOR";
        case "profile_snapshot": return "PROFILE BACKUP";
        case "debug": return "DEBUG TOOLS";
        case "diagnostics": return "SERVER DIAGNOSTICS";
        case "dvarlab": return "DVAR PRESET LAB";
        case "dvarlab2": return "DVAR PRESETS II";
        case "dvarlab3": return "COMBAT DVAR PRESETS";
        case "dvar_groups": return "DVAR GROUPS";
        case "dvar_list": return "DVAR LIST";
        case "dvar_detail": return "DVAR INSPECTOR";
        case "botlab": return "BOT LABORATORY";
        case "botlab_difficulty": return "GLOBAL BOT DIFFICULTY";
        case "botlab_personality": return "GLOBAL BOT PERSONALITY";
        case "botlab_flags": return "GLOBAL BOT AI FLAGS";
    }
    return "MAXIX";
}

/* ----------------------------- MENU DRAW -------------------------------- */

maxix_draw_menu(animate)
{
    if (!isDefined(self.maxix_hud_ready) || !self.maxix_hud_ready) return;
    if (!isDefined(animate)) animate = true;

    categories = self maxix_get_categories();
    active_category = self maxix_get_active_category();

    if (self.maxix_menu_page == "main")
    {
        if (self.maxix_menu_cursor < 0) self.maxix_menu_cursor = categories.size - 1;
        if (self.maxix_menu_cursor >= categories.size) self.maxix_menu_cursor = 0;
        active_category = self.maxix_menu_cursor;
        preview_page = self maxix_get_preview_page();
        display_items = self maxix_get_page_items(preview_page);
    }
    else
    {
        display_items = self maxix_get_menu_items();
        if (self.maxix_menu_cursor < 0) self.maxix_menu_cursor = display_items.size - 1;
        if (self.maxix_menu_cursor >= display_items.size) self.maxix_menu_cursor = 0;
    }

    // Listes multilignes protégées contre les overflows (traduites automatiquement si FR)
    nav_output = "";
    for (i = 0; i < categories.size; i++)
    {
        nav_output += maxix_clip_label(self maxix_tr(categories[i]), 13);
        if (i < categories.size - 1) nav_output += "\n";
    }
    if (!isDefined(self.maxix_last_nav_text) || self.maxix_last_nav_text != nav_output)
    {
        self.maxix_last_nav_text = nav_output;
        self maxix_set_safe_text(self.maxix_nav_text, nav_output);
    }

    option_output = "";
    for (j = 0; j < display_items.size; j++)
    {
        option_output += maxix_clip_label(self maxix_tr(display_items[j]), 24);
        if (j < display_items.size - 1) option_output += "\n";
    }
    if (!isDefined(self.maxix_last_option_text) || self.maxix_last_option_text != option_output)
    {
        self.maxix_last_option_text = option_output;
        self maxix_set_safe_text(self.maxix_option_text, option_output);
    }

    // Alignement 12 px exact + contraste colonne active
    if (self.maxix_menu_page == "main")
    {
        nav_y = self.maxix_ui_list_y + (active_category * self.maxix_ui_line_h);
        self maxix_position_highlight(self.maxix_ui_nav_hl_x, self.maxix_ui_nav_hl_w, nav_y, animate);

        self.maxix_nav_text.color = (0.96, 0.98, 1.0);
        self.maxix_option_text.color = (0.58, 0.65, 0.72);
    }
    else
    {
        opt_y = self.maxix_ui_list_y + (self.maxix_menu_cursor * self.maxix_ui_line_h);
        self maxix_position_highlight(self.maxix_ui_opt_hl_x, self.maxix_ui_opt_hl_w, opt_y, animate);

        self.maxix_nav_text.color = (0.56, 0.62, 0.68);
        self.maxix_option_text.color = (0.96, 0.98, 1.0);
    }

    // Statut dynamique coloré (ligne 1 du footer)
    status_text = self maxix_get_item_status();
    display_status = self maxix_tr(status_text);
    if (!isDefined(self.maxix_last_status_text) || self.maxix_last_status_text != display_status)
    {
        self.maxix_last_status_text = display_status;
        self maxix_set_safe_text(self.maxix_status, display_status);
    }
    self.maxix_status.color = self maxix_get_status_color(status_text);
}

maxix_get_status_color(status_text)
{
    if (status_text == "STATUS: ON" || status_text == "STATUS: ACTIVE" || status_text == "STATUS: CUSTOM")
        return (0.30, 0.95, 0.45);
    if (status_text == "STATUS: OFF" || status_text == "STATUS: INACTIVE")
        return (1.0, 0.42, 0.36);
    if (status_text == "STATUS: PARTIAL")
        return (1.0, 0.72, 0.20);
    // READY et AUTO sont volontairement bleu clair.
    return (0.75, 0.86, 0.96);
}

maxix_get_item_status()
{
    page_name = self.maxix_menu_page;
    index = self.maxix_menu_cursor;

    // Seulement huit chaînes de statut fixes : aucune donnée, nom ou valeur dynamique.
    if (page_name == "main") return "STATUS: READY";
    if (page_name == "diagnostics" && index == 6) return "STATUS: ACTIVE";

    if (page_name == "language")
    {
        if (index == 0) { if (!isDefined(self.maxix_lang) || self.maxix_lang != "fr") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        if (index == 1) { if (isDefined(self.maxix_lang) && self.maxix_lang == "fr") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        return "STATUS: READY";
    }

    if (page_name == "self_powers")
    {
        if (index == 1) { if (self.maxix_invisible_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (self.maxix_notarget_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 3) { if (self.maxix_jetpack_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4) { if (self.maxix_multijump_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 5) { if (self.maxix_moon_mode_active) return "STATUS: ON"; return "STATUS: OFF"; }
        return "STATUS: READY";
    }

    if (page_name == "weapon_mods")
    {
        if (index == 0) { if (self.maxix_rocket_gun_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1) { if (self.maxix_grenade_gun_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (self.maxix_explosive_bullets_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 3) { if (self.maxix_teleport_gun_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4) { if (self.maxix_norecoil_active) return "STATUS: ON"; return "STATUS: OFF"; }
        return "STATUS: READY";
    }

    if (page_name == "esp_mods")
    {
        if (index == 0) { if (self.maxix_esp_mode == "enemies") return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1) { if (self.maxix_esp_mode == "all") return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) return "STATUS: CUSTOM";
        if (index == 3) { if (self.maxix_uav_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4) { if (self.maxix_oneshot_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 5) { if (self.maxix_super_melee_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 6) { if (self.maxix_killaura_active) return "STATUS: ON"; return "STATUS: OFF"; }
        return "STATUS: READY";
    }

    if (page_name == "visuals_pro")
    {
        if (index == 3) { if (getDvarInt("r_fullbright")) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4) { if (getDvarInt("cg_laserForceOn")) return "STATUS: ON"; return "STATUS: OFF"; }
        return "STATUS: CUSTOM";
    }

    if (page_name == "match_fun")
    {
        if (index == 9) { if (self.maxix_enemies_frozen) return "STATUS: ON"; return "STATUS: OFF"; }
        return "STATUS: READY";
    }

    if (page_name == "protection")
    {
        if (index == 0) { if (self.maxix_godmode_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1) { if (self.maxix_autoheal_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (getDvarInt("jump_enableFallDamage") == 0) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4) { if (self.maxix_health_overdrive) return "STATUS: CUSTOM"; return "STATUS: INACTIVE"; }
    }

    if (page_name == "prestige_custom" || page_name == "rank_custom" || page_name == "xp_custom" || page_name == "jump_custom")
        return "STATUS: CUSTOM";

    if (page_name == "botlab" && index == 0)
    {
        if (self.maxix_bot_spawn_team == "auto") return "STATUS: AUTO";
        return "STATUS: CUSTOM";
    }

    if (page_name == "aimbot_style" || page_name == "aimbot_filter" || page_name == "aimbot_priority" ||
        page_name == "aimbot_part" || page_name == "aimbot_activation" || page_name == "aimbot_fov")
        return "STATUS: CUSTOM";

    if (page_name == "themes")
    {
        if (index == 7) { if (self.maxix_theme_rainbow_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (self.maxix_theme_rainbow_active) return "STATUS: ACTIVE";
        return "STATUS: CUSTOM";
    }
    if (page_name == "colored_classes") return "STATUS: CUSTOM";
    if (page_name == "players" || page_name == "bots" || page_name == "player_list") return "STATUS: READY";

    if (page_name == "player_group_actions")
    {
        total_group = self maxix_count_player_group(self.maxix_player_group);
        if (total_group <= 0) return "STATUS: READY";
        if (index == 1 || index == 2)
        {
            enabled_group = self maxix_count_group_flag(self.maxix_player_group, "godmode");
            if (enabled_group == total_group) return "STATUS: ON";
            if (enabled_group > 0) return "STATUS: PARTIAL";
            return "STATUS: OFF";
        }
        if (index == 3 || index == 4)
        {
            enabled_group = self maxix_count_group_flag(self.maxix_player_group, "autoheal");
            if (enabled_group == total_group) return "STATUS: ON";
            if (enabled_group > 0) return "STATUS: PARTIAL";
            return "STATUS: OFF";
        }
        return "STATUS: READY";
    }

    if (page_name == "jump_control")
    {
        if (index >= 3 && index <= 6)
        {
            heights = [60, 80, 120, 160];
            if (getDvarInt("jump_height") == heights[index - 3]) return "STATUS: ACTIVE";
        }
        if (index == 7) return "STATUS: CUSTOM";
        if (index == 8) return "STATUS: READY";
    }

    if (page_name == "air_control")
    {
        if (index == 0 || index == 2) { if (self.maxix_noclip_active) return "STATUS: ACTIVE"; return "STATUS: INACTIVE"; }
        if (index == 1 || index == 3) { if (self.maxix_ufo_active) return "STATUS: ACTIVE"; return "STATUS: INACTIVE"; }
    }

    if (page_name == "player")
    {
        if (index == 1) { if (self.maxix_godmode_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (self.maxix_autoheal_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 3) { if (getDvarInt("jump_enableFallDamage") == 0) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4) { if (self.maxix_invisible_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 5) { if (self.maxix_notarget_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 6) { if (self.maxix_health_overdrive) return "STATUS: CUSTOM"; return "STATUS: INACTIVE"; }
    }

    if (page_name == "visuals")
    {
        if (index == 1) { if (getDvarInt("camera_thirdPerson")) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (getDvarInt("cg_drawGun")) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 3 || index == 4) return "STATUS: ACTIVE";
    }

    if (page_name == "filters")
    {
        if (index >= 0 && index <= 3)
        {
            if (getDvarInt("r_filmTweakEnable") && getDvarInt("r_filmUseTweaks")) return "STATUS: ON";
            return "STATUS: OFF";
        }
        if (index == 6) { if (getDvarInt("r_filmTweakInvert")) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "hud")
    {
        dvars = ["compass", "cg_drawCrosshair", "cg_drawFriendlyNames", "cg_drawDamageDirection", "bg_compassShowEnemies"];
        if (index >= 0 && index < 5) { if (getDvarInt(dvars[index])) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "weapon")
    {
        if (index == 0) { if (self.maxix_infinite_ammo_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1) { if (self.maxix_bottomless_clip_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (self.maxix_explosive_bullets_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 3) { if (self.maxix_teleport_gun_active) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (page_name == "weapon_tools" && index == 8) { if (self.maxix_weapon_switch_disabled) return "STATUS: ON"; return "STATUS: OFF"; }

    if (page_name == "movement")
    {
        if (index == 0) { if (self.maxix_noclip_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1) { if (self.maxix_ufo_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (self.maxix_jetpack_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 3) { if (self.maxix_multijump_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4) { if (self.maxix_moon_mode_active) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "move_perms")
    {
        if (index == 0) { if (self.maxix_jump_allowed) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1) { if (self.maxix_sprint_allowed) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (self.maxix_ads_allowed) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (page_name == "speed") { if (self.maxix_speed_scale_active) return "STATUS: CUSTOM"; return "STATUS: INACTIVE"; }
    if (page_name == "gravity") { if (self.maxix_gravity_active) return "STATUS: CUSTOM"; return "STATUS: INACTIVE"; }

    if (page_name == "vision")
    {
        if (index == 0 && self.maxix_vision_mode == "black_bw") return "STATUS: ACTIVE";
        if (index == 1 && self.maxix_vision_mode == "end_game") return "STATUS: ACTIVE";
        if (index == 2) { if (self.maxix_thermal_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 4 && self.maxix_vision_mode == "base") return "STATUS: ACTIVE";
    }

    if (page_name == "perks")
    {
        perk_names = self maxix_get_current_perk_names();
        if (index >= 1 && (index - 1) < perk_names.size) { if (self _hasPerk(perk_names[index - 1])) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (page_name == "perks2" || page_name == "perks3" || page_name == "perks4" || page_name == "perks5")
    {
        perk_names = self maxix_get_current_perk_names();
        if (index >= 0 && index < perk_names.size) { if (self _hasPerk(perk_names[index])) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "combat")
    {
        if (index == 0) { if (self.maxix_combat_bullet_damage) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1) { if (self.maxix_combat_explosion_radius) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 2) { if (self.maxix_combat_penetration) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 3) { if (self.maxix_combat_knockback) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "aimbot")
    {
        if (index == 0) { if (self.maxix_aimbot_active) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 1 || index == 2 || index == 3 || index == 4 || index == 5 || index == 6) return "STATUS: CUSTOM";
        if (index == 7) { if (self.maxix_aimassist_enabled) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "progression" || page_name == "unlock_confirm" || page_name == "prestige" || page_name == "prestige2" ||
        page_name == "progression_rank" || page_name == "progression_xp" || page_name == "progression_weapon" || page_name == "progression_stats")
        return "STATUS: READY";

    if (page_name == "profile_snapshot" && index <= 1)
    {
        if (self.maxix_profile_snapshot_saved) return "STATUS: READY";
        return "STATUS: INACTIVE";
    }

    if (page_name == "player_actions")
    {
        target = self.maxix_selected_player;
        if (index == 4 && isDefined(target)) { if (isDefined(target.maxix_frozen_by_maxix) && target.maxix_frozen_by_maxix) return "STATUS: ON"; return "STATUS: OFF"; }
        if (index == 5 && isDefined(target)) { if (isDefined(target.maxix_weapons_disabled_by_maxix) && target.maxix_weapons_disabled_by_maxix) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "player_actions3")
    {
        target = self.maxix_selected_player;
        if (isDefined(target) && isDefined(target.name))
        {
            if (index == 0) { if (isDefined(target.maxix_target_godmode_active) && target.maxix_target_godmode_active) return "STATUS: ON"; return "STATUS: OFF"; }
            if (index == 1) { if (isDefined(target.maxix_target_autoheal_active) && target.maxix_target_autoheal_active) return "STATUS: ON"; return "STATUS: OFF"; }
            if (index >= 2 && index <= 4) return "STATUS: CUSTOM";
        }
    }

    if (page_name == "all_players")
    {
        if (index == 1 || index == 2)
        {
            enabled_count = self maxix_count_all_player_flags("godmode");
            total_count = self maxix_count_other_players();
            if (total_count > 0 && enabled_count == total_count) return "STATUS: ON";
            if (enabled_count > 0) return "STATUS: PARTIAL";
            return "STATUS: OFF";
        }
        if (index == 3 || index == 4)
        {
            enabled_count = self maxix_count_all_player_flags("autoheal");
            total_count = self maxix_count_other_players();
            if (total_count > 0 && enabled_count == total_count) return "STATUS: ON";
            if (enabled_count > 0) return "STATUS: PARTIAL";
            return "STATUS: OFF";
        }
    }

    if (page_name == "player_perks")
    {
        target = self.maxix_selected_player;
        perk_names = ["specialty_fastreload", "specialty_lightweight", "specialty_marathon", "specialty_fastoffhand", "specialty_scavenger", "specialty_stalker"];
        if (isDefined(target) && index >= 0 && index < 6) { if (target _hasPerk(perk_names[index])) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "dvarlab")
    {
        dvars = ["bg_bunnyHopAuto", "bg_climbAnything", "g_allowvote"];
        if (index >= 0 && index < 3) { if (getDvarInt(dvars[index])) return "STATUS: ON"; return "STATUS: OFF"; }
    }

    if (page_name == "loadout")
    {
        if (index == 2 || index == 3 || index == 7) { if (self.maxix_loadout_saved) return "STATUS: READY"; return "STATUS: INACTIVE"; }
    }

    if (page_name == "tools" && index == 4) return "STATUS: READY";
    return "STATUS: READY";
}

maxix_get_current_perk_names()
{
    if (self.maxix_menu_page == "perks")
        return ["specialty_fastreload", "specialty_quickdraw", "specialty_lightweight", "specialty_marathon", "specialty_scavenger", "specialty_stalker"];
    if (self.maxix_menu_page == "perks2")
        return ["specialty_fastoffhand", "specialty_fastsprintrecovery", "specialty_quickswap", "specialty_moredamage", "specialty_bulletdamage", "specialty_falldamage"];
    if (self.maxix_menu_page == "perks3")
        return ["specialty_regenfaster", "specialty_blindeye", "specialty_gpsjammer", "specialty_noplayertarget", "specialty_throwback", "specialty_bulletaccuracy"];
    if (self.maxix_menu_page == "perks4")
        return ["specialty_extraammo", "specialty_hardline", "specialty_coldblooded", "specialty_incog", "specialty_twoprimaries", "specialty_extra_equipment"];
    if (self.maxix_menu_page == "perks5")
        return ["specialty_deadeye", "specialty_explosivebullets", "specialty_armorpiercing", "specialty_detectexplosive", "specialty_silentkill", "specialty_sharp_focus"];
    return ["specialty_fastreload", "specialty_lightweight", "specialty_marathon", "specialty_fastoffhand", "specialty_scavenger", "specialty_stalker"];
}

/* ----------------------------- MENU STATE ------------------------------- */

maxix_hud_is_intact()
{
    if (!isDefined(self.maxix_hud_ready) || !self.maxix_hud_ready) return false;
    if (!isDefined(self.maxix_panel) || !isDefined(self.maxix_brand)) return false;
    if (!isDefined(self.maxix_nav_title) || !isDefined(self.maxix_option_title)) return false;
    if (!isDefined(self.maxix_nav_text) || !isDefined(self.maxix_option_text)) return false;
    if (!isDefined(self.maxix_status) || !isDefined(self.maxix_controls)) return false;
    return true;
}

maxix_open_menu()
{
    // Libère la bannière de bienvenue si le joueur ouvre le menu immédiatement
    self maxix_destroy_welcome_banner();

    if (!self maxix_hud_is_intact())
    {
        self maxix_create_hud();
    }

    self.maxix_menu_open = true;
    self.maxix_menu_page = "main";
    self.maxix_menu_cursor = 0;
    self maxix_set_hud_visible(true);
    self maxix_draw_menu(false);
}

maxix_close_menu()
{
    self.maxix_menu_open = false;
    self maxix_set_hud_visible(false);
    if (isDefined(level.maxix_string_table) && level.maxix_string_table.size >= 45)
        self maxix_flush_overflow(undefined);
}

maxix_go_back()
{
    page = self.maxix_menu_page;
    parent = "main";
    parent_cursor = self maxix_get_active_category();

    if (page == "main")
    {
        self maxix_close_menu();
        return;
    }

    if (page == "weapon_list") { parent = "loadout"; parent_cursor = 0; }
    else if (page == "weapon_catalog") { parent = "weapon"; parent_cursor = 4; }
    else if (page == "weapon_tools") { parent = "loadout"; parent_cursor = 1; }
    else if (page == "weapon_mods") { parent = "weapon"; parent_cursor = 6; }
    else if (page == "loadout") { parent = "weapon"; parent_cursor = 7; }
    else if (page == "weapon_stats") { parent = "weapon_tools"; parent_cursor = 10; }
    else if (page == "self_info") { parent = "player"; parent_cursor = 8; }
    else if (page == "self_powers") { parent = "player"; parent_cursor = 8; }
    else if (page == "protection") { parent = "self_info"; parent_cursor = 8; }
    else if (page == "visuals_pro") { parent = "visuals"; parent_cursor = 5; }
    else if (page == "esp_mods") { parent = "visuals"; parent_cursor = 0; }
    else if (page == "hud") { parent = "visuals"; parent_cursor = 6; }
    else if (page == "vision") { parent = "visuals"; parent_cursor = 7; }
    else if (page == "filters") { parent = "visuals"; parent_cursor = 8; }
    else if (page == "match_fun") { parent = "match"; parent_cursor = 0; }
    else if (page == "match_rules") { parent = "match"; parent_cursor = 7; }
    else if (page == "match_admin") { parent = "match"; parent_cursor = 8; }
    else if (page == "combat") { parent = "match"; parent_cursor = 9; }
    else if (page == "combat2") { parent = "combat"; parent_cursor = 4; }
    else if (page == "player_killstreaks") { parent = "player_actions"; parent_cursor = 7; }
    else if (page == "killstreaks") { parent = "main"; parent_cursor = 6; }
    else if (page == "perks2") { parent = "perks"; parent_cursor = 7; }
    else if (page == "perks3") { parent = "perks2"; parent_cursor = 6; }
    else if (page == "perks4") { parent = "perks3"; parent_cursor = 6; }
    else if (page == "perks5") { parent = "perks4"; parent_cursor = 6; }
    else if (page == "all_players") { parent = "players"; parent_cursor = 3; }
    else if (page == "bots") { parent = "players"; parent_cursor = 6; }
    else if (page == "player_list") { parent = self.maxix_player_list_parent; parent_cursor = self.maxix_player_list_parent_cursor; }
    else if (page == "player_group_actions") { parent = self.maxix_player_group_parent; parent_cursor = self.maxix_player_group_parent_cursor; }
    else if (page == "player_actions") { parent = "player_detail"; parent_cursor = 7; }
    else if (page == "player_actions2") { parent = "player_actions"; parent_cursor = 9; }
    else if (page == "player_actions3") { parent = "player_actions2"; parent_cursor = 10; }
    else if (page == "player_weapon_catalog") { parent = self.maxix_player_armory_parent; parent_cursor = self.maxix_player_armory_parent_cursor; if (!isDefined(parent) || parent == "") { parent = "player_actions3"; parent_cursor = 5; } }
    else if (page == "player_perks" || page == "player_bot") { parent = "player_actions2"; if (page == "player_perks") parent_cursor = 7; else parent_cursor = 8; }
    else if (page == "player_bot2") { parent = "player_bot"; parent_cursor = 7; }
    else if (page == "player_bot3") { parent = "player_bot2"; parent_cursor = 8; }
    else if (page == "player_bot4") { parent = "player_bot3"; parent_cursor = 8; }
    else if (page == "player_loadout")
    {
        parent = self.maxix_player_loadout_parent;
        parent_cursor = self.maxix_player_loadout_parent_cursor;
        if (!isDefined(parent) || parent == "") { parent = "player_actions"; parent_cursor = 10; }
    }
    else if (page == "player_detail") { parent = "player_list"; parent_cursor = self.maxix_player_list_cursor; self.maxix_selected_player = undefined; }
    else if (page == "players") { parent = "main"; parent_cursor = 7; }
    else if (page == "jump_control") { parent = "movement"; parent_cursor = 5; }
    else if (page == "jump_custom") { parent = "jump_control"; parent_cursor = 7; }
    else if (page == "speed") { parent = "movement"; parent_cursor = 6; }
    else if (page == "gravity") { parent = "movement"; parent_cursor = 7; }
    else if (page == "teleport") { parent = "movement"; parent_cursor = 8; }
    else if (page == "move_perms") { parent = "movement"; parent_cursor = 9; }
    else if (page == "air_control") { parent = "move_perms"; parent_cursor = 5; }
    else if (page == "maptools") { parent = "world_tools"; parent_cursor = 0; }
    else if (page == "entity") { parent = "world_tools"; parent_cursor = 2; }
    else if (page == "entity_list") { parent = "entity"; parent_cursor = 0; }
    else if (page == "entity_detail") { parent = "entity_list"; parent_cursor = 0; }
    else if (page == "vehiclescan") { parent = "world_tools"; parent_cursor = 3; }
    else if (page == "vehicle_list") { parent = "vehiclescan"; parent_cursor = 0; }
    else if (page == "vehicle_detail") { parent = "vehicle_list"; parent_cursor = 0; }
    else if (page == "vehicle_spawners") { parent = "vehiclescan"; parent_cursor = 1; }
    else if (page == "vehicle_spawner_detail") { parent = "vehicle_spawners"; parent_cursor = 0; }
    else if (page == "vehicle_nodes") { parent = "vehiclescan"; parent_cursor = 2; }
    else if (page == "vehicle_node_detail") { parent = "vehicle_nodes"; parent_cursor = 0; }
    else if (page == "fx") { parent = "world_tools"; parent_cursor = 4; }
    else if (page == "world") { parent = "world_tools"; parent_cursor = 5; }
    else if (page == "fx_assets") { parent = "world"; parent_cursor = 4; }
    else if (page == "audio_assets") { parent = "world"; parent_cursor = 5; }
    else if (page == "dvarlab") { parent = "world_tools"; parent_cursor = 6; }
    else if (page == "dvarlab2") { parent = "dvarlab"; parent_cursor = 6; }
    else if (page == "dvarlab3") { parent = "dvarlab2"; parent_cursor = 9; }
    else if (page == "dvar_groups") { parent = "world_tools"; parent_cursor = 7; }
    else if (page == "dvar_list") { parent = "dvar_groups"; parent_cursor = self.maxix_dvar_group_index; }
    else if (page == "dvar_detail") { parent = "dvar_list"; parent_cursor = self.maxix_dvar_last_cursor; }
    else if (page == "tools") { parent = "world_tools"; parent_cursor = 8; }
    else if (page == "debug") { parent = "tools"; parent_cursor = 0; }
    else if (page == "diagnostics") { parent = "tools"; parent_cursor = 1; }
    else if (page == "botlab") { parent = "world_tools"; parent_cursor = 1; }
    else if (page == "botlab_difficulty") { parent = "botlab"; parent_cursor = 7; }
    else if (page == "botlab_personality") { parent = "botlab"; parent_cursor = 8; }
    else if (page == "botlab_flags") { parent = "botlab"; parent_cursor = 9; }
    else if (page == "aimbot") { parent = "main"; parent_cursor = 1; }
    else if (page == "aimbot_style" || page == "aimbot_filter" || page == "aimbot_priority" || page == "aimbot_part" || page == "aimbot_activation" || page == "aimbot_fov") { parent = "aimbot"; parent_cursor = 0; }
    else if (page == "colored_classes") { parent = "account"; parent_cursor = 0; }
    else if (page == "unlock_confirm") { parent = "account"; parent_cursor = 2; }
    else if (page == "progression_rank") { parent = "account"; parent_cursor = 3; }
    else if (page == "rank_custom") { parent = "progression_rank"; parent_cursor = 9; }
    else if (page == "prestige") { parent = "account"; parent_cursor = 4; }
    else if (page == "prestige2") { parent = "prestige"; parent_cursor = 7; }
    else if (page == "prestige_custom")
    {
        parent = "prestige";
        parent_cursor = 8;
        if (self.maxix_custom_prestige_source == "prestige2") { parent = "prestige2"; parent_cursor = 6; }
    }
    else if (page == "progression_xp") { parent = "account"; parent_cursor = 5; }
    else if (page == "xp_custom") { parent = "progression_xp"; parent_cursor = 9; }
    else if (page == "progression_weapon") { parent = "account"; parent_cursor = 6; }
    else if (page == "progression") { parent = "account"; parent_cursor = 8; }
    else if (page == "progression_stats") { parent = "progression"; parent_cursor = 6; }
    else if (page == "profile_snapshot") { parent = "progression"; parent_cursor = 7; }
    else if (page == "account") { parent = "main"; parent_cursor = 3; }
    else if (page == "world_tools") { parent = "main"; parent_cursor = 10; }
    else if (page == "themes") { parent = "main"; parent_cursor = 11; }
    else if (page == "language") { parent = "main"; parent_cursor = 12; }
    else if (page == "match") { parent = "main"; parent_cursor = 8; }
    else if (page == "visuals") { parent = "main"; parent_cursor = 9; }
    else if (page == "movement") { parent = "main"; parent_cursor = 4; }
    else if (page == "perks") { parent = "main"; parent_cursor = 5; }
    else if (page == "weapon") { parent = "main"; parent_cursor = 2; }
    else if (page == "player") { parent = "main"; parent_cursor = 0; }

    self.maxix_menu_page = parent;
    self.maxix_menu_cursor = parent_cursor;
    self maxix_draw_menu(false);
}

/* ----------------------------- CONTROLLER ------------------------------ */

maxix_input_loop()
{
    self endon("disconnect");
    level endon("game_ended");

    for (;;)
    {
        if (!self isHost())
        {
            if (self.maxix_menu_open) self maxix_close_menu();
        }
        else if (!isAlive(self))
        {
            if (self.maxix_menu_open) self maxix_close_menu();
        }
        else if (!self.maxix_menu_open)
        {
            if (self adsButtonPressed() && self meleeButtonPressed())
            {
                self maxix_open_menu();
                while (self adsButtonPressed() && self meleeButtonPressed()) wait 0.05;
            }
        }
        else
        {
            if (self meleeButtonPressed() && !self adsButtonPressed())
            {
                self maxix_go_back();
                while (self meleeButtonPressed()) wait 0.05;
            }
            else if (self attackButtonPressed() && !self adsButtonPressed())
            {
                self.maxix_menu_cursor++;
                self maxix_draw_menu(true);
                while (self attackButtonPressed()) wait 0.05;
            }
            else if (self adsButtonPressed() && !self attackButtonPressed())
            {
                self.maxix_menu_cursor--;
                self maxix_draw_menu(true);
                while (self adsButtonPressed()) wait 0.05;
            }
            else if (self useButtonPressed())
            {
                self maxix_select_option();
                while (self useButtonPressed()) wait 0.05;
            }
        }

        wait 0.05;
    }
}

/* ----------------------------- MENU ACTIONS ---------------------------- */

maxix_select_option()
{
    items = self maxix_get_menu_items();
    if (self.maxix_menu_cursor < 0 || self.maxix_menu_cursor >= items.size) return;
    index = self.maxix_menu_cursor;
    page = self.maxix_menu_page;

    if (page == "main")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "player"; break;
            case 1: self.maxix_menu_page = "aimbot"; break;
            case 2: self.maxix_menu_page = "weapon"; break;
            case 3: self.maxix_menu_page = "account"; break;
            case 4: self.maxix_menu_page = "movement"; break;
            case 5: self.maxix_menu_page = "perks"; break;
            case 6: self.maxix_menu_page = "killstreaks"; self.maxix_killstreak_page = 0; self maxix_refresh_killstreak_targets(); break;
            case 7: self.maxix_menu_page = "players"; self.maxix_player_page = 0; self maxix_refresh_player_targets(); break;
            case 8: self.maxix_menu_page = "match"; self maxix_capture_match_limits(); break;
            case 9: self.maxix_menu_page = "visuals"; break;
            case 10: self.maxix_menu_page = "world_tools"; break;
            case 11: self.maxix_menu_page = "themes"; break;
            case 12: self.maxix_menu_page = "language"; break;
        }
        self.maxix_menu_cursor = 0;
        self maxix_draw_menu(false);
        return;
    }

    if (page == "language")
    {
        switch (index)
        {
            case 0: self maxix_set_language("en"); return;
            case 1: self maxix_set_language("fr"); return;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 12; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player")
    {
        switch (index)
        {
            case 0: self maxix_activate_super_soldier(); break;
            case 1: self maxix_toggle_godmode(); break;
            case 2: self maxix_toggle_autoheal(); break;
            case 3: self maxix_toggle_no_fall_damage(); break;
            case 4: self maxix_toggle_invisibility(); break;
            case 5: self maxix_toggle_notarget(); break;
            case 6: self maxix_health_overdrive(); break;
            case 7: self maxix_heal_to_max(); break;
            case 8: self.maxix_menu_page = "self_info"; self.maxix_menu_cursor = 0; break;
            case 9: self maxix_restore_protection(); self maxix_restore_self_powers(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 0; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "self_info")
    {
        switch (index)
        {
            case 0: self maxix_print_player_name(); break;
            case 1: self maxix_print_player_team(); break;
            case 2: self maxix_print_current_weapon(); break;
            case 3: self maxix_print_player_status(); break;
            case 4: self maxix_print_health_info(); break;
            case 5: self maxix_print_position_info(); break;
            case 6: self maxix_spawn_player_clone(); break;
            case 7: self maxix_instant_respawn(); break;
            case 8: self.maxix_menu_page = "protection"; self.maxix_menu_cursor = 0; break;
            default: self.maxix_menu_page = "player"; self.maxix_menu_cursor = 8; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "account")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "colored_classes"; self.maxix_menu_cursor = 0; break;
            case 1: self maxix_quick_rank999_prestige10(); break;
            case 2: self.maxix_menu_page = "unlock_confirm"; self.maxix_menu_cursor = 0; break;
            case 3:
                self.maxix_custom_rank_value = 1;
                if (isDefined(self.pers) && isDefined(self.pers["rank"])) self.maxix_custom_rank_value = self.pers["rank"] + 1;
                self.maxix_menu_page = "progression_rank"; self.maxix_menu_cursor = 0;
                break;
            case 4:
                self.maxix_custom_prestige_value = self GetRankedPlayerDataReservedInt("prestigeLevel");
                self.maxix_menu_page = "prestige"; self.maxix_menu_cursor = 0;
                break;
            case 5:
                self.maxix_custom_xp_value = self GetRankedPlayerData("experience");
                self.maxix_menu_page = "progression_xp"; self.maxix_menu_cursor = 0;
                break;
            case 6: self.maxix_menu_page = "progression_weapon"; self.maxix_menu_cursor = 0; break;
            case 7: self maxix_write_profile_stat("unlockPoints", 5000); break;
            case 8: self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 0; break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 3; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "self_powers")
    {
        switch (index)
        {
            case 0: self maxix_activate_super_soldier(); break;
            case 1: self maxix_toggle_invisibility(); break;
            case 2: self maxix_toggle_notarget(); break;
            case 3: self maxix_toggle_jetpack(); break;
            case 4: self maxix_toggle_multijump(); break;
            case 5: self maxix_toggle_moon_mode(); break;
            case 6: self maxix_spawn_player_clone(); break;
            case 7: self maxix_give_all_specialist_perks(); break;
            case 8: self maxix_instant_respawn(); break;
            case 9: self maxix_restore_self_powers(); break;
            default: self.maxix_menu_page = "player"; self.maxix_menu_cursor = 9; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "protection")
    {
        switch (index)
        {
            case 0: self maxix_toggle_godmode(); break;
            case 1: self maxix_toggle_autoheal(); break;
            case 2: self maxix_toggle_no_fall_damage(); break;
            case 3: self maxix_heal_to_max(); break;
            case 4: self maxix_health_overdrive(); break;
            case 5: self maxix_restore_health_cap(); break;
            case 6: self maxix_restore_protection(); break;
            default: self.maxix_menu_page = "player"; self.maxix_menu_cursor = 8; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "weapon")
    {
        switch (index)
        {
            case 0: self maxix_toggle_infinite_ammo(); break;
            case 1: self maxix_toggle_bottomless_clip(); break;
            case 2: self maxix_toggle_explosive_bullets(); break;
            case 3: self maxix_toggle_teleport_gun(); break;
            case 4: self.maxix_menu_page = "weapon_catalog"; self.maxix_weapon_catalog_page = 0; self.maxix_menu_cursor = 0; self maxix_refresh_weapon_catalog(); break;
            case 5: self maxix_refill_all_ammo(); break;
            case 6: self.maxix_menu_page = "weapon_mods"; self.maxix_menu_cursor = 0; break;
            case 7: self.maxix_menu_page = "loadout"; self.maxix_menu_cursor = 0; break;
            case 8:
                if (self.maxix_infinite_ammo_active) self maxix_toggle_infinite_ammo();
                self maxix_disable_all_weapon_mods();
                break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 2; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "weapon_mods")
    {
        switch (index)
        {
            case 0: self maxix_toggle_rocket_gun(); break;
            case 1: self maxix_toggle_grenade_gun(); break;
            case 2: self maxix_toggle_explosive_bullets(); break;
            case 3: self maxix_toggle_teleport_gun(); break;
            case 4: self maxix_toggle_norecoil(); break;
            case 5: self maxix_give_special_weapon("iw6_minigunjugg_mp", "Jugg Minigun"); break;
            case 6: self maxix_give_special_weapon("iw6_mk32_mp", "MK32 Grenade Launcher"); break;
            case 7: self maxix_give_special_weapon("iw6_maaws_mp", "MAAWS Rocket Launcher"); break;
            case 8: self maxix_give_special_weapon("iw6_riotshieldjugg_mp", "Jugg Riot Shield"); break;
            case 9: self maxix_drop_current_weapon(); break;
            case 10: self maxix_disable_all_weapon_mods(); break;
            default: self.maxix_menu_page = "weapon"; self.maxix_menu_cursor = 6; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "weapon_tools")
    {
        weapon_name = self GetCurrentWeapon();
        switch (index)
        {
            case 0: self maxix_print_primary_weapon(); break;
            case 1: self maxix_print_offhand_weapon(); break;
            case 2: self maxix_switch_primary_weapon(); break;
            case 3: self maxix_cycle_primary_weapon(1); break;
            case 4: self maxix_cycle_primary_weapon(-1); break;
            case 5:
                if (isDefined(weapon_name) && weapon_name != "none") { self TakeWeapon(weapon_name); self iPrintLn("^5[MAXIX]^7 Current weapon removed."); }
                else self iPrintLn("^3[MAXIX]^7 No current weapon.");
                break;
            case 6: self maxix_give_start_ammo_all(); break;
            case 7: self maxix_refill_all_ammo(); break;
            case 8: self DisableWeaponSwitch(); self.maxix_weapon_switch_disabled = true; self iPrintLn("^5[MAXIX]^7 Weapon switching disabled."); break;
            case 9: self EnableWeaponSwitch(); self.maxix_weapon_switch_disabled = false; self iPrintLn("^5[MAXIX]^7 Weapon switching enabled."); break;
            case 10: self.maxix_menu_page = "weapon_stats"; self.maxix_weapon_stats_target = self GetCurrentWeapon(); self.maxix_menu_cursor = 0; break;
            default: self.maxix_menu_page = "weapon"; self.maxix_menu_cursor = 6; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "loadout")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "weapon_list"; self.maxix_weapon_page = 0; self.maxix_menu_cursor = 0; self maxix_refresh_weapon_targets(); break;
            case 1: self.maxix_menu_page = "weapon_tools"; self.maxix_menu_cursor = 0; break;
            case 2: self maxix_save_loadout(); break;
            case 3: self maxix_restore_saved_loadout(); break;
            case 4: self maxix_copy_selected_player_loadout(); break;
            case 5: self maxix_give_start_ammo_all(); break;
            case 6: self TakeAllWeapons(); self iPrintLn("^5[MAXIX]^7 All weapons removed from your inventory."); break;
            case 7: self maxix_clear_saved_loadout(); break;
            default: self maxix_go_back(); break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "colored_classes")
    {
        switch (index)
        {
            case 0: self maxix_apply_colored_class_names("rainbow"); break;
            case 1: self maxix_apply_colored_class_names("red"); break;
            case 2: self maxix_apply_colored_class_names("green"); break;
            case 3: self maxix_apply_colored_class_names("yellow"); break;
            case 4: self maxix_apply_colored_class_names("cyan"); break;
            case 5: self maxix_apply_colored_class_names("purple"); break;
            case 6: self maxix_apply_colored_class_names("gold_red"); break;
            case 7: self maxix_apply_colored_class_names("cyber"); break;
            case 8: self maxix_unlock_all_class_slots(); break;
            case 9: self maxix_apply_colored_class_names("default"); break;
            default: self maxix_go_back(); break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "themes")
    {
        switch (index)
        {
            case 0: self maxix_apply_menu_theme("orange"); break;
            case 1: self maxix_apply_menu_theme("crimson"); break;
            case 2: self maxix_apply_menu_theme("cyan"); break;
            case 3: self maxix_apply_menu_theme("green"); break;
            case 4: self maxix_apply_menu_theme("purple"); break;
            case 5: self maxix_apply_menu_theme("gold"); break;
            case 6: self maxix_apply_menu_theme("ice"); break;
            case 7: self maxix_toggle_rainbow_theme(); break;
            default: self maxix_go_back(); break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "weapon_list")
    {
        if (index >= self.maxix_weapon_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_weapon_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_weapon_targets.size) self maxix_equip_owned_weapon(self.maxix_weapon_targets[map_value]);
        else if (map_value == -1) { self.maxix_weapon_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_weapon_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_weapon_targets(); self.maxix_menu_cursor = 0; self iPrintLn("^5[MAXIX]^7 Weapon inventory refreshed."); }
        else if (map_value == -4) { self.maxix_menu_page = "weapon"; self.maxix_menu_cursor = 1; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "weapon_catalog")
    {
        if (index >= self.maxix_weapon_catalog_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_weapon_catalog_map[index];
        if (map_value >= 0 && map_value < self.maxix_weapon_catalog_targets.size) self maxix_give_catalog_weapon(self.maxix_weapon_catalog_targets[map_value]);
        else if (map_value == -1) { self.maxix_weapon_catalog_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_weapon_catalog_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -5) self iPrintLn("^3[MAXIX]^7 Weapon catalogue unavailable in this gametype.");
        else if (map_value == -3) { self maxix_refresh_weapon_catalog(); self.maxix_menu_cursor = 0; }
        else if (map_value == -4) { self.maxix_menu_page = "weapon"; self.maxix_menu_cursor = 0; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "killstreaks" || page == "player_killstreaks")
    {
        target = self;
        if (page == "player_killstreaks") target = self.maxix_selected_player;
        self maxix_give_selected_killstreak(target, index);
        return;
    }

    if (page == "weapon_stats")
    {
        if (index >= 11)
        {
            self.maxix_menu_page = "weapon_tools";
            self.maxix_menu_cursor = 10;
        }
        else self maxix_print_weapon_intelligence(index);
        self maxix_draw_menu(false);
        return;
    }

    if (page == "visuals")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "esp_mods"; self.maxix_menu_cursor = 0; break;
            case 1: setDvar("camera_thirdPerson", !getDvarInt("camera_thirdPerson")); break;
            case 2: setDvar("cg_drawGun", !getDvarInt("cg_drawGun")); break;
            case 3: self maxix_set_fov_preset(90); break;
            case 4: self maxix_set_fov_preset(100); break;
            case 5: self.maxix_menu_page = "visuals_pro"; self.maxix_menu_cursor = 0; break;
            case 6: self.maxix_menu_page = "hud"; self.maxix_menu_cursor = 0; break;
            case 7: self.maxix_menu_page = "vision"; self.maxix_menu_cursor = 0; break;
            case 8: self.maxix_menu_page = "filters"; self.maxix_menu_cursor = 0; break;
            case 9: self maxix_restore_visuals(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 9; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "visuals_pro")
    {
        switch (index)
        {
            case 0: self maxix_apply_promod_setup(); break;
            case 1: self maxix_set_fov_preset(110); break;
            case 2: self maxix_set_fov_preset(120); break;
            case 3: self maxix_toggle_fullbright(); break;
            case 4: self maxix_toggle_laser_sight(); break;
            case 5: setDvar("cg_gun_x", "1.5"); self iPrintLn("^5[MAXIX VISUAL]^7 Gun offset set to +1.5."); break;
            case 6: setDvar("cg_gun_x", "0"); self iPrintLn("^5[MAXIX VISUAL]^7 Gun offset reset to 0."); break;
            case 7: self maxix_restore_pro_visuals(); break;
            default: self.maxix_menu_page = "visuals"; self.maxix_menu_cursor = 5; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "hud")
    {
        switch (index)
        {
            case 0: self maxix_toggle_hud_dvar("compass", "Compass"); break;
            case 1: self maxix_toggle_hud_dvar("cg_drawCrosshair", "Crosshair"); break;
            case 2: self maxix_toggle_hud_dvar("cg_drawFriendlyNames", "Friendly Names"); break;
            case 3: self maxix_toggle_hud_dvar("cg_drawDamageDirection", "Damage Direction"); break;
            case 4: self maxix_toggle_hud_dvar("bg_compassShowEnemies", "Enemy Compass"); break;
            case 5: self maxix_restore_hud_options(); break;
            default: self.maxix_menu_page = "visuals"; self.maxix_menu_cursor = 5; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "filters")
    {
        switch (index)
        {
            case 0: self maxix_toggle_film_tweaks(); break;
            case 1: self maxix_set_tracked_dvar("r_filmTweakDesaturation", 0.0); break;
            case 2: self maxix_set_tracked_dvar("r_filmTweakDesaturation", 0.5); break;
            case 3: self maxix_set_tracked_dvar("r_filmTweakDesaturation", 1.0); break;
            case 4: self maxix_set_tracked_dvar("r_filmTweakContrast", 1.0); break;
            case 5: self maxix_set_tracked_dvar("r_filmTweakContrast", 1.4); break;
            case 6: self maxix_toggle_tracked_dvar("r_filmTweakInvert"); break;
            case 7: self maxix_restore_filter_dvars(); break;
            default: self.maxix_menu_page = "visuals"; self.maxix_menu_cursor = 7; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vision")
    {
        switch (index)
        {
            case 0: self VisionSetNakedForPlayer("black_bw", 0.5); self.maxix_vision_mode = "black_bw"; break;
            case 1: self VisionSetNakedForPlayer("end_game", 0.5); self.maxix_vision_mode = "end_game"; break;
            case 2:
                if (!self.maxix_thermal_active) { self ThermalVisionOn(); self.maxix_thermal_active = true; }
                else { self ThermalVisionOff(); self.maxix_thermal_active = false; }
                break;
            case 3: self ThermalVisionOff(); self.maxix_thermal_active = false; break;
            case 4: self restoreBaseVisionSet(0.5); self.maxix_vision_mode = "base"; self ThermalVisionOff(); self.maxix_thermal_active = false; break;
            default: self.maxix_menu_page = "visuals"; self.maxix_menu_cursor = 6; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "movement")
    {
        switch (index)
        {
            case 0: self maxix_toggle_noclip(); break;
            case 1: self maxix_toggle_ufo(); break;
            case 2: self maxix_toggle_jetpack(); break;
            case 3: self maxix_toggle_multijump(); break;
            case 4: self maxix_toggle_moon_mode(); break;
            case 5: self.maxix_menu_page = "jump_control"; self.maxix_menu_cursor = 0; break;
            case 6: self.maxix_menu_page = "speed"; self.maxix_menu_cursor = 0; break;
            case 7: self.maxix_menu_page = "gravity"; self.maxix_menu_cursor = 0; break;
            case 8: self.maxix_menu_page = "teleport"; self.maxix_menu_cursor = 0; break;
            case 9: self.maxix_menu_page = "move_perms"; self.maxix_menu_cursor = 0; break;
            case 10: self maxix_restore_movement(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 4; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "move_perms")
    {
        switch (index)
        {
            case 0: self.maxix_jump_allowed = !self.maxix_jump_allowed; self allowJump(self.maxix_jump_allowed); break;
            case 1: self.maxix_sprint_allowed = !self.maxix_sprint_allowed; self allowsprint(self.maxix_sprint_allowed); break;
            case 2: self.maxix_ads_allowed = !self.maxix_ads_allowed; self allowads(self.maxix_ads_allowed); break;
            case 3: self maxix_forward_burst(); break;
            case 4: self maxix_stop_momentum(); break;
            case 5: self.maxix_menu_page = "air_control"; self.maxix_menu_cursor = 0; break;
            default: self.maxix_menu_page = "movement"; self.maxix_menu_cursor = 9; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "jump_control")
    {
        switch (index)
        {
            case 0: self maxix_jump_impulse(450); break;
            case 1: self maxix_jump_impulse(650); break;
            case 2: self maxix_jump_impulse(850); break;
            case 3: self maxix_set_jump_height(60); break;
            case 4: self maxix_set_jump_height(80); break;
            case 5: self maxix_set_jump_height(120); break;
            case 6: self maxix_set_jump_height(160); break;
            case 7:
                self.maxix_custom_jump_value = getDvarInt("jump_height");
                if (self.maxix_custom_jump_value < 39) self.maxix_custom_jump_value = 160;
                self.maxix_numeric_step = 1;
                self.maxix_menu_page = "jump_custom"; self.maxix_menu_cursor = 0;
                break;
            case 8: self maxix_restore_jump_height(); break;
            default: self.maxix_menu_page = "movement"; self.maxix_menu_cursor = 3; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "jump_custom")
    {
        if (index == 0 || index == 3) self maxix_cycle_numeric_step();
        else if (index == 1) self maxix_adjust_numeric_editor_value("jump", self.maxix_numeric_step);
        else if (index == 2) self maxix_adjust_numeric_editor_value("jump", 0 - self.maxix_numeric_step);
        else if (index == 4) self maxix_set_numeric_editor_bound("jump", false);
        else if (index == 5) self maxix_set_numeric_editor_bound("jump", true);
        else if (index == 6) self maxix_set_jump_height(self.maxix_custom_jump_value);
        else if (index == 7) self maxix_restore_jump_height();
        else if (index == 8) { self maxix_go_back(); return; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "air_control")
    {
        switch (index)
        {
            case 0: self maxix_toggle_noclip(); break;
            case 1: self maxix_toggle_ufo(); break;
            case 2: self maxix_disable_noclip(); break;
            case 3: self maxix_disable_ufo(); break;
            case 4: self maxix_disable_air_modes(); break;
            default: self.maxix_menu_page = "movement"; self.maxix_menu_cursor = 4; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "speed")
    {
        switch (index)
        {
            case 0: self maxix_set_speed_scale(1.0); break;
            case 1: self maxix_set_speed_scale(1.25); break;
            case 2: self maxix_set_speed_scale(1.5); break;
            case 3: self maxix_set_speed_scale(2.0); break;
            case 4: self maxix_restore_speed_scale(); break;
            default: self.maxix_menu_page = "movement"; self.maxix_menu_cursor = 6; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "gravity")
    {
        switch (index)
        {
            case 0: self maxix_set_gravity(800); break;
            case 1: self maxix_set_gravity(600); break;
            case 2: self maxix_set_gravity(400); break;
            case 3: self maxix_restore_gravity(); break;
            default: self.maxix_menu_page = "movement"; self.maxix_menu_cursor = 7; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "teleport")
    {
        switch (index)
        {
            case 0: self maxix_save_position(); break;
            case 1: self maxix_return_saved_position(); break;
            case 2: self maxix_teleport_forward(100); break;
            case 3: self maxix_teleport_forward(250); break;
            case 4: self maxix_teleport_vertical(100); break;
            case 5: self maxix_teleport_to_team_spawn("allies"); break;
            case 6: self maxix_teleport_to_team_spawn("axis"); break;
            case 7: self maxix_teleport_random_team_spawn(); break;
            default: self.maxix_menu_page = "movement"; self.maxix_menu_cursor = 8; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "perks")
    {
        perk_names = self maxix_get_current_perk_names();
        if (index == 0)
        {
            self maxix_give_all_specialist_perks();
        }
        else if (index >= 1 && (index - 1) < perk_names.size)
        {
            perk_name = perk_names[index - 1];
            perk_added_by_menu = false;
            if (isDefined(self.maxix_perk_flags[perk_name]) && self.maxix_perk_flags[perk_name]) perk_added_by_menu = true;
            if (self _hasPerk(perk_name))
            {
                if (perk_added_by_menu)
                {
                    self _unsetPerk(perk_name);
                    self.maxix_perk_flags[perk_name] = false;
                    self iPrintLn("^3[MAXIX]^7 MAXIX perk removed: " + perk_name);
                }
                else self iPrintLn("^3[MAXIX]^7 This perk is already provided by your current loadout.");
            }
            else
            {
                self givePerk(perk_name, false);
                self.maxix_perk_flags[perk_name] = true;
                self iPrintLn("^3[MAXIX]^7 Added perk: " + perk_name + " (mode dependent)");
            }
        }
        else if (index == 7) { self.maxix_menu_page = "perks2"; self.maxix_menu_cursor = 0; }
        else if (index == 8) self maxix_clear_added_perks();
        else self maxix_go_back();
        self maxix_draw_menu(false);
        return;
    }

    if (page == "perks2" || page == "perks3" || page == "perks4" || page == "perks5")
    {
        perk_names = self maxix_get_current_perk_names();
        if (index >= 0 && index < perk_names.size)
        {
            perk_name = perk_names[index];
            perk_added_by_menu = false;
            if (isDefined(self.maxix_perk_flags[perk_name]) && self.maxix_perk_flags[perk_name]) perk_added_by_menu = true;
            if (self _hasPerk(perk_name))
            {
                if (perk_added_by_menu)
                {
                    self _unsetPerk(perk_name);
                    self.maxix_perk_flags[perk_name] = false;
                    self iPrintLn("^3[MAXIX]^7 MAXIX perk removed: " + perk_name);
                }
                else self iPrintLn("^3[MAXIX]^7 This perk is already provided by your current loadout.");
            }
            else
            {
                self givePerk(perk_name, false);
                self.maxix_perk_flags[perk_name] = true;
                self iPrintLn("^3[MAXIX]^7 Added perk: " + perk_name + " (mode dependent)");
            }
        }
        else if (index == 6 && page != "perks5")
        {
            if (page == "perks2") self.maxix_menu_page = "perks3";
            else if (page == "perks3") self.maxix_menu_page = "perks4";
            else if (page == "perks4") self.maxix_menu_page = "perks5";
            self.maxix_menu_cursor = 0;
        }
        else if ((page == "perks5" && index == 6) || (page != "perks5" && index == 7)) self maxix_clear_added_perks();
        else self maxix_go_back();
        self maxix_draw_menu(false);
        return;
    }

    if (page == "players")
    {
        if (index == 0 || index == 1 || index == 2)
        {
            filters = ["players_all", "players_team", "players_enemy"];
            self.maxix_player_filter = filters[index];
            self.maxix_player_list_parent = "players";
            self.maxix_player_list_parent_cursor = index;
            self.maxix_player_page = 0;
            self.maxix_menu_page = "player_list";
            self.maxix_menu_cursor = 0;
            self maxix_refresh_player_targets();
        }
        else if (index >= 3 && index <= 5)
        {
            groups = ["players_all", "players_team", "players_enemy"];
            self.maxix_player_group = groups[index - 3];
            self.maxix_player_group_parent = "players";
            self.maxix_player_group_parent_cursor = index;
            self.maxix_menu_page = "player_group_actions";
            self.maxix_menu_cursor = 0;
        }
        else if (index == 6)
        {
            self.maxix_menu_page = "bots";
            self.maxix_menu_cursor = 0;
        }
        else if (index == 7)
        {
            self.maxix_menu_page = "botlab";
            self.maxix_menu_cursor = 0;
        }
        else self maxix_go_back();
        self maxix_draw_menu(false);
        return;
    }

    if (page == "bots")
    {
        if (index >= 0 && index <= 2)
        {
            filters = ["bots_all", "bots_team", "bots_enemy"];
            self.maxix_player_filter = filters[index];
            self.maxix_player_list_parent = "bots";
            self.maxix_player_list_parent_cursor = index;
            self.maxix_player_page = 0;
            self.maxix_menu_page = "player_list";
            self.maxix_menu_cursor = 0;
            self maxix_refresh_player_targets();
        }
        else if (index >= 3 && index <= 5)
        {
            groups = ["bots_all", "bots_team", "bots_enemy"];
            self.maxix_player_group = groups[index - 3];
            self.maxix_player_group_parent = "bots";
            self.maxix_player_group_parent_cursor = index;
            self.maxix_menu_page = "player_group_actions";
            self.maxix_menu_cursor = 0;
        }
        else self maxix_go_back();
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_list")
    {
        if (index >= self.maxix_player_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_player_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_player_targets.size && isDefined(self.maxix_player_targets[map_value]))
        {
            self.maxix_player_list_cursor = index;
            self.maxix_selected_player = self.maxix_player_targets[map_value];
            self.maxix_menu_page = "player_detail";
            self.maxix_menu_cursor = 0;
        }
        else if (map_value == -1) { self.maxix_player_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_player_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_player_targets(); self.maxix_menu_cursor = 0; }
        else if (map_value == -4) { self.maxix_menu_page = self.maxix_player_list_parent; self.maxix_menu_cursor = self.maxix_player_list_parent_cursor; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_group_actions")
    {
        actions = ["teleport_to_host", "god_on", "god_off", "autoheal_on", "autoheal_off", "heal", "freeze", "unfreeze", "restore"];
        if (index >= 0 && index < actions.size)
            self maxix_apply_player_group_action(self.maxix_player_group, actions[index]);
        else
        {
            self.maxix_menu_page = self.maxix_player_group_parent;
            self.maxix_menu_cursor = self.maxix_player_group_parent_cursor;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "all_players")
    {
        switch (index)
        {
            case 0: self maxix_apply_all_players_action("teleport_to_host"); break;
            case 1: self maxix_apply_all_players_action("god_on"); break;
            case 2: self maxix_apply_all_players_action("god_off"); break;
            case 3: self maxix_apply_all_players_action("autoheal_on"); break;
            case 4: self maxix_apply_all_players_action("autoheal_off"); break;
            case 5: self maxix_apply_all_players_action("heal"); break;
            case 6: self maxix_apply_all_players_action("freeze"); break;
            case 7: self maxix_apply_all_players_action("unfreeze"); break;
            case 8: self maxix_apply_all_players_action("restore"); break;
            default: self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_refresh_player_targets(); break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_detail")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name))
        {
            self.maxix_menu_page = "player_list"; self.maxix_menu_cursor = 0; self.maxix_selected_player = undefined;
            self maxix_refresh_player_targets(); self maxix_draw_menu(false); return;
        }
        if (index == 7) { self.maxix_menu_page = "player_actions"; self.maxix_menu_cursor = 0; }
        else if (index == 8)
        {
            self.maxix_player_loadout_parent = "player_detail";
            self.maxix_player_loadout_parent_cursor = 8;
            self.maxix_menu_page = "player_loadout";
            self.maxix_player_weapon_page = 0;
            self.maxix_menu_cursor = 0;
        }
        else if (index == 9) self iPrintLn("^5[MAXIX]^7 Player information refreshed: " + target.name);
        else if (index == 10) { self.maxix_menu_page = "player_list"; self.maxix_menu_cursor = self.maxix_player_list_cursor; self.maxix_selected_player = undefined; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_loadout")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        if (index >= self.maxix_player_weapon_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_player_weapon_map[index];
        if (map_value >= 0 && map_value < self.maxix_player_weapon_targets.size)
        {
            weapon_name = self.maxix_player_weapon_targets[map_value];
            if (target == self) self iPrintLn("^3[MAXIX]^7 This is your own loadout.");
            else { self GiveWeapon(weapon_name); self iPrintLn("^5[MAXIX]^7 Copied weapon: " + weapon_name); }
        }
        else if (map_value == -1) { self.maxix_player_weapon_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_player_weapon_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_build_player_loadout_items(); self.maxix_menu_cursor = 0; }
        else if (map_value == -4)
        {
            self.maxix_menu_page = self.maxix_player_loadout_parent;
            self.maxix_menu_cursor = self.maxix_player_loadout_parent_cursor;
        }
        else if (map_value == -5) self iPrintLn("^3[MAXIX]^7 No transferable weapons are available.");
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_actions")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name))
        {
            self iPrintLn("^3[MAXIX]^7 Selected player disconnected.");
            self.maxix_menu_page = "player_list"; self.maxix_menu_cursor = 0; self.maxix_selected_player = undefined;
            self maxix_refresh_player_targets(); self maxix_draw_menu(false); return;
        }
        if (target == self && index >= 2 && index <= 8)
        {
            self iPrintLn("^3[MAXIX]^7 Select another player for this action.");
            self maxix_draw_menu(false); return;
        }
        switch (index)
        {
            case 0:
                if (!isAlive(target)) self iPrintLn("^3[MAXIX]^7 Target must be alive.");
                else { self.maxix_return_origin = self GetOrigin(); self SetOrigin(target GetOrigin() + (0, 0, 48)); self iPrintLn("^5[MAXIX]^7 Teleported to " + target.name); }
                break;
            case 1:
                if (isDefined(self.maxix_return_origin)) { self SetOrigin(self.maxix_return_origin); self.maxix_return_origin = undefined; }
                else self iPrintLn("^3[MAXIX]^7 No saved return position.");
                break;
            case 2:
                if (!isAlive(target)) self iPrintLn("^3[MAXIX]^7 Target must be alive.");
                else { if (!isDefined(target.maxix_saved_origin)) target.maxix_saved_origin = target GetOrigin(); target SetOrigin(self GetOrigin() + (64, 0, 0)); }
                break;
            case 3:
                if (isDefined(target.maxix_saved_origin)) { target SetOrigin(target.maxix_saved_origin); target.maxix_saved_origin = undefined; }
                else self iPrintLn("^3[MAXIX]^7 No saved target position.");
                break;
            case 4:
                if (!isDefined(target.maxix_frozen_by_maxix) || !target.maxix_frozen_by_maxix) { target FreezeControls(1); target.maxix_frozen_by_maxix = true; }
                else { target FreezeControls(0); target.maxix_frozen_by_maxix = false; }
                break;
            case 5:
                if (!isDefined(target.maxix_weapons_disabled_by_maxix) || !target.maxix_weapons_disabled_by_maxix) { target DisableWeapons(); target.maxix_weapons_disabled_by_maxix = true; }
                else { target EnableWeapons(); target.maxix_weapons_disabled_by_maxix = false; }
                break;
            case 6:
                weapon_name = self GetCurrentWeapon();
                if (isDefined(weapon_name) && weapon_name != "none") target GiveWeapon(weapon_name);
                else self iPrintLn("^3[MAXIX]^7 You have no current weapon.");
                break;
            case 7: self.maxix_menu_page = "player_killstreaks"; self.maxix_killstreak_page = 0; self maxix_refresh_killstreak_targets(); self.maxix_menu_cursor = 0; break;
            case 8: self iPrintLn("^5[MAXIX]^7 Refreshed: " + target.name); break;
            case 9: self.maxix_menu_page = "player_actions2"; self.maxix_menu_cursor = 0; break;
            case 10:
                self.maxix_player_loadout_parent = "player_actions";
                self.maxix_player_loadout_parent_cursor = 10;
                self.maxix_menu_page = "player_loadout";
                self.maxix_player_weapon_page = 0;
                self.maxix_menu_cursor = 0;
                break;
            default: self.maxix_menu_page = "player_detail"; self.maxix_menu_cursor = 0; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_actions2")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        if (target == self && index <= 8) { self iPrintLn("^3[MAXIX]^7 Select another player first."); self maxix_draw_menu(false); return; }
        switch (index)
        {
            case 0:
                if (isDefined(target.maxhealth) && isDefined(target.health)) { target.health = target.maxhealth; self iPrintLn("^5[MAXIX]^7 Target healed."); }
                else self iPrintLn("^3[MAXIX]^7 Target health data unavailable.");
                break;
            case 1:
                weapon_name = target GetCurrentWeapon();
                if (isDefined(weapon_name) && weapon_name != "none") { target GiveStartAmmo(weapon_name); self iPrintLn("^5[MAXIX]^7 Start ammo granted."); }
                else self iPrintLn("^3[MAXIX]^7 Target has no current weapon.");
                break;
            case 2:
                weapon_name = target GetCurrentWeapon();
                if (isDefined(weapon_name) && weapon_name != "none") { target GiveMaxAmmo(weapon_name); self iPrintLn("^5[MAXIX]^7 Maximum ammo granted."); }
                else self iPrintLn("^3[MAXIX]^7 Target has no current weapon.");
                break;
            case 3: target TakeAllWeapons(); self iPrintLn("^5[MAXIX]^7 Target weapons removed."); break;
            case 4: self maxix_change_player_team(target, "allies"); break;
            case 5: self maxix_change_player_team(target, "axis"); break;
            case 6: self maxix_change_player_team(target, "spectator"); break;
            case 7: self.maxix_menu_page = "player_perks"; self.maxix_menu_cursor = 0; break;
            case 8: self.maxix_menu_page = "player_bot"; self.maxix_menu_cursor = 0; break;
            case 9: self maxix_restore_target_controls(target); break;
            case 10: self.maxix_menu_page = "player_actions3"; self.maxix_menu_cursor = 0; break;
            default: self.maxix_menu_page = "player_actions"; self.maxix_menu_cursor = 9; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_actions3")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        switch (index)
        {
            case 0: self maxix_toggle_target_godmode(target); break;
            case 1: self maxix_toggle_target_autoheal(target); break;
            case 2: self maxix_set_target_health(target, 100); break;
            case 3: self maxix_set_target_health(target, 150); break;
            case 4: self maxix_set_target_health(target, 250); break;
            case 5:
                self.maxix_player_armory_parent = "player_actions3";
                self.maxix_player_armory_parent_cursor = 5;
                self.maxix_weapon_catalog_page = 0;
                self maxix_refresh_weapon_catalog();
                self.maxix_menu_page = "player_weapon_catalog";
                self.maxix_menu_cursor = 0;
                break;
            case 6: self maxix_restore_target_modifications(target); break;
            case 7: self maxix_print_extended_target_report(target); break;
            default: self.maxix_menu_page = "player_actions2"; self.maxix_menu_cursor = 10; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_weapon_catalog")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        if (index >= self.maxix_weapon_catalog_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_weapon_catalog_map[index];
        if (map_value >= 0 && map_value < self.maxix_weapon_catalog_targets.size)
            self maxix_give_target_catalog_weapon(target, self.maxix_weapon_catalog_targets[map_value]);
        else if (map_value == -1) { self.maxix_weapon_catalog_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_weapon_catalog_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_weapon_catalog(); self.maxix_weapon_catalog_page = 0; self.maxix_menu_cursor = 0; }
        else { self.maxix_menu_page = self.maxix_player_armory_parent; self.maxix_menu_cursor = self.maxix_player_armory_parent_cursor; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_perks")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        perks = ["specialty_fastreload", "specialty_lightweight", "specialty_marathon", "specialty_fastoffhand", "specialty_scavenger", "specialty_stalker"];
        if (index >= 0 && index < perks.size) self maxix_toggle_target_perk(target, perks[index]);
        else if (index == 6) self maxix_clear_target_perks(target);
        else { self.maxix_menu_page = "player_actions2"; self.maxix_menu_cursor = 7; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_bot")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        if (index == 7) { self.maxix_menu_page = "player_bot2"; self.maxix_menu_cursor = 0; }
        else if (index >= 8) { self.maxix_menu_page = "player_actions2"; self.maxix_menu_cursor = 8; }
        else if (!isDefined(target.pers) || !isDefined(target.pers["isBot"]) || !target.pers["isBot"])
            self iPrintLn("^3[MAXIX]^7 Bot AI controls require an IW6 test bot.");
        else
        {
            if (index == 0) target BotSetStance("stand");
            else if (index == 1) target BotSetStance("crouch");
            else if (index == 2) target BotSetStance("prone");
            else if (index == 3) target BotSetStance("none");
            else if (index == 4) self maxix_toggle_bot_flag(target, "force_sprint");
            else if (index == 5) self maxix_toggle_bot_flag(target, "disable_movement");
            else if (index == 6) self maxix_toggle_bot_flag(target, "disable_rotation");
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_bot2")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        if (index == 9) { self.maxix_menu_page = "player_bot"; self.maxix_menu_cursor = 7; }
        else if (index == 8) { self.maxix_menu_page = "player_bot3"; self.maxix_menu_cursor = 0; }
        else if (!isDefined(target.pers) || !isDefined(target.pers["isBot"]) || !target.pers["isBot"])
            self iPrintLn("^3[MAXIX]^7 Bot AI controls require an IW6 test bot.");
        else
        {
            if (index == 0) self maxix_toggle_bot_flag(target, "cautious");
            else if (index == 1) self maxix_toggle_bot_flag(target, "prefer_melee");
            else if (index == 2) self maxix_toggle_bot_flag(target, "no_enemy_search");
            else if (index == 3) self maxix_toggle_bot_flag(target, "path_traverse_wait");
            else if (index == 4) self maxix_toggle_bot_flag(target, "grenade_objectives");
            else if (index == 5) { target BotSetScriptGoal(self GetOrigin(), 128, "hunt"); self iPrintLn("^5[MAXIX]^7 Bot goal set to host position."); }
            else if (index == 6) { target BotSetScriptGoal(target GetOrigin(), 0, "guard"); self iPrintLn("^5[MAXIX]^7 Bot guard goal set."); }
            else if (index == 7) self maxix_clear_bot_script_goal(target);
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_bot3")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        if (index == 9) { self.maxix_menu_page = "player_bot2"; self.maxix_menu_cursor = 8; }
        else if (index == 8) { self.maxix_menu_page = "player_bot4"; self.maxix_menu_cursor = 0; }
        else if (!isDefined(target.pers) || !isDefined(target.pers["isBot"]) || !target.pers["isBot"])
            self iPrintLn("^3[MAXIX]^7 Difficulty and personality controls require an IW6 test bot.");
        else
        {
            self maxix_capture_bot_snapshot(target);
            if (index == 0) self maxix_set_bot_difficulty(target, "recruit");
            else if (index == 1) self maxix_set_bot_difficulty(target, "regular");
            else if (index == 2) self maxix_set_bot_difficulty(target, "hardened");
            else if (index == 3) self maxix_set_bot_difficulty(target, "veteran");
            else if (index == 4) self maxix_set_bot_personality(target, "default");
            else if (index == 5) self maxix_set_bot_personality(target, "run_and_gun");
            else if (index == 6) self maxix_set_bot_personality(target, "cqb");
            else if (index == 7) self maxix_set_bot_personality(target, "camper");
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "player_bot4")
    {
        target = self.maxix_selected_player;
        if (!isDefined(target) || !isDefined(target.name)) { self.maxix_menu_page = "players"; self.maxix_menu_cursor = 0; self maxix_draw_menu(false); return; }
        if (index == 10) { self.maxix_menu_page = "player_bot3"; self.maxix_menu_cursor = 8; }
        else if (!isDefined(target.pers) || !isDefined(target.pers["isBot"]) || !target.pers["isBot"])
            self iPrintLn("^3[MAXIX]^7 AI tuning requires an IW6 test bot.");
        else
        {
            self maxix_capture_bot_snapshot(target);
            if (index == 0) target BotSetDifficultySetting("strategyLevel", 0);
            else if (index == 1) target BotSetDifficultySetting("strategyLevel", 1);
            else if (index == 2) target BotSetDifficultySetting("strategyLevel", 2);
            else if (index == 3) target BotSetDifficultySetting("allowGrenades", 1);
            else if (index == 4) target BotSetDifficultySetting("allowGrenades", 0);
            else if (index == 5) target BotSetDifficultySetting("throwKnifeChance", 0.0);
            else if (index == 6) target BotSetDifficultySetting("throwKnifeChance", 0.25);
            else if (index == 7) target BotSetDifficultySetting("throwKnifeChance", 0.50);
            else if (index == 8) target BotSetDifficultySetting("throwKnifeChance", 0.75);
            else if (index == 9) self maxix_restore_bot_ai_snapshot(target);
            self iPrintLn("^5[MAXIX BOT]^7 AI settings updated for " + target.name + ".");
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "match")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "match_fun"; self.maxix_menu_cursor = 0; break;
            case 1: self maxix_safe_restart_match("fast_restart"); return;
            case 2: self maxix_safe_restart_match("map_restart"); return;
            case 3: self maxix_adjust_mode_dvar("scorelimit", 5, 1); break;
            case 4: self maxix_adjust_mode_dvar("timelimit", 1, 1); break;
            case 5: self maxix_adjust_team_score("allies", 10); break;
            case 6: self maxix_adjust_team_score("axis", 10); break;
            case 7: self.maxix_menu_page = "match_rules"; self.maxix_menu_cursor = 0; break;
            case 8: self.maxix_menu_page = "match_admin"; self.maxix_menu_cursor = 0; break;
            case 9: self.maxix_menu_page = "combat"; self.maxix_menu_cursor = 0; break;
            case 10: self maxix_restore_match_limits(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 8; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "match_fun")
    {
        switch (index)
        {
            case 0: self maxix_set_timescale(0.25); break;
            case 1: self maxix_set_timescale(0.50); break;
            case 2: self maxix_set_timescale(1.0); break;
            case 3: self maxix_set_timescale(1.5); break;
            case 4: self maxix_set_timescale(2.0); break;
            case 5: self maxix_set_unlimited_match(); break;
            case 6: self maxix_teleport_enemies_to_me(); break;
            case 7: self maxix_pull_enemies_to_aim(); break;
            case 8: self maxix_kill_all_enemies(); break;
            case 9: self maxix_toggle_freeze_all_enemies(); break;
            case 10: self maxix_give_quick_nuke(); break;
            default: self.maxix_menu_page = "match"; self.maxix_menu_cursor = 0; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "match_rules")
    {
        switch (index)
        {
            case 0: self maxix_adjust_mode_dvar("roundlimit", 1, 0); break;
            case 1: self maxix_adjust_mode_dvar("roundlimit", -1, 0); break;
            case 2: self maxix_adjust_mode_dvar("winlimit", 1, 0); break;
            case 3: self maxix_adjust_mode_dvar("winlimit", -1, 0); break;
            case 4: self maxix_adjust_mode_dvar("numlives", 1, 0); break;
            case 5: self maxix_adjust_mode_dvar("numlives", -1, 0); break;
            case 6: self maxix_adjust_mode_dvar("playerrespawndelay", 1, 0); break;
            case 7: self maxix_adjust_mode_dvar("playerrespawndelay", -1, 0); break;
            case 8: self maxix_restore_match_rule_dvars(); self maxix_restore_match_limits(); break;
            default: self.maxix_menu_page = "match"; self.maxix_menu_cursor = 7; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "match_admin")
    {
        switch (index)
        {
            case 0: self maxix_change_player_team(self, "allies"); break;
            case 1: self maxix_change_player_team(self, "axis"); break;
            case 2: self maxix_change_player_team(self, "spectator"); break;
            case 3: self maxix_adjust_team_score("allies", 50); break;
            case 4: self maxix_adjust_team_score("axis", 50); break;
            case 5: self maxix_reset_team_scores(); break;
            case 6: self maxix_safe_restart_match("fast_restart"); return;
            case 7: self maxix_safe_restart_match("map_restart"); return;
            default: self.maxix_menu_page = "match"; self.maxix_menu_cursor = 8; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "world_tools")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "maptools"; self.maxix_menu_cursor = 0; break;
            case 1: self.maxix_menu_page = "botlab"; self.maxix_menu_cursor = 0; break;
            case 2: self.maxix_menu_page = "entity"; self.maxix_menu_cursor = 0; break;
            case 3: self.maxix_menu_page = "vehiclescan"; self.maxix_menu_cursor = 0; break;
            case 4: self.maxix_menu_page = "fx"; self.maxix_menu_cursor = 0; break;
            case 5: self.maxix_menu_page = "world"; self.maxix_menu_cursor = 0; break;
            case 6: self.maxix_menu_page = "dvarlab"; self.maxix_menu_cursor = 0; break;
            case 7: self.maxix_menu_page = "dvar_groups"; self.maxix_menu_cursor = 0; break;
            case 8: self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 0; break;
            case 9: self maxix_refresh_menu_hud(); return;
            case 10: self maxix_restore_all_changes(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 10; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "world")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "maptools"; self.maxix_menu_cursor = 0; break;
            case 1: self.maxix_menu_page = "entity"; self.maxix_menu_cursor = 0; break;
            case 2: self.maxix_menu_page = "vehiclescan"; self.maxix_menu_cursor = 0; break;
            case 3: self.maxix_menu_page = "fx"; self.maxix_menu_cursor = 0; break;
            case 4:
                self maxix_ensure_asset_catalogs();
                self.maxix_fx_catalog_page = 0;
                self.maxix_fx_targets = level.maxix_fx_catalog;
                self.maxix_menu_page = "fx_assets";
                self.maxix_menu_cursor = 0;
                break;
            case 5:
                self maxix_ensure_asset_catalogs();
                self.maxix_audio_catalog_page = 0;
                self.maxix_audio_targets = level.maxix_audio_catalog;
                self.maxix_menu_page = "audio_assets";
                self.maxix_menu_cursor = 0;
                break;
            case 6: self maxix_print_map_gametype(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 9; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "maptools")
    {
        switch (index)
        {
            case 0: self maxix_save_position(); break;
            case 1: self maxix_return_saved_position(); break;
            case 2: self maxix_teleport_to_team_spawn("allies"); break;
            case 3: self maxix_teleport_to_team_spawn("axis"); break;
            case 4: self maxix_teleport_random_team_spawn(); break;
            case 5: self maxix_teleport_forward(100); break;
            case 6: self maxix_teleport_forward(250); break;
            default: self.maxix_menu_page = "world"; self.maxix_menu_cursor = 0; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "entity")
    {
        switch (index)
        {
            case 0:
                self maxix_refresh_entity_targets();
                self.maxix_entity_page = 0;
                self.maxix_menu_page = "entity_list";
                self.maxix_menu_cursor = 0;
                self iPrintLn("^5[MAXIX]^7 Map model scan complete: " + self.maxix_entity_targets.size + " entries.");
                break;
            case 1: self maxix_spawn_world_marker("test_sphere_silver"); break;
            case 2: self maxix_spawn_world_marker("test_sphere_redchrome"); break;
            case 3: self maxix_delete_last_world_marker(); break;
            case 4: self maxix_clear_world_markers(); break;
            case 5: self iPrintLn("^5[MAXIX]^7 World markers tracked: " + self.maxix_world_entities.size); break;
            default: self.maxix_menu_page = "world"; self.maxix_menu_cursor = 1; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "entity_list")
    {
        if (index >= self.maxix_entity_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_entity_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_entity_targets.size)
        {
            self.maxix_selected_entity = self.maxix_entity_targets[map_value];
            self.maxix_menu_page = "entity_detail";
            self.maxix_menu_cursor = 0;
        }
        else if (map_value == -1) { self.maxix_entity_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_entity_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_entity_targets(); self.maxix_entity_page = 0; self.maxix_menu_cursor = 0; }
        else if (map_value == -4) { self.maxix_menu_page = "entity"; self.maxix_menu_cursor = 0; }
        else if (map_value == -5) self iPrintLn("^3[MAXIX]^7 No map script models found.");
        self maxix_draw_menu(false);
        return;
    }

    if (page == "entity_detail")
    {
        entity = self.maxix_selected_entity;
        if (!isDefined(entity) || !isDefined(entity.origin))
        {
            self iPrintLn("^3[MAXIX]^7 Selected map entity is no longer available.");
            self.maxix_menu_page = "entity_list";
            self.maxix_menu_cursor = 0;
        }
        else if (index == 0) self maxix_print_entity_details(entity);
        else if (index == 1) self maxix_teleport_near_entity(entity);
        else if (index == 2) self maxix_spawn_world_marker_at("test_sphere_silver", entity.origin + (0, 0, 24), entity.angles);
        else { self.maxix_menu_page = "entity_list"; self.maxix_menu_cursor = 0; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vehiclescan")
    {
        switch (index)
        {
            case 0:
                self maxix_refresh_vehicle_targets();
                self.maxix_vehicle_page = 0;
                self.maxix_menu_page = "vehicle_list";
                self.maxix_menu_cursor = 0;
                break;
            case 1:
                self maxix_refresh_vehicle_spawner_targets();
                self.maxix_vehicle_spawner_page = 0;
                self.maxix_menu_page = "vehicle_spawners";
                self.maxix_menu_cursor = 0;
                break;
            case 2:
                self maxix_refresh_vehicle_node_targets();
                self.maxix_vehicle_node_page = 0;
                self.maxix_menu_page = "vehicle_nodes";
                self.maxix_menu_cursor = 0;
                break;
            case 3: self maxix_print_vehicle_spawner_count(); break;
            case 4: self maxix_print_vehicle_node_count(); break;
            case 5:
                self maxix_refresh_vehicle_targets();
                self maxix_refresh_vehicle_spawner_targets();
                self maxix_refresh_vehicle_node_targets();
                self iPrintLn("^5[MAXIX]^7 Vehicle data refreshed.");
                break;
            default: self.maxix_menu_page = "world"; self.maxix_menu_cursor = 2; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vehicle_list")
    {
        if (index >= self.maxix_vehicle_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_vehicle_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_vehicle_targets.size)
        {
            self.maxix_selected_vehicle = self.maxix_vehicle_targets[map_value];
            self.maxix_menu_page = "vehicle_detail";
            self.maxix_menu_cursor = 0;
        }
        else if (map_value == -1) { self.maxix_vehicle_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_vehicle_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_vehicle_targets(); self.maxix_vehicle_page = 0; self.maxix_menu_cursor = 0; }
        else if (map_value == -4) { self.maxix_menu_page = "vehiclescan"; self.maxix_menu_cursor = 0; }
        else if (map_value == -5) self iPrintLn("^3[MAXIX]^7 No active vehicles found on this map.");
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vehicle_detail")
    {
        vehicle = self.maxix_selected_vehicle;
        if (!isDefined(vehicle) || !isDefined(vehicle.origin))
        {
            self iPrintLn("^3[MAXIX]^7 Selected vehicle is no longer available.");
            self.maxix_menu_page = "vehicle_list";
            self.maxix_menu_cursor = 0;
        }
        else if (index == 0) self maxix_print_vehicle_details(vehicle);
        else if (index == 1) self maxix_teleport_near_entity(vehicle);
        else if (index == 2)
        {
            self.maxix_saved_origin = vehicle.origin + (0, 0, 64);
            self.maxix_position_saved = true;
            self iPrintLn("^5[MAXIX]^7 Vehicle return point saved.");
        }
        else if (index == 3) self maxix_spawn_world_marker_at("test_sphere_silver", vehicle.origin + (0, 0, 24), vehicle.angles);
        else { self.maxix_menu_page = "vehicle_list"; self.maxix_menu_cursor = 0; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vehicle_spawners")
    {
        if (index >= self.maxix_vehicle_spawner_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_vehicle_spawner_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_vehicle_spawner_targets.size)
        {
            self.maxix_selected_vehicle_spawner = self.maxix_vehicle_spawner_targets[map_value];
            self.maxix_menu_page = "vehicle_spawner_detail";
            self.maxix_menu_cursor = 0;
        }
        else if (map_value == -1) { self.maxix_vehicle_spawner_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_vehicle_spawner_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_vehicle_spawner_targets(); self.maxix_vehicle_spawner_page = 0; self.maxix_menu_cursor = 0; }
        else if (map_value == -4) { self.maxix_menu_page = "vehiclescan"; self.maxix_menu_cursor = 1; }
        else if (map_value == -5) self iPrintLn("^3[MAXIX]^7 No vehicle spawners found.");
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vehicle_spawner_detail")
    {
        spawner = self.maxix_selected_vehicle_spawner;
        if (!isDefined(spawner) || !isDefined(spawner.origin))
        {
            self iPrintLn("^3[MAXIX]^7 Selected vehicle spawner is no longer available.");
            self.maxix_menu_page = "vehicle_spawners";
            self.maxix_menu_cursor = 0;
        }
        else if (index == 0) self maxix_print_entity_details(spawner);
        else if (index == 1) self maxix_teleport_near_entity(spawner);
        else { self.maxix_menu_page = "vehicle_spawners"; self.maxix_menu_cursor = 0; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vehicle_nodes")
    {
        if (index >= self.maxix_vehicle_node_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_vehicle_node_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_vehicle_node_targets.size)
        {
            self.maxix_selected_vehicle_node = self.maxix_vehicle_node_targets[map_value];
            self.maxix_menu_page = "vehicle_node_detail";
            self.maxix_menu_cursor = 0;
        }
        else if (map_value == -1) { self.maxix_vehicle_node_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_vehicle_node_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_vehicle_node_targets(); self.maxix_vehicle_node_page = 0; self.maxix_menu_cursor = 0; }
        else if (map_value == -4) { self.maxix_menu_page = "vehiclescan"; self.maxix_menu_cursor = 2; }
        else if (map_value == -5) self iPrintLn("^3[MAXIX]^7 No vehicle path nodes found.");
        self maxix_draw_menu(false);
        return;
    }

    if (page == "vehicle_node_detail")
    {
        node = self.maxix_selected_vehicle_node;
        if (!isDefined(node) || !isDefined(node.origin))
        {
            self iPrintLn("^3[MAXIX]^7 Selected vehicle node is no longer available.");
            self.maxix_menu_page = "vehicle_nodes";
            self.maxix_menu_cursor = 0;
        }
        else if (index == 0) self maxix_print_entity_details(node);
        else if (index == 1) self maxix_teleport_near_entity(node);
        else if (index == 2)
        {
            self.maxix_saved_origin = node.origin + (0, 0, 64);
            self.maxix_position_saved = true;
            self iPrintLn("^5[MAXIX]^7 Vehicle node return point saved.");
        }
        else { self.maxix_menu_page = "vehicle_nodes"; self.maxix_menu_cursor = 0; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "fx")
    {
        if (index == 0) { PlayFX(level.maxix_fx_marker, self GetOrigin()); self iPrintLn("^5[MAXIX]^7 Cyan marker FX played."); }
        else if (index == 1) { PlayFX(level.maxix_fx_green, self GetOrigin()); self iPrintLn("^5[MAXIX]^7 Green marker FX played."); }
        else if (index == 2) { PlayFX(level.maxix_fx_smoke, self GetOrigin()); self iPrintLn("^5[MAXIX]^7 Fire FX played."); }
        else if (index == 3) { PlayFX(level.maxix_fx_impact, self GetOrigin()); self iPrintLn("^5[MAXIX]^7 Impact FX played."); }
        else if (index == 4) self maxix_spawn_world_marker("test_sphere_silver");
        else if (index == 5) self maxix_clear_world_markers();
        else { self.maxix_menu_page = "world"; self.maxix_menu_cursor = 3; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "fx_assets")
    {
        if (index >= self.maxix_fx_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_fx_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_fx_targets.size)
            self maxix_play_catalog_fx(self.maxix_fx_targets[map_value]);
        else if (map_value == -1) { self.maxix_fx_catalog_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_fx_catalog_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_ensure_asset_catalogs(); self.maxix_fx_targets = level.maxix_fx_catalog; self.maxix_fx_catalog_page = 0; self.maxix_menu_cursor = 0; }
        else { self.maxix_menu_page = "world"; self.maxix_menu_cursor = 4; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "audio_assets")
    {
        if (index >= self.maxix_audio_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_audio_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_audio_targets.size)
            self maxix_play_catalog_sound(self.maxix_audio_targets[map_value]);
        else if (map_value == -1) { self.maxix_audio_catalog_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_audio_catalog_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_ensure_asset_catalogs(); self.maxix_audio_targets = level.maxix_audio_catalog; self.maxix_audio_catalog_page = 0; self.maxix_menu_cursor = 0; }
        else { self.maxix_menu_page = "world"; self.maxix_menu_cursor = 5; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "combat")
    {
        switch (index)
        {
            case 0: self maxix_toggle_combat_dvar("bullet_damage"); break;
            case 1: self maxix_toggle_combat_dvar("explosion_radius"); break;
            case 2: self maxix_toggle_combat_dvar("penetration"); break;
            case 3: self maxix_toggle_combat_dvar("knockback"); break;
            case 4: self.maxix_menu_page = "combat2"; self.maxix_menu_cursor = 0; break;
            case 5: self.maxix_menu_page = "aimbot"; self.maxix_menu_cursor = 0; break;
            case 6: self.maxix_menu_page = "esp_mods"; self.maxix_menu_cursor = 0; break;
            case 7: self maxix_restore_combat_settings(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 10; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "esp_mods")
    {
        switch (index)
        {
            case 0: self maxix_toggle_oracle_esp("enemies"); break;
            case 1: self maxix_toggle_oracle_esp("all"); break;
            case 2: self maxix_cycle_esp_color(); break;
            case 3: self maxix_toggle_constant_uav(); break;
            case 4: self maxix_toggle_oneshot_kill(); break;
            case 5: self maxix_toggle_super_melee(); break;
            case 6: self maxix_toggle_killaura(); break;
            case 7: self maxix_disable_esp_and_cheats(); break;
            default: self.maxix_menu_page = "visuals"; self.maxix_menu_cursor = 0; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "aimbot")
    {
        switch (index)
        {
            case 0: self maxix_toggle_aimbot(); break;
            case 1: self.maxix_menu_page = "aimbot_style"; self.maxix_menu_cursor = 0; break;
            case 2: self.maxix_menu_page = "aimbot_filter"; self.maxix_menu_cursor = 0; break;
            case 3: self.maxix_menu_page = "aimbot_priority"; self.maxix_menu_cursor = 0; break;
            case 4: self.maxix_menu_page = "aimbot_part"; self.maxix_menu_cursor = 0; break;
            case 5: self.maxix_menu_page = "aimbot_activation"; self.maxix_menu_cursor = 0; break;
            case 6: self.maxix_menu_page = "aimbot_fov"; self.maxix_menu_cursor = 0; break;
            case 7: self maxix_toggle_aimassist(); break;
            case 8: self maxix_restore_aim_settings(); break;
            default: self maxix_go_back(); break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "aimbot_style")
    {
        if (index == 0) { self.maxix_aimbot_style = "legit"; self.maxix_aimbot_activation = "ads"; self.maxix_aimbot_smoothing = 0.14; self.maxix_aimbot_fov = 15; }
        else if (index == 1) { self.maxix_aimbot_style = "smooth"; self.maxix_aimbot_smoothing = 0.28; self.maxix_aimbot_activation = "ads"; }
        else if (index == 2) { self.maxix_aimbot_style = "dynamic"; self.maxix_aimbot_smoothing = 0.28; self.maxix_aimbot_activation = "ads"; self.maxix_aimbot_fov = 45; }
        else if (index == 3) { self.maxix_aimbot_style = "predictive"; self.maxix_aimbot_smoothing = 0.38; self.maxix_aimbot_activation = "ads"; self.maxix_aimbot_fov = 60; }
        else if (index == 4) { self.maxix_aimbot_style = "tracking"; self.maxix_aimbot_smoothing = 0.24; self.maxix_aimbot_activation = "ads"; self.maxix_aimbot_fov = 45; }
        else if (index == 5) { self.maxix_aimbot_style = "flick"; self.maxix_aimbot_smoothing = 0.72; self.maxix_aimbot_fov = 60; self.maxix_aimbot_activation = "ads"; }
        else if (index == 6) { self.maxix_aimbot_style = "snap"; self.maxix_aimbot_smoothing = 1.0; }
        else if (index == 7) { self.maxix_aimbot_style = "rage"; self.maxix_aimbot_smoothing = 1.0; self.maxix_aimbot_fov = 180; self.maxix_aimbot_activation = "always"; }
        else if (index == 8) { self.maxix_aimbot_style = "unfair"; self.maxix_aimbot_smoothing = 1.0; self.maxix_aimbot_fov = 180; self.maxix_aimbot_activation = "always"; }
        else { self maxix_go_back(); return; }
        self.maxix_aimbot_ads_only = (self.maxix_aimbot_activation == "ads");
        self.maxix_aimbot_locked_target = undefined;
        self iPrintLn("^5[MAXIX AIM]^7 Style: " + self.maxix_aimbot_style);
        self maxix_draw_menu(false);
        return;
    }

    if (page == "aimbot_filter")
    {
        if (index == 0) self.maxix_aimbot_target_filter = "all";
        else if (index == 1) self.maxix_aimbot_target_filter = "players";
        else if (index == 2) self.maxix_aimbot_target_filter = "bots";
        else { self maxix_go_back(); return; }
        self iPrintLn("^5[MAXIX AIM]^7 Target filter: " + self.maxix_aimbot_target_filter);
        self maxix_draw_menu(false);
        return;
    }

    if (page == "aimbot_priority")
    {
        if (index == 0) self.maxix_aimbot_priority = "crosshair";
        else if (index == 1) self.maxix_aimbot_priority = "distance";
        else if (index == 2) self.maxix_aimbot_priority = "weakest";
        else { self maxix_go_back(); return; }
        self iPrintLn("^5[MAXIX AIM]^7 Target priority: " + self.maxix_aimbot_priority);
        self maxix_draw_menu(false);
        return;
    }

    if (page == "aimbot_part")
    {
        if (index == 0) self.maxix_aimbot_target_mode = "head";
        else if (index == 1) self.maxix_aimbot_target_mode = "chest";
        else if (index == 2) self.maxix_aimbot_target_mode = "body";
        else { self maxix_go_back(); return; }
        self iPrintLn("^5[MAXIX AIM]^7 Aim location: " + self.maxix_aimbot_target_mode);
        self maxix_draw_menu(false);
        return;
    }

    if (page == "aimbot_activation")
    {
        if (index == 0) self.maxix_aimbot_activation = "ads";
        else if (index == 1) self.maxix_aimbot_activation = "always";
        else { self maxix_go_back(); return; }
        self.maxix_aimbot_ads_only = (self.maxix_aimbot_activation == "ads");
        self iPrintLn("^5[MAXIX AIM]^7 Activation: " + self.maxix_aimbot_activation);
        self maxix_draw_menu(false);
        return;
    }

    if (page == "aimbot_fov")
    {
        fovs = [15, 30, 60, 90, 180];
        if (index >= 0 && index < fovs.size) self maxix_set_aimbot_fov(fovs[index]);
        else { self maxix_go_back(); return; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "combat2")
    {
        switch (index)
        {
            case 0: self maxix_adjust_combat_dvar("bg_bulletExplDmgFactor", 0.5, 0); break;
            case 1: self maxix_adjust_combat_dvar("bg_bulletExplDmgFactor", -0.5, 0); break;
            case 2: self maxix_adjust_combat_dvar("bg_bulletExplRadius", 50, 0); break;
            case 3: self maxix_adjust_combat_dvar("bg_bulletExplRadius", -50, 0); break;
            case 4: self maxix_adjust_combat_dvar("g_knockback", 250, 0); break;
            case 5: self maxix_adjust_combat_dvar("g_knockback", -250, 0); break;
            case 6: self maxix_restore_combat_settings(); break;
            default: self.maxix_menu_page = "combat"; self.maxix_menu_cursor = 4; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "tools")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "debug"; self.maxix_menu_cursor = 0; break;
            case 1: self.maxix_menu_page = "diagnostics"; self.maxix_menu_cursor = 0; break;
            case 2: self.maxix_menu_page = "dvarlab"; self.maxix_menu_cursor = 0; break;
            case 3: self.maxix_menu_page = "dvar_groups"; self.maxix_menu_cursor = 0; break;
            case 4: self.maxix_menu_page = "botlab"; self.maxix_menu_cursor = 0; break;
            case 5: self maxix_clear_world_markers(); break;
            case 6: self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 0; break;
            case 7: self maxix_refresh_menu_hud(); return;
            case 8: self maxix_restore_all_changes(); break;
            default: self.maxix_menu_page = "main"; self.maxix_menu_cursor = 11; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "progression")
    {
        switch (index)
        {
            case 0: self.maxix_menu_page = "unlock_confirm"; self.maxix_menu_cursor = 0; break;
            case 1:
                self.maxix_custom_prestige_value = self GetRankedPlayerDataReservedInt("prestigeLevel");
                self.maxix_menu_page = "prestige"; self.maxix_menu_cursor = 0;
                break;
            case 2:
                self.maxix_custom_rank_value = 1;
                if (isDefined(self.pers) && isDefined(self.pers["rank"])) self.maxix_custom_rank_value = self.pers["rank"] + 1;
                self.maxix_menu_page = "progression_rank"; self.maxix_menu_cursor = 0;
                break;
            case 3:
                self.maxix_custom_xp_value = self GetRankedPlayerData("experience");
                self.maxix_menu_page = "progression_xp"; self.maxix_menu_cursor = 0;
                break;
            case 4: self.maxix_menu_page = "progression_weapon"; self.maxix_menu_cursor = 0; break;
            case 5: self maxix_write_profile_stat("unlockPoints", 5000); break;
            case 6: self.maxix_menu_page = "progression_stats"; self.maxix_menu_cursor = 0; break;
            case 7: self.maxix_menu_page = "profile_snapshot"; self.maxix_menu_cursor = 0; break;
            case 8: self maxix_print_profile_report(); break;
            default: self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 6; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "unlock_confirm")
    {
        if (index == 0) self maxix_apply_unlock_all_profile();
        else self.maxix_menu_page = "progression";
        self.maxix_menu_cursor = 0;
        self maxix_draw_menu(false);
        return;
    }

    if (page == "prestige")
    {
        if (index >= 0 && index <= 6) self maxix_set_profile_prestige(index);
        else if (index == 7) { self.maxix_menu_page = "prestige2"; self.maxix_menu_cursor = 0; }
        else if (index == 8)
        {
            self.maxix_custom_prestige_source = "prestige";
            self.maxix_custom_prestige_value = self GetRankedPlayerDataReservedInt("prestigeLevel");
            if (isDefined(self.maxix_visual_prestige_value)) self.maxix_custom_prestige_value = self.maxix_visual_prestige_value;
            self.maxix_numeric_step = 1;
            self.maxix_menu_page = "prestige_custom"; self.maxix_menu_cursor = 0;
        }
        else if (index == 9) self maxix_print_profile_report();
        else { self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 1; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "prestige2")
    {
        if (index >= 0 && index <= 5) self maxix_set_profile_prestige(index + 7);
        else if (index == 6)
        {
            self.maxix_custom_prestige_source = "prestige2";
            self.maxix_custom_prestige_value = self GetRankedPlayerDataReservedInt("prestigeLevel");
            if (isDefined(self.maxix_visual_prestige_value)) self.maxix_custom_prestige_value = self.maxix_visual_prestige_value;
            self.maxix_numeric_step = 1;
            self.maxix_menu_page = "prestige_custom"; self.maxix_menu_cursor = 0;
        }
        else if (index == 7) self maxix_print_profile_report();
        else { self.maxix_menu_page = "prestige"; self.maxix_menu_cursor = 7; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "prestige_custom")
    {
        if (index == 0 || index == 3) self maxix_cycle_numeric_step();
        else if (index == 1) self maxix_adjust_numeric_editor_value("prestige", self.maxix_numeric_step);
        else if (index == 2) self maxix_adjust_numeric_editor_value("prestige", 0 - self.maxix_numeric_step);
        else if (index == 4) self maxix_set_numeric_editor_bound("prestige", false);
        else if (index == 5) self maxix_set_numeric_editor_bound("prestige", true);
        else if (index == 6) self maxix_set_profile_prestige(self.maxix_custom_prestige_value);
        else if (index == 7) { self maxix_go_back(); return; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "progression_rank")
    {
        ranks = [1, 20, 40, 50, 60, 100, 500, 999, 1000];
        if (index >= 0 && index < ranks.size) self maxix_set_profile_rank(ranks[index]);
        else if (index == 9)
        {
            self.maxix_custom_rank_value = 1;
            if (isDefined(self.maxix_visual_rank_value)) self.maxix_custom_rank_value = self.maxix_visual_rank_value;
            else if (isDefined(self.pers) && isDefined(self.pers["rank"])) self.maxix_custom_rank_value = self.pers["rank"] + 1;
            self.maxix_numeric_step = 1;
            self.maxix_menu_page = "rank_custom"; self.maxix_menu_cursor = 0;
        }
        else if (index == 10) self maxix_print_profile_report();
        else { self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 2; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "rank_custom")
    {
        if (index == 0 || index == 3) self maxix_cycle_numeric_step();
        else if (index == 1) self maxix_adjust_numeric_editor_value("rank", self.maxix_numeric_step);
        else if (index == 2) self maxix_adjust_numeric_editor_value("rank", 0 - self.maxix_numeric_step);
        else if (index == 4) self maxix_set_numeric_editor_bound("rank", false);
        else if (index == 5) self maxix_set_numeric_editor_bound("rank", true);
        else if (index == 6) self maxix_set_profile_rank(self.maxix_custom_rank_value);
        else if (index == 7) { self maxix_go_back(); return; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "progression_xp")
    {
        switch (index)
        {
            case 0: self maxix_add_profile_xp(500); break;
            case 1: self maxix_add_profile_xp(2500); break;
            case 2: self maxix_add_profile_xp(10000); break;
            case 3: self maxix_add_profile_xp(25000); break;
            case 4: self maxix_set_profile_xp(50000); break;
            case 5: self maxix_set_profile_xp(100000); break;
            case 6: self maxix_set_profile_xp(self maxix_get_engine_max_xp()); break;
            case 7:
                if (isDefined(self.maxix_profile_xp_original)) self maxix_set_profile_xp(self.maxix_profile_xp_original);
                else self iPrintLn("^3[MAXIX PROFILE]^7 No original XP snapshot captured yet.");
                break;
            case 8: self maxix_print_profile_report(); break;
            case 9:
                self.maxix_custom_xp_value = self GetRankedPlayerData("experience");
                self.maxix_numeric_step = 1;
                self.maxix_menu_page = "xp_custom"; self.maxix_menu_cursor = 0;
                break;
            default: self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 3; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "xp_custom")
    {
        if (index == 0 || index == 3) self maxix_cycle_numeric_step();
        else if (index == 1) self maxix_adjust_numeric_editor_value("xp", self.maxix_numeric_step);
        else if (index == 2) self maxix_adjust_numeric_editor_value("xp", 0 - self.maxix_numeric_step);
        else if (index == 4) self maxix_set_numeric_editor_bound("xp", false);
        else if (index == 5) self maxix_set_numeric_editor_bound("xp", true);
        else if (index == 6) self maxix_set_profile_xp(self.maxix_custom_xp_value);
        else if (index == 7) { self maxix_go_back(); return; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "progression_weapon")
    {
        switch (index)
        {
            case 0: self maxix_adjust_current_weapon_xp(500, false); break;
            case 1: self maxix_adjust_current_weapon_xp(2500, false); break;
            case 2: self maxix_adjust_current_weapon_xp(10000, false); break;
            case 3: self maxix_adjust_current_weapon_xp(0, true); break;
            case 4: self maxix_write_current_weapon_xp(0); break;
            case 5: self maxix_print_current_weapon_xp(); break;
            default: self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 4; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "progression_stats")
    {
        switch (index)
        {
            case 0: self maxix_write_profile_stat("bestKills", 100); break;
            case 1: self maxix_write_profile_stat("bestKills", 500); break;
            case 2: self maxix_write_profile_stat("mostXp", 10000); break;
            case 3: self maxix_write_profile_stat("mostXp", self maxix_get_engine_max_xp()); break;
            case 4: self maxix_write_profile_stat("mostDeaths", 0); break;
            case 5: self maxix_write_best_weapon_stat("kills", 1000); break;
            case 6: self maxix_write_best_weapon_stat("headShots", 1000); break;
            case 7: self maxix_write_best_weapon_stat("hits", 1000); break;
            case 8: self maxix_write_best_weapon_stat("deaths", 0); break;
            default: self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 6; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "profile_snapshot")
    {
        if (index == 0) self maxix_capture_profile_snapshot();
        else if (index == 1) self maxix_restore_profile_snapshot();
        else { self.maxix_menu_page = "progression"; self.maxix_menu_cursor = 7; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "debug")
    {
        if (index == 0) self maxix_print_position_info();
        else if (index == 1) self maxix_print_velocity_info();
        else if (index == 2) self maxix_print_weapon_debug_info();
        else if (index == 3) self maxix_print_match_debug_info();
        else if (index == 4) self maxix_print_loadout_debug_info();
        else if (index == 5) self maxix_print_world_debug_info();
        else if (index == 6) self maxix_restore_all_changes();
        else { self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 0; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "diagnostics")
    {
        if (index == 0) self maxix_print_map_gametype();
        else if (index == 1) self iPrintLn("^5[MAXIX]^7 Build: " + level.maxix_ultimate_version + " | AlterWare IW6 MP");
        else if (index == 2) self maxix_print_connected_player_count();
        else if (index == 3) self maxix_print_connected_players();
        else if (index == 4) self maxix_print_bot_count();
        else if (index == 5) { self maxix_print_vehicle_spawner_count(); self maxix_print_vehicle_node_count(); }
        else if (index == 6) self maxix_print_sv_cheats_status();
        else { self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 1; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "dvarlab")
    {
        switch (index)
        {
            case 0: self maxix_toggle_tracked_dvar("bg_bunnyHopAuto"); break;
            case 1: self maxix_toggle_tracked_dvar("bg_climbAnything"); break;
            case 2: self maxix_toggle_tracked_dvar("g_allowvote"); break;
            case 3: self maxix_set_tracked_dvar("g_inactivity", 0); break;
            case 4: self maxix_set_tracked_dvar("g_inactivity", 300); break;
            case 5: self maxix_set_tracked_dvar("g_maxDroppedWeapons", 32); break;
            case 6: self.maxix_menu_page = "dvarlab2"; self.maxix_menu_cursor = 0; break;
            case 7: self maxix_restore_dvar_lab(); break;
            default: self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 2; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "dvarlab2")
    {
        switch (index)
        {
            case 0: self maxix_set_tracked_dvar("g_gravity", 800); break;
            case 1: self maxix_set_tracked_dvar("g_gravity", 650); break;
            case 2: self maxix_set_tracked_dvar("g_gravity", 500); break;
            case 3: self maxix_set_tracked_dvar("g_gravity", 300); break;
            case 4: self maxix_set_tracked_dvar("g_knockback", 0); break;
            case 5: self maxix_set_tracked_dvar("g_knockback", 500); break;
            case 6: self maxix_set_tracked_dvar("g_knockback", 1000); break;
            case 7: self maxix_set_tracked_dvar("g_knockback", 1500); break;
            case 8: self maxix_set_tracked_dvar("g_knockback", 2000); break;
            case 9: self.maxix_menu_page = "dvarlab3"; self.maxix_menu_cursor = 0; break;
            default: self.maxix_menu_page = "dvarlab"; self.maxix_menu_cursor = 6; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "dvarlab3")
    {
        switch (index)
        {
            case 0: self maxix_set_tracked_dvar("bg_bulletExplDmgFactor", 0.5); break;
            case 1: self maxix_set_tracked_dvar("bg_bulletExplDmgFactor", 1.0); break;
            case 2: self maxix_set_tracked_dvar("bg_bulletExplDmgFactor", 1.5); break;
            case 3: self maxix_set_tracked_dvar("bg_bulletExplDmgFactor", 2.0); break;
            case 4: self maxix_set_tracked_dvar("bg_bulletExplRadius", 100); break;
            case 5: self maxix_set_tracked_dvar("bg_bulletExplRadius", 200); break;
            case 6: self maxix_set_tracked_dvar("bg_bulletExplRadius", 300); break;
            case 7: self maxix_set_tracked_dvar("bg_bulletExplRadius", 500); break;
            case 8: self maxix_restore_dvar_lab(); break;
            default: self.maxix_menu_page = "dvarlab2"; self.maxix_menu_cursor = 9; break;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "dvar_groups")
    {
        groups = self maxix_get_dvar_groups();
        if (index >= groups.size) { self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 3; }
        else if (index == groups.size - 1) { self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 3; }
        else
        {
            self.maxix_dvar_group_index = index;
            self.maxix_dvar_group = groups[index];
            self.maxix_dvar_page = 0;
            self maxix_refresh_dvar_targets();
            self.maxix_menu_page = "dvar_list";
            self.maxix_menu_cursor = 0;
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "dvar_list")
    {
        if (index >= self.maxix_dvar_menu_map.size) { self maxix_draw_menu(false); return; }
        map_value = self.maxix_dvar_menu_map[index];
        if (map_value >= 0 && map_value < self.maxix_dvar_targets.size)
        {
            self.maxix_selected_dvar = self.maxix_dvar_targets[map_value];
            self.maxix_dvar_last_cursor = index;
            self.maxix_menu_page = "dvar_detail";
            self.maxix_menu_cursor = 0;
        }
        else if (map_value == -1) { self.maxix_dvar_page--; self.maxix_menu_cursor = 0; }
        else if (map_value == -2) { self.maxix_dvar_page++; self.maxix_menu_cursor = 0; }
        else if (map_value == -3) { self maxix_refresh_dvar_targets(); self.maxix_dvar_page = 0; self.maxix_menu_cursor = 0; }
        else { self.maxix_menu_page = "dvar_groups"; self.maxix_menu_cursor = self.maxix_dvar_group_index; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "dvar_detail")
    {
        dvar_name = self.maxix_selected_dvar;
        dvar_type = self maxix_get_dvar_edit_type(dvar_name);
        if (index == 0)
        {
            dvar_value = GetDvar(dvar_name);
            self iPrintLn("^5[MAXIX DVAR]^7 " + dvar_name + " = " + dvar_value);
        }
        else if (dvar_type == "boolean")
        {
            if (index == 1) self maxix_toggle_tracked_dvar(dvar_name);
            else if (index == 2) self maxix_restore_tracked_dvar_names([dvar_name]);
            else { self.maxix_menu_page = "dvar_list"; self.maxix_menu_cursor = self.maxix_dvar_last_cursor; }
        }
        else if (dvar_type == "numeric")
        {
            if (index == 1) self maxix_adjust_explorer_dvar(1);
            else if (index == 2) self maxix_adjust_explorer_dvar(-1);
            else if (index == 3) self maxix_restore_tracked_dvar_names([dvar_name]);
            else { self.maxix_menu_page = "dvar_list"; self.maxix_menu_cursor = self.maxix_dvar_last_cursor; }
        }
        else
        {
            if (index == 1 && dvar_type == "locked")
                self iPrintLn("^3[MAXIX DVAR]^7 sv_cheats is locked ON by the MAXIX session policy.");
            else if (index == 1)
                self iPrintLn("^3[MAXIX DVAR]^7 This value is non-scalar, protected, or not editable from this GSC context.");
            else { self.maxix_menu_page = "dvar_list"; self.maxix_menu_cursor = self.maxix_dvar_last_cursor; }
        }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "botlab")
    {
        if (index == 0) self maxix_cycle_bot_spawn_team();
        else if (index == 1) self maxix_spawn_test_clients(1);
        else if (index == 2) self maxix_spawn_test_clients(2);
        else if (index == 3) self maxix_spawn_test_clients(4);
        else if (index == 4) self maxix_spawn_test_clients(8);
        else if (index == 5) self maxix_print_bot_count();
        else if (index == 6) self maxix_print_bots();
        else if (index == 7) { self.maxix_menu_page = "botlab_difficulty"; self.maxix_menu_cursor = 0; }
        else if (index == 8) { self.maxix_menu_page = "botlab_personality"; self.maxix_menu_cursor = 0; }
        else if (index == 9) { self.maxix_menu_page = "botlab_flags"; self.maxix_menu_cursor = 0; }
        else if (index == 10) { self maxix_refresh_player_targets(); self iPrintLn("^5[MAXIX]^7 Player list refreshed."); }
        else { self.maxix_menu_page = "tools"; self.maxix_menu_cursor = 4; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "botlab_difficulty")
    {
        if (index == 0) self maxix_apply_bot_difficulty_all("recruit");
        else if (index == 1) self maxix_apply_bot_difficulty_all("regular");
        else if (index == 2) self maxix_apply_bot_difficulty_all("hardened");
        else if (index == 3) self maxix_apply_bot_difficulty_all("veteran");
        else if (index == 4) self maxix_apply_bot_difficulty_all("default");
        else { self.maxix_menu_page = "botlab"; self.maxix_menu_cursor = 7; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "botlab_personality")
    {
        if (index == 0) self maxix_apply_bot_personality_all("default");
        else if (index == 1) self maxix_apply_bot_personality_all("run_and_gun");
        else if (index == 2) self maxix_apply_bot_personality_all("cqb");
        else if (index == 3) self maxix_apply_bot_personality_all("camper");
        else { self.maxix_menu_page = "botlab"; self.maxix_menu_cursor = 8; }
        self maxix_draw_menu(false);
        return;
    }

    if (page == "botlab_flags")
    {
        if (index == 0) self maxix_toggle_global_bot_flag("force_sprint");
        else if (index == 1) self maxix_toggle_global_bot_flag("cautious");
        else if (index == 2) self maxix_toggle_global_bot_flag("prefer_melee");
        else if (index == 3) self maxix_toggle_global_bot_flag("no_enemy_search");
        else if (index == 4) self maxix_toggle_global_bot_flag("path_traverse_wait");
        else if (index == 5) self maxix_toggle_global_bot_flag("grenade_objectives");
        else if (index == 6) self maxix_toggle_global_bot_flag("disable_movement");
        else if (index == 7) self maxix_toggle_global_bot_flag("disable_rotation");
        else if (index == 8) self maxix_restore_global_bot_flags();
        else { self.maxix_menu_page = "botlab"; self.maxix_menu_cursor = 9; }
        self maxix_draw_menu(false);
        return;
    }
}

/* ----------------------- FULL EDITION ASSET ENGINES --------------------- */

maxix_catalog_display_name(value)
{
    if (!isDefined(value)) return "UNKNOWN";
    if (value.size <= 26) return value;
    return GetSubStr(value, 0, 23) + "...";
}

maxix_ensure_asset_catalogs()
{
    if (!isDefined(level.maxix_fx_catalog)) level.maxix_fx_catalog = self maxix_get_fx_catalog_data();
    if (!isDefined(level.maxix_audio_catalog)) level.maxix_audio_catalog = self maxix_get_audio_catalog_data();
}

maxix_get_fx_catalog_data()
{
    items = [];
    part = self maxix_get_fx_catalog_part_1();
    for (i = 0; i < part.size; i++) items[items.size] = part[i];
    part = self maxix_get_fx_catalog_part_2();
    for (i = 0; i < part.size; i++) items[items.size] = part[i];
    part = self maxix_get_fx_catalog_part_3();
    for (i = 0; i < part.size; i++) items[items.size] = part[i];
    part = self maxix_get_fx_catalog_part_4();
    for (i = 0; i < part.size; i++) items[items.size] = part[i];
    return items;
}

maxix_get_fx_catalog_part_1()
{
    return [
        "fx/animals/bats_single_spooked", "fx/animals/bats_swarm", "fx/animals/birds_tropical_panicked", "fx/animals/birds_tropical_runner", "fx/animals/pigeon_ivanguard_window_runner_mp",
        "fx/breakables/toy_concrete_barrier_02", "fx/distortion/heat_haze_mirage_02", "fx/dust/amb_dust_light_small_mixlit2_02", "fx/dust/amb_dust_light_smaller_mixlit_02", "fx/dust/bouncing_betty_swirl",
        "fx/dust/fx_dust_ground_fast", "fx/dust/fx_motes_fast", "fx/dust/fx_motes_still", "fx/dust/nuke_aftermath_mp", "fx/dust/room_dust_200_blend_mp_vacant_light",
        "fx/dust/room_dust_200_blend_mp_vacant_light_fh", "fx/dust/sniper_dust_kickup", "fx/dust/sniper_dust_kickup_accum_suppress", "fx/dust/sniper_dust_kickup_accum_supress_minimal", "fx/dust/sniper_dust_kickup_minimal",
        "fx/explosions/aerial_explosion", "fx/explosions/aerial_explosion_ac130_coop", "fx/explosions/aerial_explosion_harrier", "fx/explosions/aerial_explosion_large", "fx/explosions/airburst",
        "fx/explosions/alien_hive_explosion", "fx/explosions/bouncing_betty_explosion", "fx/explosions/breach_room_cheap", "fx/explosions/building_explosion_gulag", "fx/explosions/building_explosion_huge_gulag",
        "fx/explosions/clusterbomb", "fx/explosions/clusterbomb_exp_direct_runner", "fx/explosions/clusterbomb_exp_direct_runner_cheap", "fx/explosions/clusterbomb_exp_direct_runner_stealth", "fx/explosions/clusterbomb_no_fount",
        "fx/explosions/grenadeexp_default", "fx/explosions/helicopter_explosion_osprey", "fx/explosions/helicopter_explosion_osprey_air_mp", "fx/explosions/helicopter_explosion_secondary_small", "fx/explosions/killstreak_explosion_quick",
        "fx/explosions/large_vehicle_explosion", "fx/explosions/player_death_nuke", "fx/explosions/player_death_nuke_bright", "fx/explosions/player_death_nuke_flash", "fx/explosions/player_death_nuke_flash_alien",
        "fx/explosions/player_death_nuke_flash_bright", "fx/explosions/small_vehicle_explosion_new", "fx/explosions/sniper_incendiary", "fx/explosions/snow_sattelite_impact", "fx/explosions/snow_tree_impact",
        "fx/explosions/sparks_a", "fx/explosions/stinger_explosion", "fx/explosions/tanker_explosion", "fx/explosions/transformer_sparks_b_sound", "fx/explosions/transformer_sparks_f_sound",
        "fx/explosions/tv_explosion", "fx/explosions/tv_flatscreen_explosion", "fx/explosions/tv_flatscreen_explosion_quick", "fx/explosions/uav_advanced_death", "fx/explosions/wall_explosion_pm_a",
        "fx/explosions/wallfan_explosion_dmg", "fx/fire/car_fire_subtle_mp", "fx/fire/fire_smoke_trail_L_emitter", "fx/fire/heat_lamp_distortion", "fx/fire/jet_afterburner",
        "fx/fire/jet_afterburner_harrier", "fx/fire/jet_afterburner_harrier_damaged", "fx/fire/jet_engine_ac130", "fx/fire/molotov_bottle_fire", "fx/impacts/beer_barrel_spill",
        "fx/impacts/bouncing_betty_launch_dirt", "fx/impacts/large_metal_painted_hit", "fx/impacts/large_metalhit_1", "fx/impacts/pipe_oil_barrel_spill", "fx/impacts/pipe_oil_barrel_squirt",
        "fx/impacts/pipe_steam", "fx/impacts/small_snowhit", "fx/lights/light_detonator_blink", "fx/lights/lights_red_sm", "fx/lights/vfx_light_util_square",
        "fx/lights/vfx_light_util_square_fh", "fx/maps/hijack/hijack_engine_trail", "fx/maps/mp_fahrenheit/birds_tropical_panicked", "fx/maps/mp_fahrenheit/birds_tropical_panicked_runner", "fx/maps/mp_fahrenheit/mp_fh_rain_storm",
        "fx/maps/mp_lonestar/mp_ls_bees", "fx/maps/mp_lonestar/mp_ls_blowtrash_runner", "fx/maps/mp_lonestar/mp_ls_car_smash", "fx/maps/mp_lonestar/mp_ls_cg_vista_falling", "fx/maps/mp_lonestar/mp_ls_concrete_smash",
        "fx/maps/mp_lonestar/mp_ls_dust_fall", "fx/maps/mp_lonestar/mp_ls_dustkickup", "fx/maps/mp_lonestar/mp_ls_dustkickup_surface", "fx/maps/mp_lonestar/mp_ls_gaspipe_fire", "fx/maps/mp_lonestar/mp_ls_godray_quad",
        "fx/maps/mp_lonestar/mp_ls_godray_single", "fx/maps/mp_lonestar/mp_ls_godray_taper", "fx/maps/mp_lonestar/mp_ls_godray_thin", "fx/maps/mp_lonestar/mp_ls_godraylarge", "fx/maps/mp_lonestar/mp_ls_ng_bricks_falling",
        "fx/maps/mp_lonestar/mp_ls_ng_vista_falling", "fx/maps/mp_lonestar/mp_ls_panel", "fx/maps/mp_lonestar/mp_ls_quake_chunks", "fx/maps/mp_lonestar/mp_ls_quake_debris", "fx/maps/mp_lonestar/mp_ls_quake_debris_lrg",
        "fx/maps/mp_lonestar/mp_ls_quake_dust_int", "fx/maps/mp_lonestar/mp_ls_quake_dustfall", "fx/maps/mp_lonestar/mp_ls_trash_runner", "fx/maps/mp_lonestar/mp_ls_trash_wide_runner", "fx/maps/mp_lonestar/mp_ls_trim",
        "fx/maps/mp_lonestar/mp_ls_vista_dust", "fx/maps/mp_park/building_smolder_embers", "fx/maps/mp_park/building_smolder_embers_ngo", "fx/maps/mp_prisonbreak/mp_pb_burntsmoke", "fx/maps/mp_prisonbreak/mp_pb_distantfall",
        "fx/maps/mp_prisonbreak/mp_pb_dustmotes", "fx/maps/mp_prisonbreak/mp_pb_embers", "fx/maps/mp_prisonbreak/mp_pb_fire", "fx/maps/mp_prisonbreak/mp_pb_godray_thin", "fx/maps/mp_prisonbreak/mp_pb_godraylarge",
        "fx/maps/mp_prisonbreak/mp_pb_largefall", "fx/maps/mp_prisonbreak/mp_pb_smokecol", "fx/maps/mp_prisonbreak/mp_pb_smokefiller", "fx/maps/mp_prisonbreak/mp_pb_smokeplume", "fx/maps/mp_prisonbreak/mp_pb_smokeplumelrg",
        "fx/maps/mp_prisonbreak/mp_pb_thicksmoke", "fx/maps/mp_prisonbreak/mp_pb_water_stream", "fx/maps/mp_prisonbreak/mp_pb_waterfall", "fx/maps/mp_prisonbreak/mp_pb_waterfall_crest", "fx/maps/mp_prisonbreak/mp_pb_waterfallsplash",
        "fx/maps/mp_prisonbreak/mp_pb_waterlock", "fx/maps/mp_warhawk/mortar_impact", "fx/misc/ac130_cloud", "fx/misc/aircraft_light_cockpit_blue", "fx/misc/aircraft_light_cockpit_red",
        "fx/misc/aircraft_light_hindspot", "fx/misc/aircraft_light_red_blink", "fx/misc/aircraft_light_white_blink", "fx/misc/aircraft_light_wingtip_green", "fx/misc/aircraft_light_wingtip_red",
        "fx/misc/bird_seagull_flock_large_flyby", "fx/misc/drips_slow_10x10_mp", "fx/misc/drips_slow_dark", "fx/misc/drips_slow_wide_sov", "fx/misc/flare_ambient",
        "fx/misc/flare_ambient_green", "fx/misc/flares_cobra", "fx/misc/flocking_birds_mp_runner", "fx/misc/flowers_blowing_petals", "fx/misc/flowers_blowing_petals_dense",
        "fx/misc/fluorescent_glow", "fx/misc/gnats_mp", "fx/misc/insects_carcass_flies_dark", "fx/misc/insects_carcass_flies_heavy", "fx/misc/insects_carcass_flies_sm",
        "fx/misc/insects_carcass_flies_sm_02", "fx/misc/insects_dragonfly_runner_a", "fx/misc/ir_beacon_coop", "fx/misc/laser_glow", "fx/misc/leaves_fall_gentlewind_green_100_mp",
        "fx/misc/light_c4_blink", "fx/misc/light_mine_blink_friendly", "fx/misc/tracer_incoming", "fx/misc/vultures_circling", "fx/misc/wavebreak_runner_mp",
        "fx/misc/wavebreak_runner_mp_short", "fx/muzzleflashes/ac130_105mm", "fx/muzzleflashes/ac130_40mm", "fx/muzzleflashes/shotgunflash", "fx/props/barrelexp",
        "fx/props/cash_player_drop", "fx/props/glow_latern", "fx/props/osprey_blades_anim_down", "fx/props/osprey_blades_anim_up", "fx/props/osprey_blades_default",
        "fx/props/osprey_blades_up", "fx/props/osprey_bottom_door_left_anim_close", "fx/props/osprey_bottom_door_left_anim_open", "fx/props/osprey_bottom_door_left_default", "fx/props/osprey_bottom_door_left_up",
        "fx/props/osprey_bottom_door_right_anim_close", "fx/props/osprey_bottom_door_right_anim_open", "fx/props/osprey_bottom_door_right_default", "fx/props/osprey_bottom_door_right_up", "fx/sand/fx_sand_lg_fast",
        "fx/sand/sand_spray_oriented", "fx/sand/sand_spray_oriented_short", "fx/smoke/amb_int_haze_frag", "fx/smoke/angel_flare_geotrail", "fx/smoke/angel_flare_swirl_runner",
        "fx/smoke/bg_smoke_plume_mp", "fx/smoke/chimney_smoke_mp_snow", "fx/smoke/ground_smoke_launch_a", "fx/smoke/ground_steam_fh", "fx/smoke/jet_contrail",
        "fx/smoke/poisonous_gas_linger_medium_thick_killer_instant", "fx/smoke/remote_heli_damage_smoke_runner", "fx/smoke/smoke_grenade_11sec_mp", "fx/smoke/smoke_trail_black_heli_emitter", "fx/smoke/smoke_trail_white_heli",
        "fx/smoke/smoke_trail_white_heli_emitter", "fx/snow/snow_door_runner", "fx/snow/snow_falling_tree_mp", "fx/snow/snow_light_mp", "fx/snow/snow_light_mp_oneshot",
        "fx/snow/snow_spray_oriented_short", "fx/snow/snow_window_runner", "fx/water/drips_faucet_slow", "fx/water/water_drips_fat_fast_speed_mp", "fx/water/water_fountain_spout_02",
        "fx/weather/ash_hamburg_cheap", "fx/weather/cloud_mountains_far_small", "fx/weather/lightning_mp_storm", "fx/weather/rain_fahrenheit_indoor", "fx/weather/rain_mp_bootleg",
        "fx/weather/rain_splash_lite_128x128", "fx/weather/rain_splash_lite_64x64", "fx/weather/sand_storm_mp_dome_exterior", "impacts/small_snowhit", "misc/ui_flagbase_red",
        "smoke/airdrop_flare_mp_effect_now", "smoke/signal_smoke_airdrop", "vfx/_requests/chaos/vfx_chaos_prebonus_drop", "vfx/_requests/mp_alien_armory/spitter_ammo", "vfx/_requests/mp_alien_beacon/vfx_ball_lightning",
        "vfx/_requests/mp_alien_beacon/vfx_ball_lightning_tendrils", "vfx/_requests/mp_boneyard_ns/vfx_mp_boneyard_ns_horz_rocket", "vfx/_requests/mp_boneyard_ns/vfx_mp_boneyard_ns_rs_end", "vfx/_requests/mp_boneyard_ns/vfx_mp_boneyard_ns_vert_rocket", "vfx/_requests/mp_zulu/vfx_death_smoke_runner",
        "vfx/_requests/mp_zulu/vfx_squadmate_spawn_burst", "vfx/_requests/pred/vfx_fade_distortion", "vfx/_requests/pred/vfx_fade_distortion_chest", "vfx/_requests/pred/vfx_fade_distortion_long", "vfx/_requests/pred/vfx_pred_muzzle_flash",
        "vfx/_requests/pred/vfx_pred_self_dest", "vfx/ambient/animals/ants", "vfx/ambient/animals/brown_moths", "vfx/ambient/animals/vfx_bird", "vfx/ambient/animals/vfx_bird_flock_large_left",
        "vfx/ambient/animals/vfx_bird_flock_med", "vfx/ambient/animals/vfx_bird_flock_sparse_runner", "vfx/ambient/animals/vfx_birds_flock_large_15sec", "vfx/ambient/animals/vfx_blurred_insects_bidirectional_mp", "vfx/ambient/animals/vfx_chicken_feathers_float",
        "vfx/ambient/animals/vfx_circling_hawk", "vfx/ambient/animals/vfx_deer_hunt_insects", "vfx/ambient/animals/vfx_ehq_birds_flock_runner", "vfx/ambient/animals/vfx_ehq_birds_flyrunner", "vfx/ambient/animals/vfx_ehq_birds_rand",
        "vfx/ambient/animals/vfx_gnat_swarm", "vfx/ambient/animals/vfx_insect_volume_small", "vfx/ambient/animals/vfx_jungle_insects_norm", "vfx/ambient/animals/vfx_mp_gnat_swarm", "vfx/ambient/animals/vfx_mp_skeleton_butterflies_a",
        "vfx/ambient/animals/vfx_mp_skeleton_butterflies_b", "vfx/ambient/atmospheric/vfx_battle_smoke", "vfx/ambient/atmospheric/vfx_confetti_burst", "vfx/ambient/atmospheric/vfx_confetti_runner_amb", "vfx/ambient/atmospheric/vfx_dock_mist",
        "vfx/ambient/atmospheric/vfx_dock_mist_close", "vfx/ambient/atmospheric/vfx_drifting_dandelions_runner", "vfx/ambient/atmospheric/vfx_drifting_dust_small", "vfx/ambient/atmospheric/vfx_drifting_grass_runner", "vfx/ambient/atmospheric/vfx_dust_motes",
        "vfx/ambient/atmospheric/vfx_dust_particles_int", "vfx/ambient/atmospheric/vfx_falling_leaves_green", "vfx/ambient/atmospheric/vfx_falling_leaves_red", "vfx/ambient/atmospheric/vfx_fh_paper_blowing_cards", "vfx/ambient/atmospheric/vfx_fog_water_mp",
        "vfx/ambient/atmospheric/vfx_frag_mist_distant", "vfx/ambient/atmospheric/vfx_ground_smk_bright", "vfx/ambient/atmospheric/vfx_int_haze_mp_dart", "vfx/ambient/atmospheric/vfx_int_haze_mp_dart_pink", "vfx/ambient/atmospheric/vfx_int_haze_mp_snow",
        "vfx/ambient/atmospheric/vfx_int_haze_mp_snow_thick", "vfx/ambient/atmospheric/vfx_int_haze_sz", "vfx/ambient/atmospheric/vfx_int_haze_wk", "vfx/ambient/atmospheric/vfx_jungle_pollen_coverage_02", "vfx/ambient/atmospheric/vfx_jungle_pollen_coverage_dark",
        "vfx/ambient/atmospheric/vfx_jungle_waterfall_mist_pushing", "vfx/ambient/atmospheric/vfx_low_fog", "vfx/ambient/atmospheric/vfx_ls_leaves_falling", "vfx/ambient/atmospheric/vfx_mp_skeleton_stream_mist", "vfx/ambient/atmospheric/vfx_mparticlulate_fh",
        "vfx/ambient/atmospheric/vfx_particulates_thin", "vfx/ambient/atmospheric/vfx_sea_mist", "vfx/ambient/atmospheric/vfx_sov_assembly_haze_uv", "vfx/ambient/atmospheric/vfx_sov_hall_haze_uv1", "vfx/ambient/atmospheric/vfx_sov_hall_haze_uv_wet",
        "vfx/ambient/atmospheric/vfx_sov_int_haze_uv1", "vfx/ambient/atmospheric/vfx_sov_int_haze_uv2", "vfx/ambient/atmospheric/vfx_sunflare_dart", "vfx/ambient/atmospheric/vfx_sunflare_desert", "vfx/ambient/atmospheric/vfx_sunflare_frag",
        "vfx/ambient/atmospheric/vfx_sunflare_ls", "vfx/ambient/atmospheric/vfx_sunflare_midday_white", "vfx/ambient/atmospheric/vfx_sunflare_satfarm", "vfx/ambient/atmospheric/vfx_sunflare_small", "vfx/ambient/atmospheric/vfx_sunflare_sz",
        "vfx/ambient/atmospheric/vfx_sunflare_warhawk", "vfx/ambient/atmospheric/vfx_swirling_pedals_runner", "vfx/ambient/atmospheric/vfx_trash_runner", "vfx/ambient/atmospheric/vfx_trash_vortex_02", "vfx/ambient/atmospheric/vfx_waterfall_mist_far",
        "vfx/ambient/atmospheric/vfx_waterfall_top_mist_far", "vfx/ambient/dust/hanging_dust_indoor", "vfx/ambient/dust/hanging_dust_outdoor_mp", "vfx/ambient/dust/particulates/dust_motes_interior", "vfx/ambient/dust/particulates/vfx_dust_motes_and_cloud",
        "vfx/ambient/dust/vfx_dirt_trail_falling_thick_frag", "vfx/ambient/dust/vfx_dirt_trail_falling_thin", "vfx/ambient/dust/vfx_dust_crack_runner", "vfx/ambient/dust/vfx_dust_door", "vfx/ambient/dust/vfx_dust_indoor_frag",
        "vfx/ambient/dust/vfx_dust_wind_fast", "vfx/ambient/dust/vfx_dust_wind_slow", "vfx/ambient/dust/vfx_dust_wind_slow_far", "vfx/ambient/dust/vfx_falling_dust_and_rocks_runner", "vfx/ambient/dust/vfx_falling_rocks_runner",
        "vfx/ambient/dust/vfx_int_dust_spiral", "vfx/ambient/dust/vfx_mp_skeleton_gate_dust", "vfx/ambient/dust/vfx_trash_debris_kickup_runner", "vfx/ambient/fire/dripping/vfx_fire_falling_runner_pnt_2", "vfx/ambient/fire/dripping/vfx_fire_falling_runner_pnt_ng",
        "vfx/ambient/fire/electrical/vfx_fire_server_glass_sov", "vfx/ambient/fire/electrical/vfx_fire_server_sov", "vfx/ambient/fire/electrical/vfx_fire_server_sov_ngonly", "vfx/ambient/fire/embers/vfx_embers_directional", "vfx/ambient/fire/embers/vfx_embers_directional_sm",
        "vfx/ambient/fire/fuel/vfx_fire_car_large_mp", "vfx/ambient/fire/fuel/vfx_fire_car_large_mp_nolight", "vfx/ambient/fire/fuel/vfx_fire_car_large_mp_nostick", "vfx/ambient/fire/fuel/vfx_fire_furnace", "vfx/ambient/fire/vfx_building_fire_distant_mp",
        "vfx/ambient/fire/vfx_building_fire_distant_mp_ngonly", "vfx/ambient/fire/vfx_debris_fire", "vfx/ambient/fire/vfx_debris_fire_med_mp", "vfx/ambient/fire/vfx_debris_fire_mp", "vfx/ambient/fire/vfx_debris_fire_sm_mp",
        "vfx/ambient/fire/vfx_debris_fire_tiny_mp", "vfx/ambient/fire/vfx_fire_barrel_small_light", "vfx/ambient/fire/vfx_fire_barrel_small_nolight", "vfx/ambient/fire/vfx_fire_candle", "vfx/ambient/fire/vfx_fire_grounded_med_nxglight_mp",
        "vfx/ambient/fire/vfx_fire_grounded_xtralarge_nxglight_mp", "vfx/ambient/fire/vfx_fire_grounded_xtralarge_nxglight_mp_ng", "vfx/ambient/fire/vfx_fire_lrg_plume_mp", "vfx/ambient/fire/vfx_fire_lrg_plume_mp_ngonly", "vfx/ambient/fire/vfx_fire_playspace_mp",
        "vfx/ambient/fire/vfx_fire_playspace_mp_snd", "vfx/ambient/fire/vfx_fire_playspace_nosmoke_mp", "vfx/ambient/fire/vfx_fire_pyro_jet_run_fast", "vfx/ambient/fire/vfx_fire_pyro_jet_runner", "vfx/ambient/fire/vfx_fire_roof_burn",
        "vfx/ambient/fire/vfx_fire_small_nolight_mp", "vfx/ambient/fire/vfx_fire_soft_glow_01a", "vfx/ambient/fire/vfx_fire_soft_glow_01b", "vfx/ambient/fire/vfx_fire_wall_fast", "vfx/ambient/fire/vfx_firelight_soft_glow_lg",
        "vfx/ambient/fire/vfx_firelp_small_am", "vfx/ambient/fire/vfx_firelp_small_pm_25sec", "vfx/ambient/fire/vfx_fireplace", "vfx/ambient/fire/vfx_tanker_embers", "vfx/ambient/fire/vfx_tanker_embers_by",
        "vfx/ambient/fire/vfx_torch_fire", "vfx/ambient/fire/vfx_torch_fire_mp", "vfx/ambient/fire/vfx_window_fire", "vfx/ambient/fire/wall/vfx_fire_crawling", "vfx/ambient/fire/wall/vfx_fire_ground_sov",
        "vfx/ambient/fire/wall/vfx_fire_wall_lg_mp", "vfx/ambient/fire/wall/vfx_fire_wall_lg_mp_ngo", "vfx/ambient/fire/wall/vfx_fire_wall_lg_nofog_ae_fade_noglow", "vfx/ambient/fire/wall/vfx_fire_wall_lg_nofog_ae_fade_ornt", "vfx/ambient/fire/wall/vfx_fire_wall_medium_mp",
        "vfx/ambient/fire/wood/vfx_tree_fire_stump", "vfx/ambient/lights/amber_light_45_beacon_nolight_beam_rot", "vfx/ambient/lights/amber_nolight_glow_bright", "vfx/ambient/lights/flashlight_spotlight_mp", "vfx/ambient/lights/rect_glow_120",
        "vfx/ambient/lights/rect_glow_120_flicker", "vfx/ambient/lights/rect_glow_120_godray_box", "vfx/ambient/lights/rect_glow_120_godray_box_long", "vfx/ambient/lights/rect_glow_120_orange", "vfx/ambient/lights/red_light_30_nolight_1s",
        "vfx/ambient/lights/smoky_fluorescent_light_fit_fh_ug", "vfx/ambient/lights/smoky_fluorescent_light_fit_frag_ug", "vfx/ambient/lights/smoky_fluorescent_light_fit_warhawk", "vfx/ambient/lights/vfx_bulb_prismatic_mp_snow", "vfx/ambient/lights/vfx_bulb_prismatic_mp_snow_flare",
        "vfx/ambient/lights/vfx_bulb_prismatic_mp_strike_flare", "vfx/ambient/lights/vfx_bulb_single", "vfx/ambient/lights/vfx_devilray_sz", "vfx/ambient/lights/vfx_flare_small_red_sov", "vfx/ambient/lights/vfx_flare_white_soft",
        "vfx/ambient/lights/vfx_flare_white_soft_light", "vfx/ambient/lights/vfx_floodlight_flare_med", "vfx/ambient/lights/vfx_floodlight_flare_med_flare", "vfx/ambient/lights/vfx_floodlight_flare_small", "vfx/ambient/lights/vfx_glow_amber_light_100_blinker_nolight"
    ];
}

maxix_get_fx_catalog_part_2()
{
    return [
        "vfx/ambient/lights/vfx_glow_ceil_light_sov", "vfx/ambient/lights/vfx_glow_green_light_30_nolight", "vfx/ambient/lights/vfx_glow_green_light_8_blink_nolight", "vfx/ambient/lights/vfx_glow_red_light_100_nolight", "vfx/ambient/lights/vfx_glow_red_light_8_nolight",
        "vfx/ambient/lights/vfx_glow_red_light_blink_frag", "vfx/ambient/lights/vfx_glow_red_light_frag", "vfx/ambient/lights/vfx_godray_dart", "vfx/ambient/lights/vfx_godray_dart_anim_solid_a", "vfx/ambient/lights/vfx_godray_dart_anim_solid_b",
        "vfx/ambient/lights/vfx_godray_fh", "vfx/ambient/lights/vfx_godray_fluolight_fh", "vfx/ambient/lights/vfx_godray_frag_anim", "vfx/ambient/lights/vfx_godray_frag_anim_solid", "vfx/ambient/lights/vfx_godray_frag_anim_solid_long",
        "vfx/ambient/lights/vfx_godray_frag_anim_solid_ori", "vfx/ambient/lights/vfx_godray_frag_anim_streak", "vfx/ambient/lights/vfx_godray_frag_anim_streak2", "vfx/ambient/lights/vfx_godray_frag_anim_window", "vfx/ambient/lights/vfx_godray_frag_window_streak",
        "vfx/ambient/lights/vfx_godray_huge", "vfx/ambient/lights/vfx_godray_lg_fh", "vfx/ambient/lights/vfx_godray_lg_sz", "vfx/ambient/lights/vfx_godray_lg_sz_after", "vfx/ambient/lights/vfx_godray_short_animated",
        "vfx/ambient/lights/vfx_godray_sm_fh", "vfx/ambient/lights/vfx_godray_sz", "vfx/ambient/lights/vfx_godray_sz_sm", "vfx/ambient/lights/vfx_godray_sz_sm_after", "vfx/ambient/lights/vfx_godray_sz_xlg",
        "vfx/ambient/lights/vfx_godray_uw_small_01", "vfx/ambient/lights/vfx_godray_wk_sm", "vfx/ambient/lights/vfx_godray_zebra", "vfx/ambient/lights/vfx_green_blinking_light_sm", "vfx/ambient/lights/vfx_light_beam_outdoor_lg_mp_snow",
        "vfx/ambient/lights/vfx_light_beam_outdoor_mp_snow", "vfx/ambient/lights/vfx_light_beam_outdoor_sm_mp_snow", "vfx/ambient/lights/vfx_light_beam_warhawk_01", "vfx/ambient/lights/vfx_light_beam_warhawk_02", "vfx/ambient/lights/vfx_light_beam_window_mp_fh",
        "vfx/ambient/lights/vfx_light_beam_window_mp_snow", "vfx/ambient/lights/vfx_light_beam_window_mp_snow2", "vfx/ambient/lights/vfx_light_blink_distance_red", "vfx/ambient/lights/vfx_microwave_red_blinker", "vfx/ambient/lights/vfx_pot_light_atmosphere",
        "vfx/ambient/lights/vfx_projector_noise_add_rgb", "vfx/ambient/lights/vfx_red_blinking_light_sm", "vfx/ambient/lights/vfx_showcase_light_cone_blue", "vfx/ambient/lights/vfx_showcase_light_cone_red", "vfx/ambient/lights/vfx_showcase_light_cone_white",
        "vfx/ambient/lights/vfx_showcase_light_cone_white_sml", "vfx/ambient/lights/vfx_smoky_flourescent_sov", "vfx/ambient/lights/vfx_spotlight_nolight_blue", "vfx/ambient/lights/vfx_spotlight_nostar_blue", "vfx/ambient/lights/vfx_turretbox_light_blue",
        "vfx/ambient/lights/vfx_turretbox_light_red", "vfx/ambient/lights/vfx_white_blinking_light_sm", "vfx/ambient/misc/gust_debris_pieces", "vfx/ambient/misc/heat_vent_mp_snow", "vfx/ambient/misc/vfx_hologram_sov",
        "vfx/ambient/misc/vfx_lantern", "vfx/ambient/misc/vfx_mp_debris_ceiling_fall_concrete", "vfx/ambient/misc/vfx_mp_debris_ceiling_fall_concrete_sm", "vfx/ambient/misc/vfx_mp_debris_ceiling_fall_debris01", "vfx/ambient/misc/vfx_mp_debris_ceiling_fall_glass",
        "vfx/ambient/misc/vfx_mp_debris_ceiling_fall_panels", "vfx/ambient/misc/vfx_mp_debris_ceiling_fall_trim", "vfx/ambient/misc/vfx_security_monitor_large", "vfx/ambient/misc/vfx_security_monitors", "vfx/ambient/misc/vfx_spiral_trash",
        "vfx/ambient/misc/vfx_trash_frag", "vfx/ambient/props/vfx_handflare_blue", "vfx/ambient/props/vfx_handflare_green", "vfx/ambient/props/vfx_handflare_ls", "vfx/ambient/props/vfx_tv_flashing",
        "vfx/ambient/props/vfx_tv_flashing_warhawk", "vfx/ambient/sand/sand_blowing_motes", "vfx/ambient/sand/sand_spiral_updraft_runner", "vfx/ambient/sand/vfx_amb_sand", "vfx/ambient/sand/vfx_sand_cliff_edge_fast",
        "vfx/ambient/sand/vfx_sand_cloud_lg", "vfx/ambient/skybox/vfx_perif_smk_plume_huge_forestfire", "vfx/ambient/skybox/vfx_perif_smk_war_vista", "vfx/ambient/smoke/vfx_ceiling_smk_white", "vfx/ambient/smoke/vfx_chimney_small",
        "vfx/ambient/smoke/vfx_cigarette_lit", "vfx/ambient/smoke/vfx_ground_smoke_slow", "vfx/ambient/smoke/vfx_halon_canister", "vfx/ambient/smoke/vfx_halon_gas", "vfx/ambient/smoke/vfx_halon_gas_playspace",
        "vfx/ambient/smoke/vfx_halon_gas_screen", "vfx/ambient/smoke/vfx_mp_skeleton_chimney_smoke", "vfx/ambient/smoke/vfx_mp_skeleton_crater_smk", "vfx/ambient/smoke/vfx_mp_skeleton_satellite_smk", "vfx/ambient/smoke/vfx_mp_skeleton_trench_smk",
        "vfx/ambient/smoke/vfx_playspace_smk_aftermath_ng", "vfx/ambient/smoke/vfx_poison_gas_jet", "vfx/ambient/smoke/vfx_poison_gas_mp", "vfx/ambient/smoke/vfx_poison_gas_mp_02", "vfx/ambient/smoke/vfx_smk_black_roof_burn",
        "vfx/ambient/smoke/vfx_smk_blg_dmg_sm_nofire", "vfx/ambient/smoke/vfx_smk_blg_dmg_sm_nofire_wind", "vfx/ambient/smoke/vfx_smk_ceiling_mp", "vfx/ambient/smoke/vfx_smk_ceiling_mp_ngo", "vfx/ambient/smoke/vfx_smk_f15_booster_prelaunch",
        "vfx/ambient/smoke/vfx_smk_glassplume_side_sov", "vfx/ambient/smoke/vfx_smk_glassplume_sov", "vfx/ambient/smoke/vfx_smk_glassplume_sov_short", "vfx/ambient/smoke/vfx_smk_hanging_lrg", "vfx/ambient/smoke/vfx_smk_hanging_sml",
        "vfx/ambient/smoke/vfx_smk_puffy_white_01", "vfx/ambient/smoke/vfx_smk_stack_vista", "vfx/ambient/smoke/vfx_smk_stack_white", "vfx/ambient/smoke/vfx_smoke_dark_int", "vfx/ambient/sparks/electrical_sparks_20_flir_nooffset_cgo",
        "vfx/ambient/sparks/electrical_sparks_loop", "vfx/ambient/sparks/mp_ca_red_river_pinata", "vfx/ambient/sparks/mp_ca_red_river_pinata_boom", "vfx/ambient/sparks/mp_ca_red_river_pinata_boom_lg", "vfx/ambient/sparks/vfx_embers_oriented_small_02",
        "vfx/ambient/sparks/vfx_mechanical_sparks_runner", "vfx/ambient/sparks/vfx_mechanical_sparks_runner_sm", "vfx/ambient/sparks/vfx_mp_electrical_sparks_runner", "vfx/ambient/sparks/vfx_sparks_burst_mp_fh_runner", "vfx/ambient/sparks/vfx_sparks_door_ch",
        "vfx/ambient/sparks/vfx_sparks_door_sov", "vfx/ambient/sparks/vfx_sparks_server_sov", "vfx/ambient/sparks/vfx_sparks_sign", "vfx/ambient/sparks/vfx_sparks_tank_sov", "vfx/ambient/steam/vfx_frosty_steam",
        "vfx/ambient/steam/vfx_steam_ambient_hall", "vfx/ambient/steam/vfx_steam_escape", "vfx/ambient/steam/vfx_steam_fast", "vfx/ambient/steam/vfx_steam_fast_dark", "vfx/ambient/steam/vfx_steam_jet_pipes_runner",
        "vfx/ambient/steam/vfx_steam_jet_sml_1sec", "vfx/ambient/steam/vfx_steam_jet_sml_x4_1sec", "vfx/ambient/steam/vfx_steam_small_up", "vfx/ambient/steam/vfx_steam_vent_sov", "vfx/ambient/steam/vfx_steam_wispy_frag",
        "vfx/ambient/steam/vfx_steam_wispy_nitro", "vfx/ambient/trees/leaf_green_strong_wind_blue", "vfx/ambient/water/drip_5x5_mp", "vfx/ambient/water/fire_hydrant_spray_10_runner", "vfx/ambient/water/vfx_cliff_water_splashes",
        "vfx/ambient/water/vfx_drip_onwtr_cheap", "vfx/ambient/water/vfx_drips_repeat", "vfx/ambient/water/vfx_mp_skeleton_water_current", "vfx/ambient/water/vfx_pipe_drip", "vfx/ambient/water/vfx_pipe_pour",
        "vfx/ambient/water/vfx_pipe_pour_arched", "vfx/ambient/water/vfx_pipe_pour_med", "vfx/ambient/water/vfx_pipe_pour_med_splash", "vfx/ambient/water/vfx_pipe_pour_splash", "vfx/ambient/water/vfx_pour_splash_on_water_loop",
        "vfx/ambient/water/vfx_small_stream_water_splash", "vfx/ambient/water/vfx_small_stream_waterfall", "vfx/ambient/water/vfx_sprinkler_system_frag", "vfx/ambient/water/vfx_water_bokeh_scrn", "vfx/ambient/water/vfx_water_caustics",
        "vfx/ambient/water/vfx_water_debris_collect", "vfx/ambient/water/vfx_water_mist_narrow", "vfx/ambient/water/vfx_water_motes_collect", "vfx/ambient/water/vfx_water_motes_corner_left", "vfx/ambient/water/vfx_water_motes_corner_right",
        "vfx/ambient/water/vfx_water_motes_spiral", "vfx/ambient/water/vfx_water_motes_stationary", "vfx/ambient/water/vfx_water_motes_straight", "vfx/ambient/water/vfx_water_splash_dirty", "vfx/ambient/water/vfx_water_splash_dirty_row",
        "vfx/ambient/water/vfx_water_splash_fall", "vfx/ambient/water/vfx_water_spout_splashes", "vfx/ambient/water/vfx_water_surface_turb_dirty", "vfx/ambient/water/vfx_water_surface_turb_dirty_converge", "vfx/ambient/water/vfx_water_surface_turb_dirty_swirl_l",
        "vfx/ambient/water/vfx_water_surface_turb_dirty_swirl_r", "vfx/ambient/water/vfx_water_surface_turb_oriented", "vfx/ambient/water/vfx_water_surface_turb_sm", "vfx/ambient/water/vfx_wf_fallwater_tall", "vfx/ambient/weather/clouds/mountain_clouds_thick_02",
        "vfx/ambient/weather/lightning/vfx_ling_strk_runner", "vfx/ambient/weather/mist/vfx_blowing_windy", "vfx/ambient/weather/rain/vfx_distant_ground_fog", "vfx/ambient/weather/rain/vfx_distant_lightning", "vfx/ambient/weather/rain/vfx_distant_rain_cascade",
        "vfx/ambient/weather/sand/vfx_sand_ceiling_impact_fall", "vfx/ambient/weather/sand/vfx_sand_ceiling_stream", "vfx/ambient/weather/sand/vfx_sand_large_gust_runner", "vfx/ambient/weather/sand/vfx_sand_spiral_runner", "vfx/ambient/weather/sand/vfx_sand_trail_falling_thin",
        "vfx/ambient/weather/sand/vfx_sand_trash_spiral_runner_mp", "vfx/ambient/weather/snow/snow_spiral_updraft_runner", "vfx/ambient/weather/snow/vfx_snow_chopper_spiral", "vfx/ambient/weather/snow/vfx_snow_trail_falling_thin", "vfx/apex/nv_dog_a",
        "vfx/apex/nv_wolf_b", "vfx/apex/nv_wolf_c", "vfx/gameplay/alien/vfx_alien_arm_gun_fire_cloud", "vfx/gameplay/alien/vfx_alien_arm_gun_gas", "vfx/gameplay/alien/vfx_alien_arm_gun_li_cloud",
        "vfx/gameplay/alien/vfx_alien_arm_gun_sp_gas", "vfx/gameplay/alien/vfx_alien_chopper_escape_ring", "vfx/gameplay/alien/vfx_alien_cskill_wspecial_01", "vfx/gameplay/alien/vfx_alien_drill_laser", "vfx/gameplay/alien/vfx_alien_drill_laser_contact",
        "vfx/gameplay/alien/vfx_alien_easter_egg_hit", "vfx/gameplay/alien/vfx_alien_gas_fire", "vfx/gameplay/alien/vfx_alien_lightning_bolt_02", "vfx/gameplay/alien/vfx_alien_lightning_impact_debris_01", "vfx/gameplay/alien/vfx_alien_minion_glow_trail_noloop",
        "vfx/gameplay/alien/vfx_alien_minion_preexplosion", "vfx/gameplay/alien/vfx_alien_mortar_explosion", "vfx/gameplay/alien/vfx_alien_pipebomb_exp_01", "vfx/gameplay/alien/vfx_alien_propane_tank_exp_cheaper", "vfx/gameplay/alien/vfx_alien_propane_tank_exp_cheapest",
        "vfx/gameplay/alien/vfx_alien_propane_tank_explosion", "vfx/gameplay/alien/vfx_alien_spotlight_heli_model", "vfx/gameplay/alien/vfx_alien_stun_ammo_attack", "vfx/gameplay/alien/vfx_alien_tesla_attack", "vfx/gameplay/alien/vfx_alien_tesla_connect",
        "vfx/gameplay/alien/vfx_alien_tesla_connect_100", "vfx/gameplay/alien/vfx_alien_tesla_connect_150", "vfx/gameplay/alien/vfx_alien_tesla_connect_200", "vfx/gameplay/alien/vfx_alien_tesla_connect_250", "vfx/gameplay/alien/vfx_alien_tesla_connect_50",
        "vfx/gameplay/alien/vfx_alien_tesla_death", "vfx/gameplay/alien/vfx_alien_tesla_idle", "vfx/gameplay/alien/vfx_alien_tesla_idle2", "vfx/gameplay/alien/vfx_alien_tesla_idle3", "vfx/gameplay/alien/vfx_alien_tesla_shock",
        "vfx/gameplay/alien/vfx_alien_trap_fire", "vfx/gameplay/explosions/vehicle/aas_mp/vfx_x_mpaas_primary", "vfx/gameplay/explosions/vehicle/apch_mp/vfx_x_mpapc_primary", "vfx/gameplay/explosions/vehicle/ball/vfx_exp_ball_drone", "vfx/gameplay/explosions/vehicle/hind_mp/vfx_x_mphnd_primary",
        "vfx/gameplay/explosions/vehicle/vang/vfx_exp_vanguard", "vfx/gameplay/explosions/weap/gre/vfx_exp_gre_dirt_cg", "vfx/gameplay/explosions/weap/rpg/vfx_exp_rpg_wood", "vfx/gameplay/impacts/flesh/vfx_flesh_hit_body_fatal_hatchet", "vfx/gameplay/mp/core/vfx_marker_base_cyan",
        "vfx/gameplay/mp/core/vfx_marker_base_grey", "vfx/gameplay/mp/core/vfx_marker_base_orange", "vfx/gameplay/mp/core/vfx_marker_gryphon_orange", "vfx/gameplay/mp/core/vfx_teleport_player", "vfx/gameplay/mp/equipment/vfx_alien_dome_ns_gun_gas",
        "vfx/gameplay/mp/equipment/vfx_breach_metal_02", "vfx/gameplay/mp/equipment/vfx_emp_grenade", "vfx/gameplay/mp/equipment/vfx_flashbang", "vfx/gameplay/mp/equipment/vfx_motionsensor_exp", "vfx/gameplay/mp/events/vfx_mp_battery3_glowing_eyes",
        "vfx/gameplay/mp/events/vfx_mp_battery3_pred_kill", "vfx/gameplay/mp/killstreaks/odin/odin_parallax_clouds", "vfx/gameplay/mp/killstreaks/odin/vfx_marker_odin_cyan", "vfx/gameplay/mp/killstreaks/vfx_3d_world_ping", "vfx/gameplay/mp/killstreaks/vfx_acraft_light_red_blink",
        "vfx/gameplay/mp/killstreaks/vfx_acraft_light_white_blink", "vfx/gameplay/mp/killstreaks/vfx_acraft_light_wingtip_green", "vfx/gameplay/mp/killstreaks/vfx_acraft_light_wingtip_red", "vfx/gameplay/mp/killstreaks/vfx_air_superiority_afterburner", "vfx/gameplay/mp/killstreaks/vfx_aircraft_contrail",
        "vfx/gameplay/mp/killstreaks/vfx_airdrop_crate_dust_kickup", "vfx/gameplay/mp/killstreaks/vfx_ballistic_vest_death", "vfx/gameplay/mp/killstreaks/vfx_detonator_blink_cyan", "vfx/gameplay/mp/killstreaks/vfx_detonator_blink_orange", "vfx/gameplay/mp/killstreaks/vfx_helo_damage",
        "vfx/gameplay/mp/killstreaks/vfx_ims_explosion", "vfx/gameplay/mp/killstreaks/vfx_ims_sparks", "vfx/gameplay/mp/killstreaks/vfx_light_detonator_blink", "vfx/gameplay/mp/killstreaks/vfx_sentry_gun_explosion", "vfx/gameplay/mp/killstreaks/vfx_sg_damage_blacksmoke",
        "vfx/gameplay/mp/killstreaks/vfx_sg_overheat_smoke", "vfx/gameplay/screen_effects/scrnfx_water_bokeh_dots_cam_16", "vfx/gameplay/screen_effects/vfx_blood_hit_left", "vfx/gameplay/screen_effects/vfx_blood_hit_right", "vfx/gameplay/screen_effects/vfx_melee_blood_spray",
        "vfx/gameplay/screen_effects/vfx_scrnfx_heat_extreme_sml", "vfx/gameplay/screen_effects/vfx_scrnfx_heat_haze_5", "vfx/gameplay/screen_effects/vfx_scrnfx_odin_fisheye", "vfx/gameplay/screen_effects/vfx_scrnfx_spirit_vision", "vfx/gameplay/screen_effects/vfx_scrnfx_spirit_vision_split",
        "vfx/gameplay/screen_effects/vfx_scrnfx_tocam_slidedust_m", "vfx/gameplay/screen_effects/vfx_scrnfx_tocam_waterdrops_mp", "vfx/gameplay/screen_effects/vfx_scrnfx_tocam_waterdrops_xs", "vfx/moments/alien/alien_hypno_trap_ambient", "vfx/moments/alien/alien_hypno_trap_triggered",
        "vfx/moments/alien/fence_lightning_ambient", "vfx/moments/alien/fence_lightning_shock", "vfx/moments/alien/fence_lightning_turn_on", "vfx/moments/alien/player_nuke_flash_alien_last", "vfx/moments/fahrenheit/rain_drizzle",
        "vfx/moments/fahrenheit/vfx_glowstick", "vfx/moments/fahrenheit/vfx_storm_clouds", "vfx/moments/flood/flood_db_foam_allie_ch_fast_cheap", "vfx/moments/flood/flood_db_foam_allie_vertical_splash_lrg", "vfx/moments/flood/flood_db_foam_allie_vertical_splash_sml",
        "vfx/moments/homecoming/vfx_antiair_tracer_flak_runner", "vfx/moments/homecoming/vfx_exp_dirt", "vfx/moments/jungle_ghost/vfx_jg_wfall_dripping", "vfx/moments/jungle_ghost/vfx_jungle_grass_mist_slow", "vfx/moments/mp_battery3/vfx_atmos_drift_indoor",
        "vfx/moments/mp_battery3/vfx_atmos_drift_indoor_static", "vfx/moments/mp_battery3/vfx_butterflies_ruins", "vfx/moments/mp_battery3/vfx_candle_ruins", "vfx/moments/mp_battery3/vfx_candle_ruins_flicker", "vfx/moments/mp_battery3/vfx_embers_blowing_soft",
        "vfx/moments/mp_battery3/vfx_ground_impact_large", "vfx/moments/mp_battery3/vfx_ground_impact_medium", "vfx/moments/mp_battery3/vfx_ground_mist_mp_battery", "vfx/moments/mp_battery3/vfx_jungle_waterfall_microrain", "vfx/moments/mp_battery3/vfx_jungle_waterfall_mist_pushing",
        "vfx/moments/mp_battery3/vfx_leaf_fall_gentle", "vfx/moments/mp_battery3/vfx_pipe_drip_ruins", "vfx/moments/mp_battery3/vfx_smoketrail_meteor_large", "vfx/moments/mp_battery3/vfx_smoketrail_meteor_med", "vfx/moments/mp_battery3/vfx_templehit_impact",
        "vfx/moments/mp_battery3/vfx_volcanic_eruption", "vfx/moments/mp_battery3/vfx_volcanoe_eruption", "vfx/moments/mp_battery3/vfx_waterfall_fallingwater_sm_lng", "vfx/moments/mp_battery3/vfx_waterfall_fallingwater_smooth", "vfx/moments/mp_battery3/vfx_waterfall_splash_small",
        "vfx/moments/mp_boneyard_ns/vfx_debris_impact_lrg", "vfx/moments/mp_boneyard_ns/vfx_debris_impact_med", "vfx/moments/mp_boneyard_ns/vfx_debris_trail_xlarge", "vfx/moments/mp_boneyard_ns/vfx_digital_timer_stopped", "vfx/moments/mp_boneyard_ns/vfx_exp_rocket_shuttle_aerial",
        "vfx/moments/mp_boneyard_ns/vfx_horz_fire_amber_light", "vfx/moments/mp_boneyard_ns/vfx_horz_fire_red_light", "vfx/moments/mp_boneyard_ns/vfx_horz_smk_linger", "vfx/moments/mp_boneyard_ns/vfx_launch_warning_lights", "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_ns_bhit_small",
        "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_ns_building_hit", "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_ns_horz_post", "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_ns_horz_pre", "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_ns_rs_linger", "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_ns_vert_post",
        "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_ns_vert_pre", "vfx/moments/mp_boneyard_ns/vfx_mp_boneyard_rocket_spot", "vfx/moments/mp_boneyard_ns/vfx_rocket_smoke_geotrail_xlarge", "vfx/moments/mp_boneyard_ns/vfx_rog_byard_hit_runner", "vfx/moments/mp_boneyard_ns/vfx_rog_perif_byard_1_runner",
        "vfx/moments/mp_boneyard_ns/vfx_vert_fire_lights_blue", "vfx/moments/mp_boneyard_ns/vfx_vert_fire_lights_red", "vfx/moments/mp_ca_behemoth/behemoth_sun_flare", "vfx/moments/mp_ca_behemoth/conveyor_dirt", "vfx/moments/mp_ca_behemoth/conveyor_dirt_cascade",
        "vfx/moments/mp_ca_behemoth/conveyor_hallway", "vfx/moments/mp_ca_behemoth/conveyor_hallway_pebbles", "vfx/moments/mp_ca_behemoth/dusty_air", "vfx/moments/mp_ca_behemoth/dusty_godrays", "vfx/moments/mp_ca_behemoth/falling_dust_constant",
        "vfx/moments/mp_ca_behemoth/falling_dust_runner", "vfx/moments/mp_ca_behemoth/grinder_rocks", "vfx/moments/mp_ca_behemoth/ground_dust_edges", "vfx/moments/mp_ca_behemoth/ground_dust_flat", "vfx/moments/mp_ca_behemoth/light_box_01",
        "vfx/moments/mp_ca_behemoth/light_box_cone_long", "vfx/moments/mp_ca_behemoth/light_cone_01", "vfx/moments/mp_ca_behemoth/light_cone_02", "vfx/moments/mp_ca_behemoth/light_cone_03", "vfx/moments/mp_ca_behemoth/light_cone_04",
        "vfx/moments/mp_ca_behemoth/light_cone_05", "vfx/moments/mp_ca_behemoth/light_cone_06", "vfx/moments/mp_ca_behemoth/light_cone_07", "vfx/moments/mp_ca_behemoth/light_cone_08", "vfx/moments/mp_ca_behemoth/machine_fan",
        "vfx/moments/mp_ca_behemoth/meter_01", "vfx/moments/mp_ca_behemoth/meter_04", "vfx/moments/mp_ca_behemoth/meter_05", "vfx/moments/mp_ca_behemoth/monitors_01", "vfx/moments/mp_ca_behemoth/monitors_02",
        "vfx/moments/mp_ca_behemoth/monitors_03", "vfx/moments/mp_ca_behemoth/monitors_04", "vfx/moments/mp_ca_behemoth/motes_outdoors", "vfx/moments/mp_ca_behemoth/pebbles_hopping", "vfx/moments/mp_ca_behemoth/pipe_seam_steam",
        "vfx/moments/mp_ca_behemoth/pipe_steam_loop", "vfx/moments/mp_ca_behemoth/scrnfx_dirt", "vfx/moments/mp_ca_behemoth/wheel_dirt_buckets", "vfx/moments/mp_ca_behemoth/wheel_dirt_cascade", "vfx/moments/mp_ca_behemoth/wheel_dirt_cascade_large",
        "vfx/moments/mp_ca_behemoth/wheel_dirt_cascade_sm", "vfx/moments/mp_ca_behemoth/wheel_dirt_cloud", "vfx/moments/mp_ca_behemoth/wheel_dirt_cloud_lrg", "vfx/moments/mp_ca_behemoth/wheel_dirt_flow", "vfx/moments/mp_ca_behemoth/wheel_rocks",
        "vfx/moments/mp_ca_impact/vfx_a10_missile_fire", "vfx/moments/mp_ca_impact/vfx_add_fake", "vfx/moments/mp_ca_impact/vfx_add_fake_blue", "vfx/moments/mp_ca_impact/vfx_add_fake_close", "vfx/moments/mp_ca_impact/vfx_add_fake_lg",
        "vfx/moments/mp_ca_impact/vfx_ash", "vfx/moments/mp_ca_impact/vfx_bird_perch", "vfx/moments/mp_ca_impact/vfx_bird_perch_sm", "vfx/moments/mp_ca_impact/vfx_com_pan_copper", "vfx/moments/mp_ca_impact/vfx_com_pan_metal",
        "vfx/moments/mp_ca_impact/vfx_drip_splash_lg", "vfx/moments/mp_ca_impact/vfx_falling_debris_parent", "vfx/moments/mp_ca_impact/vfx_falling_debris_sm_parent", "vfx/moments/mp_ca_impact/vfx_falling_dust_sm_parent", "vfx/moments/mp_ca_impact/vfx_falling_rubble_parent"
    ];
}

maxix_get_fx_catalog_part_3()
{
    return [
        "vfx/moments/mp_ca_impact/vfx_fire_distance", "vfx/moments/mp_ca_impact/vfx_fire_extinguisher", "vfx/moments/mp_ca_impact/vfx_fire_large", "vfx/moments/mp_ca_impact/vfx_fire_large_alt", "vfx/moments/mp_ca_impact/vfx_fire_med",
        "vfx/moments/mp_ca_impact/vfx_fire_med_alt", "vfx/moments/mp_ca_impact/vfx_fire_sm", "vfx/moments/mp_ca_impact/vfx_fire_sm_alt", "vfx/moments/mp_ca_impact/vfx_flare_sm_soft", "vfx/moments/mp_ca_impact/vfx_fluorescent_glow",
        "vfx/moments/mp_ca_impact/vfx_glow_sm_sharp", "vfx/moments/mp_ca_impact/vfx_glow_sm_soft", "vfx/moments/mp_ca_impact/vfx_glow_white", "vfx/moments/mp_ca_impact/vfx_ground_dust_impact", "vfx/moments/mp_ca_impact/vfx_ground_dust_impact_lg",
        "vfx/moments/mp_ca_impact/vfx_ground_splash", "vfx/moments/mp_ca_impact/vfx_ground_splash_dir", "vfx/moments/mp_ca_impact/vfx_ground_splash_edge", "vfx/moments/mp_ca_impact/vfx_ground_splash_lg", "vfx/moments/mp_ca_impact/vfx_heli_mod_parent",
        "vfx/moments/mp_ca_impact/vfx_impact_breach_wood", "vfx/moments/mp_ca_impact/vfx_motes_cloud", "vfx/moments/mp_ca_impact/vfx_mp_ca_impact_life_preserv", "vfx/moments/mp_ca_impact/vfx_pipe_leak", "vfx/moments/mp_ca_impact/vfx_pipe_leak_tall",
        "vfx/moments/mp_ca_impact/vfx_roaches", "vfx/moments/mp_ca_impact/vfx_smoke_med", "vfx/moments/mp_ca_impact/vfx_smoke_plumes", "vfx/moments/mp_ca_impact/vfx_splash_up_parent", "vfx/moments/mp_ca_impact/vfx_splash_up_sm_parent",
        "vfx/moments/mp_ca_impact/vfx_steam_erratic", "vfx/moments/mp_ca_impact/vfx_steam_falling", "vfx/moments/mp_ca_impact/vfx_steam_falling_ext", "vfx/moments/mp_ca_impact/vfx_steam_rising", "vfx/moments/mp_ca_impact/vfx_wall_of_fire",
        "vfx/moments/mp_ca_impact/vfx_wall_splash", "vfx/moments/mp_ca_impact/vfx_water_drips", "vfx/moments/mp_ca_impact/vfx_water_thick", "vfx/moments/mp_ca_impact/vfx_water_thin", "vfx/moments/mp_ca_impact/vfx_watertank_bullet_hit",
        "vfx/moments/mp_ca_impact/vfx_wire_box_sparks", "vfx/moments/mp_ca_impact/vfx_wire_box_sparks_parent", "vfx/moments/mp_ca_rumble/vfx_1_groundmist_base", "vfx/moments/mp_ca_rumble/vfx_1_leafs_burst", "vfx/moments/mp_ca_rumble/vfx_awning_drip",
        "vfx/moments/mp_ca_rumble/vfx_battleship_firing_timing", "vfx/moments/mp_ca_rumble/vfx_battlesmoke", "vfx/moments/mp_ca_rumble/vfx_big_fountain_splash", "vfx/moments/mp_ca_rumble/vfx_big_fountain_splash_loop", "vfx/moments/mp_ca_rumble/vfx_big_tank_fish_school",
        "vfx/moments/mp_ca_rumble/vfx_bubble_stream", "vfx/moments/mp_ca_rumble/vfx_fish_school", "vfx/moments/mp_ca_rumble/vfx_fishtank_particulates", "vfx/moments/mp_ca_rumble/vfx_fountain_splash_loop", "vfx/moments/mp_ca_rumble/vfx_glass_ground_splash",
        "vfx/moments/mp_ca_rumble/vfx_glass_shatter_splash", "vfx/moments/mp_ca_rumble/vfx_ground_steam", "vfx/moments/mp_ca_rumble/vfx_heli_missile_launch", "vfx/moments/mp_ca_rumble/vfx_heli_timing", "vfx/moments/mp_ca_rumble/vfx_impact_water_close_timing",
        "vfx/moments/mp_ca_rumble/vfx_impact_water_timing", "vfx/moments/mp_ca_rumble/vfx_insects_dense", "vfx/moments/mp_ca_rumble/vfx_jet_flyby_timing", "vfx/moments/mp_ca_rumble/vfx_lightpost2_cone", "vfx/moments/mp_ca_rumble/vfx_lightpost3_cone",
        "vfx/moments/mp_ca_rumble/vfx_lightpost4_cone", "vfx/moments/mp_ca_rumble/vfx_lightpost5_cone", "vfx/moments/mp_ca_rumble/vfx_lightpost6_cone", "vfx/moments/mp_ca_rumble/vfx_lightpost_atmosphere", "vfx/moments/mp_ca_rumble/vfx_lightpost_bugs",
        "vfx/moments/mp_ca_rumble/vfx_lightpost_cone", "vfx/moments/mp_ca_rumble/vfx_lightpost_flare", "vfx/moments/mp_ca_rumble/vfx_micro_particulates_01", "vfx/moments/mp_ca_rumble/vfx_missile_boat", "vfx/moments/mp_ca_rumble/vfx_mist_02",
        "vfx/moments/mp_ca_rumble/vfx_mist_cloud", "vfx/moments/mp_ca_rumble/vfx_mist_kickup_timing", "vfx/moments/mp_ca_rumble/vfx_mp_ca_rumble_orca_death", "vfx/moments/mp_ca_rumble/vfx_mp_ca_rumble_orca_hit", "vfx/moments/mp_ca_rumble/vfx_mp_ca_rumble_shark_death",
        "vfx/moments/mp_ca_rumble/vfx_mp_ca_rumble_shark_hit", "vfx/moments/mp_ca_rumble/vfx_mp_ca_rumble_sun_flare", "vfx/moments/mp_ca_rumble/vfx_ocean_splash", "vfx/moments/mp_ca_rumble/vfx_pot_lights_aquarium", "vfx/moments/mp_ca_rumble/vfx_pot_lights_blue",
        "vfx/moments/mp_ca_rumble/vfx_pot_lights_restaurant", "vfx/moments/mp_ca_rumble/vfx_pot_lights_trolley", "vfx/moments/mp_ca_rumble/vfx_pot_lights_warm", "vfx/moments/mp_ca_rumble/vfx_shark_fire", "vfx/moments/mp_ca_rumble/vfx_vertical_missile_launch",
        "vfx/moments/mp_ca_rumble/vfx_vista_carrier_fire", "vfx/moments/mp_ca_rumble/vfx_vista_distant_flak", "vfx/moments/mp_ca_rumble/vfx_vista_distant_flak_runner", "vfx/moments/mp_ca_rumble/vfx_vista_smoke", "vfx/moments/mp_ca_rumble/vfx_water_fountain",
        "vfx/moments/mp_ca_rumble/vfx_watertank_bullet_hit", "vfx/moments/mp_chasm/vfx_ash_fall", "vfx/moments/mp_chasm/vfx_broken_water_pipe_chasm", "vfx/moments/mp_chasm/vfx_building_fire", "vfx/moments/mp_chasm/vfx_burnt_car_smold",
        "vfx/moments/mp_chasm/vfx_bus_fall_dust", "vfx/moments/mp_chasm/vfx_bus_scrape_dust", "vfx/moments/mp_chasm/vfx_chasm_fire_inside", "vfx/moments/mp_chasm/vfx_chasm_fire_wall_lg", "vfx/moments/mp_chasm/vfx_chasm_fire_wall_small",
        "vfx/moments/mp_chasm/vfx_crater_fallout", "vfx/moments/mp_chasm/vfx_crater_fire", "vfx/moments/mp_chasm/vfx_crater_fire_sm", "vfx/moments/mp_chasm/vfx_crater_rock_slide_runner", "vfx/moments/mp_chasm/vfx_crater_smk_drift",
        "vfx/moments/mp_chasm/vfx_crater_smk_large", "vfx/moments/mp_chasm/vfx_crater_smk_wispy", "vfx/moments/mp_chasm/vfx_damage_steam", "vfx/moments/mp_chasm/vfx_debris_fire_med", "vfx/moments/mp_chasm/vfx_debris_fire_sm",
        "vfx/moments/mp_chasm/vfx_debris_fire_tiny", "vfx/moments/mp_chasm/vfx_dust_fall_runner_dark", "vfx/moments/mp_chasm/vfx_dust_hang_mp_chasm", "vfx/moments/mp_chasm/vfx_dust_hang_mp_chasm_sha", "vfx/moments/mp_chasm/vfx_elevator_fall_dust",
        "vfx/moments/mp_chasm/vfx_elevator_shaft_dust", "vfx/moments/mp_chasm/vfx_fall_dust_child_a_sha", "vfx/moments/mp_chasm/vfx_falling_dust_child_b", "vfx/moments/mp_chasm/vfx_falling_dust_runner_a", "vfx/moments/mp_chasm/vfx_falling_dust_runner_b",
        "vfx/moments/mp_chasm/vfx_ground_mist_mp_chasm", "vfx/moments/mp_chasm/vfx_hang_part_mp_chasm", "vfx/moments/mp_chasm/vfx_lens_flare_chasm", "vfx/moments/mp_chasm/vfx_mp_chasm_insects", "vfx/moments/mp_chasm/vfx_pipe_drip_chasm",
        "vfx/moments/mp_chasm/vfx_pipe_water_runoff_chasm", "vfx/moments/mp_chasm/vfx_sewer_flow", "vfx/moments/mp_chasm/vfx_sewer_flow_edge", "vfx/moments/mp_chasm/vfx_smk_build_dmg_chasm", "vfx/moments/mp_chasm/vfx_smk_build_dmg_chasm_bg",
        "vfx/moments/mp_chasm/vfx_smk_build_dmg_chasm_bg_sm", "vfx/moments/mp_chasm/vfx_spark_drip_child_mp_chasm", "vfx/moments/mp_chasm/vfx_spark_drip_runner", "vfx/moments/mp_chasm/vfx_spark_trash_fall_runner", "vfx/moments/mp_chasm/vfx_sprinkler_impact",
        "vfx/moments/mp_chasm/vfx_thin_dust_drip_runner", "vfx/moments/mp_chasm/vfx_water_pipe_gush_lg", "vfx/moments/mp_chasm/vfx_water_runoff_chasm", "vfx/moments/mp_chasm/vfx_water_runoff_chasm_spl", "vfx/moments/mp_conflict/vfx_blowing_paper_and_petals_runner",
        "vfx/moments/mp_conflict/vfx_blowing_paper_runner", "vfx/moments/mp_conflict/vfx_butterflies_a", "vfx/moments/mp_conflict/vfx_butterflies_b", "vfx/moments/mp_conflict/vfx_drifting_dust_small", "vfx/moments/mp_conflict/vfx_drifting_ground_mist",
        "vfx/moments/mp_conflict/vfx_drifting_ground_mist_indoors", "vfx/moments/mp_conflict/vfx_falling_dust_interior_runner", "vfx/moments/mp_conflict/vfx_falling_dust_runner", "vfx/moments/mp_conflict/vfx_falling_leaves_runner", "vfx/moments/mp_conflict/vfx_falling_petals_runner",
        "vfx/moments/mp_conflict/vfx_falling_petals_runner_sr", "vfx/moments/mp_conflict/vfx_falling_shingle_runner", "vfx/moments/mp_conflict/vfx_fountain_ball", "vfx/moments/mp_conflict/vfx_fountain_stream_01", "vfx/moments/mp_conflict/vfx_incense_smoke",
        "vfx/moments/mp_conflict/vfx_insects_swarm_01", "vfx/moments/mp_conflict/vfx_jumping_grasshoppers_runner", "vfx/moments/mp_conflict/vfx_lantern_glow_04", "vfx/moments/mp_conflict/vfx_large_mist", "vfx/moments/mp_conflict/vfx_lingering_dust",
        "vfx/moments/mp_conflict/vfx_mosquito_swarm", "vfx/moments/mp_conflict/vfx_pipe_drips", "vfx/moments/mp_conflict/vfx_rain_alleyway", "vfx/moments/mp_conflict/vfx_rain_alleyway_narrow", "vfx/moments/mp_conflict/vfx_rain_medium",
        "vfx/moments/mp_conflict/vfx_room_dust", "vfx/moments/mp_conflict/vfx_room_dust_motes", "vfx/moments/mp_conflict/vfx_room_mist_ground", "vfx/moments/mp_dart/mp_dart_breach_01", "vfx/moments/mp_dart/mp_dart_breach_wall_01",
        "vfx/moments/mp_dart/mp_dart_breach_wall_02", "vfx/moments/mp_dart/mp_dart_ceiling_bloom", "vfx/moments/mp_dart/vfx_gas_station_column_dust_impact", "vfx/moments/mp_dart/vfx_gas_station_column_dust_linger", "vfx/moments/mp_dart/vfx_gas_station_sign_impact",
        "vfx/moments/mp_dart/vfx_gas_station_smk_linger", "vfx/moments/mp_descent/mp_descent_trim", "vfx/moments/mp_descent/vfx_ash_dec", "vfx/moments/mp_descent/vfx_broken_water_pipe_dec", "vfx/moments/mp_descent/vfx_building_debris_b_runner",
        "vfx/moments/mp_descent/vfx_building_debris_childa", "vfx/moments/mp_descent/vfx_building_debris_runner", "vfx/moments/mp_descent/vfx_building_fire_dec", "vfx/moments/mp_descent/vfx_building_fire_dec_sm", "vfx/moments/mp_descent/vfx_building_hole_elec_short_runner",
        "vfx/moments/mp_descent/vfx_collumn_collapse", "vfx/moments/mp_descent/vfx_crowd_standing_dec", "vfx/moments/mp_descent/vfx_debris_dust_large", "vfx/moments/mp_descent/vfx_debris_impact", "vfx/moments/mp_descent/vfx_dirt_dec",
        "vfx/moments/mp_descent/vfx_dirt_kickup", "vfx/moments/mp_descent/vfx_dust_hang_mp_dec", "vfx/moments/mp_descent/vfx_dust_mp_dec_bright", "vfx/moments/mp_descent/vfx_dust_vortex_runner", "vfx/moments/mp_descent/vfx_embers_ash_dec",
        "vfx/moments/mp_descent/vfx_embers_tails", "vfx/moments/mp_descent/vfx_fire_wall_dec", "vfx/moments/mp_descent/vfx_floating_debris_dec", "vfx/moments/mp_descent/vfx_floor_collapse_drip", "vfx/moments/mp_descent/vfx_glass_floor_smash",
        "vfx/moments/mp_descent/vfx_glass_shard_fall", "vfx/moments/mp_descent/vfx_ground_fire_dec", "vfx/moments/mp_descent/vfx_ground_fire_sm_dec", "vfx/moments/mp_descent/vfx_ground_fire_tiny", "vfx/moments/mp_descent/vfx_heat_haze_dec",
        "vfx/moments/mp_descent/vfx_insects_dec", "vfx/moments/mp_descent/vfx_level_shake_dust_dec", "vfx/moments/mp_descent/vfx_paper_blow_runner", "vfx/moments/mp_descent/vfx_paper_blowing_trash", "vfx/moments/mp_descent/vfx_pipe_drip_dec",
        "vfx/moments/mp_descent/vfx_pipe_pour_dec", "vfx/moments/mp_descent/vfx_pipe_pour_splash_dec", "vfx/moments/mp_descent/vfx_pipe_pour_wtr_dec", "vfx/moments/mp_descent/vfx_quake_debris", "vfx/moments/mp_descent/vfx_rog_impact_smoke",
        "vfx/moments/mp_descent/vfx_room_collapse_dust", "vfx/moments/mp_descent/vfx_single_drip_dec_runner", "vfx/moments/mp_descent/vfx_small_area_dust_hang", "vfx/moments/mp_descent/vfx_spark_drip_dec_runner", "vfx/moments/mp_descent/vfx_spark_lights_dec_runner",
        "vfx/moments/mp_descent/vfx_sprinkler_imp_dec", "vfx/moments/mp_descent/vfx_thin_dust_drip_dec", "vfx/moments/mp_descent/vfx_thn_dst_dec_runner", "vfx/moments/mp_descent/vfx_water_swirl_dec", "vfx/moments/mp_descent/vfx_water_trash_collect",
        "vfx/moments/mp_dig/vfx_car_exhaust_smoke_runner", "vfx/moments/mp_dig/vfx_drifting_sand_cloud_large", "vfx/moments/mp_dig/vfx_drifting_sand_cloud_medium", "vfx/moments/mp_dig/vfx_drifting_sand_cloud_medium_dark", "vfx/moments/mp_dig/vfx_drifting_sand_cloud_small",
        "vfx/moments/mp_dig/vfx_drifting_sand_cloud_small_dark", "vfx/moments/mp_dig/vfx_drifting_sand_edge_01", "vfx/moments/mp_dig/vfx_drifting_sand_ground_runner", "vfx/moments/mp_dig/vfx_drifting_sand_ground_runner_dark", "vfx/moments/mp_dig/vfx_dust_motes",
        "vfx/moments/mp_dig/vfx_dust_motes_mine", "vfx/moments/mp_dig/vfx_falling_palm_leaves_runner", "vfx/moments/mp_dig/vfx_falling_sand_dooropen", "vfx/moments/mp_dig/vfx_falling_sand_runner", "vfx/moments/mp_dig/vfx_falling_sand_runner_dark",
        "vfx/moments/mp_dig/vfx_falling_sand_torch", "vfx/moments/mp_dig/vfx_kstr_fireroom_scr", "vfx/moments/mp_dig/vfx_kstr_flameroom_flame", "vfx/moments/mp_dig/vfx_kstr_loadedguy", "vfx/moments/mp_dig/vfx_kstr_loadedguy_scr",
        "vfx/moments/mp_dig/vfx_kstr_manflame", "vfx/moments/mp_dig/vfx_kstr_sarco_open", "vfx/moments/mp_dig/vfx_kstr_smallchest_smk", "vfx/moments/mp_dig/vfx_kstr_urnbreak_01", "vfx/moments/mp_dig/vfx_lingering_dust_01",
        "vfx/moments/mp_dig/vfx_mosquitos_swarm_light", "vfx/moments/mp_dig/vfx_obdest_breakoff_split", "vfx/moments/mp_dig/vfx_obdest_rising_dust_cloud", "vfx/moments/mp_dig/vfx_obdest_rushing_dust_cloud_01", "vfx/moments/mp_dig/vfx_obdest_rushing_dust_cloud_02",
        "vfx/moments/mp_dig/vfx_obdest_scaff_break", "vfx/moments/mp_dig/vfx_obdest_scaff_break_large", "vfx/moments/mp_dig/vfx_obdest_scaff_ground_impacts", "vfx/moments/mp_dig/vfx_pot_smk_wispy_damage", "vfx/moments/mp_dig/vfx_sand_granular_vortex_runner",
        "vfx/moments/mp_dig/vfx_scarab_death_r", "vfx/moments/mp_dig/vfx_scarab_groupwflyers", "vfx/moments/mp_dig/vfx_scarab_on_player_r", "vfx/moments/mp_dig/vfx_scarab_pot_explosion_r", "vfx/moments/mp_dig/vfx_scarab_screen_r",
        "vfx/moments/mp_dig/vfx_scarab_walk_up_r", "vfx/moments/mp_dig/vfx_throne_room_fire", "vfx/moments/mp_dig/vfx_throne_room_fire_small", "vfx/moments/mp_dig/vfx_torch_fire_01", "vfx/moments/mp_dig/vfx_torch_fire_02",
        "vfx/moments/mp_dig/vfx_torch_fire_03", "vfx/moments/mp_dig/vfx_truck_exhaust_smoke_runner", "vfx/moments/mp_dome_ns/vfx_alien_minion_explode_dome", "vfx/moments/mp_dome_ns/vfx_alien_minion_spawn_dome", "vfx/moments/mp_dome_ns/vfx_debris_impact_smallish",
        "vfx/moments/mp_dome_ns/vfx_dome_falling_dust_run", "vfx/moments/mp_dome_ns/vfx_dome_ns_man_cage_flare", "vfx/moments/mp_dome_ns/vfx_dome_ns_sunflare", "vfx/moments/mp_dome_ns/vfx_dome_paper_blow_runner", "vfx/moments/mp_dome_ns/vfx_dome_rm_smk",
        "vfx/moments/mp_dome_ns/vfx_generator_smk_sml", "vfx/moments/mp_dome_ns/vfx_godray_boneyard_ns", "vfx/moments/mp_dome_ns/vfx_godray_sml_boneyard_ns", "vfx/moments/mp_dome_ns/vfx_metal_crane_joint_explosion", "vfx/moments/mp_favela/vfx_birds_flock_large_15sec",
        "vfx/moments/mp_favela/vfx_brids_light_favela", "vfx/moments/mp_favela/vfx_building_hole_dust", "vfx/moments/mp_favela/vfx_burnt_car_smold", "vfx/moments/mp_favela/vfx_chick_feath_runner", "vfx/moments/mp_favela/vfx_cofetti_fall_light",
        "vfx/moments/mp_favela/vfx_confetti_trash_runner", "vfx/moments/mp_favela/vfx_debris_kickup_favela", "vfx/moments/mp_favela/vfx_drip_pour_sml", "vfx/moments/mp_favela/vfx_dust_drift_indoor_static", "vfx/moments/mp_favela/vfx_dust_drift_outdoor",
        "vfx/moments/mp_favela/vfx_dust_motes", "vfx/moments/mp_favela/vfx_dust_motes_turb", "vfx/moments/mp_favela/vfx_favel_birds_flock_runner", "vfx/moments/mp_favela/vfx_fireworks_runner", "vfx/moments/mp_favela/vfx_grnd_mist_inside",
        "vfx/moments/mp_favela/vfx_grnd_mist_mp_favela", "vfx/moments/mp_favela/vfx_ground_mist_mp_favela", "vfx/moments/mp_favela/vfx_ground_mist_mp_pirate", "vfx/moments/mp_favela/vfx_leaf_fall_favela", "vfx/moments/mp_favela/vfx_light_rain_drizzle",
        "vfx/moments/mp_favela/vfx_mosquitos_swarm", "vfx/moments/mp_favela/vfx_scrnfx_waterdrops_favela", "vfx/moments/mp_favela/vfx_smk_chimney", "vfx/moments/mp_favela/vfx_trash_fly_child", "vfx/moments/mp_favela/vfx_trash_fly_runner",
        "vfx/moments/mp_favela/video_brazil_flag", "vfx/moments/mp_favela/video_soccer_2", "vfx/moments/mp_favela/video_soccer_goal", "vfx/moments/mp_favela/video_soccer_goal_flat_tv_scale_2pt5", "vfx/moments/mp_favela/video_soccer_play",
        "vfx/moments/mp_favela/video_soccer_play_flat_tv_scale_2pt5", "vfx/moments/mp_favela/video_soccer_replay", "vfx/moments/mp_hashima/vfx_exp_killstreak", "vfx/moments/mp_hashima/vfx_falling_dust_runner", "vfx/moments/mp_hashima/vfx_flare_light_med_cone1",
        "vfx/moments/mp_hashima/vfx_glowstick_smoke", "vfx/moments/mp_hashima/vfx_godray_large_atrium", "vfx/moments/mp_hashima/vfx_has_wfall_splash", "vfx/moments/mp_hashima/vfx_paper_vortex", "vfx/moments/mp_hashima/vfx_vista_effects",
        "vfx/moments/mp_hashima/vfx_vista_flak", "vfx/moments/mp_hashima/vfx_vista_planes_runner", "vfx/moments/mp_lonestar/vfx_birds_fly_runner", "vfx/moments/mp_lonestar/vfx_birds_takeoff_run_ls", "vfx/moments/mp_lonestar/vfx_dust_bld_ls_runner",
        "vfx/moments/mp_lonestar/vfx_dust_hole_runner", "vfx/moments/mp_lonestar/vfx_fire_falling_runner_ls", "vfx/moments/mp_lonestar/vfx_fire_window_ls", "vfx/moments/mp_lonestar/vfx_hummer_fire", "vfx/moments/mp_lonestar/vfx_int_haze_ls",
        "vfx/moments/mp_lonestar/vfx_ls_roofdust_runner", "vfx/moments/mp_lonestar/vfx_mparticlulate_ls", "vfx/moments/mp_lonestar/vfx_part_cluster", "vfx/moments/mp_lonestar/vfx_slowdust", "vfx/moments/mp_lonestar/vfx_slowdust_def",
        "vfx/moments/mp_lonestar/vfx_smk_black_ls", "vfx/moments/mp_lonestar/vfx_thick_plume_ls", "vfx/moments/mp_mine/vfx_bats_flyaway_1", "vfx/moments/mp_mine/vfx_bats_flyaway_2", "vfx/moments/mp_mine/vfx_birds_mine_child",
        "vfx/moments/mp_mine/vfx_brids_light_mine_runner", "vfx/moments/mp_mine/vfx_ceiling_drip_runner", "vfx/moments/mp_mine/vfx_ceiling_smoke_mine", "vfx/moments/mp_mine/vfx_drip_pour_sml_mine", "vfx/moments/mp_mine/vfx_dust_flow_light",
        "vfx/moments/mp_mine/vfx_dust_indoor_still", "vfx/moments/mp_mine/vfx_dust_motes", "vfx/moments/mp_mine/vfx_falling_dust_child_b", "vfx/moments/mp_mine/vfx_falling_dust_impact", "vfx/moments/mp_mine/vfx_grnd_mist_inside",
        "vfx/moments/mp_mine/vfx_hotsprings_burst_runner", "vfx/moments/mp_mine/vfx_hotsprings_distortion", "vfx/moments/mp_mine/vfx_hotsprings_foam", "vfx/moments/mp_mine/vfx_hotsprings_foam_out", "vfx/moments/mp_mine/vfx_hotsprings_foam_out_lg",
        "vfx/moments/mp_mine/vfx_hotsprings_squirt_a", "vfx/moments/mp_mine/vfx_hotsprings_squirt_b", "vfx/moments/mp_mine/vfx_hotsprings_squirt_loop", "vfx/moments/mp_mine/vfx_hotsprings_squirt_loop_os", "vfx/moments/mp_mine/vfx_hotsprings_squirt_loop_os_sm",
        "vfx/moments/mp_mine/vfx_hotsprings_squirt_loop_sm", "vfx/moments/mp_mine/vfx_insect_cluster", "vfx/moments/mp_mine/vfx_lens_flare_mine", "vfx/moments/mp_mine/vfx_light_flash_red", "vfx/moments/mp_mine/vfx_light_flash_red_flat",
        "vfx/moments/mp_mine/vfx_light_glow", "vfx/moments/mp_mine/vfx_light_moths", "vfx/moments/mp_mine/vfx_mist_drift_lake", "vfx/moments/mp_mine/vfx_pond_steam", "vfx/moments/mp_mine/vfx_pond_steam_outside",
        "vfx/moments/mp_mine/vfx_sand_flat_child", "vfx/moments/mp_mine/vfx_sand_flat_runner", "vfx/moments/mp_mine/vfx_sand_granular", "vfx/moments/mp_mine/vfx_sand_kick_up_child", "vfx/moments/mp_mine/vfx_sand_kick_up_runner",
        "vfx/moments/mp_mine/vfx_sand_stream_runner", "vfx/moments/mp_mine/vfx_sand_streams_child", "vfx/moments/mp_mine/vfx_seperate_mist", "vfx/moments/mp_mine/vfx_smk_chimney", "vfx/moments/mp_mine/vfx_thin_dust_drip",
        "vfx/moments/mp_mine/vfx_track_sparks_child", "vfx/moments/mp_mine/vfx_track_sparks_loop", "vfx/moments/mp_mine/vfx_water_drip", "vfx/moments/mp_mine/vfx_water_fall_far", "vfx/moments/mp_mine/vfx_water_fall_sm",
        "vfx/moments/mp_mine/vfx_water_fall_tiny", "vfx/moments/mp_mine/vfx_waterfall_bokeh", "vfx/moments/mp_mine/vfx_waterfall_dissolve", "vfx/moments/mp_mine/vfx_waterfall_mist", "vfx/moments/mp_mine/vfx_waterfall_rock_spalsh"
    ];
}

maxix_get_fx_catalog_part_4()
{
    return [
        "vfx/moments/mp_mine/vfx_waterfall_splash_large", "vfx/moments/mp_mine/vfx_waterfall_splash_top", "vfx/moments/mp_mine/vfx_wf_ledge_mist", "vfx/moments/mp_pirate/vfx_bell_tower_exp", "vfx/moments/mp_pirate/vfx_black_widow_r",
        "vfx/moments/mp_pirate/vfx_candle", "vfx/moments/mp_pirate/vfx_candle_sm", "vfx/moments/mp_pirate/vfx_cannon_blast", "vfx/moments/mp_pirate/vfx_cannon_trail", "vfx/moments/mp_pirate/vfx_canon_win_exp",
        "vfx/moments/mp_pirate/vfx_ceiling_smoke_pirate", "vfx/moments/mp_pirate/vfx_cliff_water_splashes", "vfx/moments/mp_pirate/vfx_drip_pour_sml_pirate", "vfx/moments/mp_pirate/vfx_dust_drift_outdoor", "vfx/moments/mp_pirate/vfx_dust_indoor_still",
        "vfx/moments/mp_pirate/vfx_dust_motes_pirate", "vfx/moments/mp_pirate/vfx_embers_pirate", "vfx/moments/mp_pirate/vfx_exp_can_impact", "vfx/moments/mp_pirate/vfx_fire_drip_runner", "vfx/moments/mp_pirate/vfx_fire_smould",
        "vfx/moments/mp_pirate/vfx_fireplace_fire", "vfx/moments/mp_pirate/vfx_fish_jump_wt", "vfx/moments/mp_pirate/vfx_ghost_boat_wake", "vfx/moments/mp_pirate/vfx_ghost_power_drain", "vfx/moments/mp_pirate/vfx_ghost_ship_decent_wake",
        "vfx/moments/mp_pirate/vfx_grnd_mist_dark_pirate", "vfx/moments/mp_pirate/vfx_hanging_clouds", "vfx/moments/mp_pirate/vfx_insects", "vfx/moments/mp_pirate/vfx_lamp_moths", "vfx/moments/mp_pirate/vfx_lantern",
        "vfx/moments/mp_pirate/vfx_leaf_fall_pirate", "vfx/moments/mp_pirate/vfx_leaves_blowing", "vfx/moments/mp_pirate/vfx_light_glow", "vfx/moments/mp_pirate/vfx_ltng_cloud_pirate_runner", "vfx/moments/mp_pirate/vfx_mist_down_stairs",
        "vfx/moments/mp_pirate/vfx_mist_source", "vfx/moments/mp_pirate/vfx_ocean_splash_runner", "vfx/moments/mp_pirate/vfx_ocean_waves_pirate", "vfx/moments/mp_pirate/vfx_pipe_drip", "vfx/moments/mp_pirate/vfx_pipe_pour",
        "vfx/moments/mp_pirate/vfx_pirate_birds_flyrunner", "vfx/moments/mp_pirate/vfx_pirate_ghost_vapor", "vfx/moments/mp_pirate/vfx_pirate_ghost_vapor_trail", "vfx/moments/mp_pirate/vfx_pole_wake", "vfx/moments/mp_pirate/vfx_rain_drizzle",
        "vfx/moments/mp_pirate/vfx_rain_splash_200x200", "vfx/moments/mp_pirate/vfx_rat_walk_spread_up_r", "vfx/moments/mp_pirate/vfx_rat_walk_straight_r", "vfx/moments/mp_pirate/vfx_rat_walk_up", "vfx/moments/mp_pirate/vfx_smk_chimney_pirate",
        "vfx/moments/mp_pirate/vfx_storm_clouds", "vfx/moments/mp_pirate/vfx_torch_fire", "vfx/moments/mp_pirate/vfx_torch_fire_pirate", "vfx/moments/mp_pirate/vfx_water_trash_collect", "vfx/moments/mp_prisonbreak/vfx_waterfall_splash_wide",
        "vfx/moments/mp_prisonbreak/vfx_whitewater_rapid_foam_small", "vfx/moments/mp_redriver/mortar_impact", "vfx/moments/mp_redriver/mortar_impact_00_rr", "vfx/moments/mp_redriver/mortar_impact_01_rr", "vfx/moments/mp_redriver/mortar_impact_04_rr",
        "vfx/moments/mp_redriver/mortar_trail", "vfx/moments/mp_redriver/vfx_ash_rain", "vfx/moments/mp_redriver/vfx_bird_flock_left", "vfx/moments/mp_redriver/vfx_breach_metal", "vfx/moments/mp_redriver/vfx_breach_wood",
        "vfx/moments/mp_redriver/vfx_butterflies_b", "vfx/moments/mp_redriver/vfx_ceiling_dust", "vfx/moments/mp_redriver/vfx_ceiling_dust_sm", "vfx/moments/mp_redriver/vfx_ceiling_dust_wood", "vfx/moments/mp_redriver/vfx_dust_blast_impact",
        "vfx/moments/mp_redriver/vfx_dust_blast_long", "vfx/moments/mp_redriver/vfx_dust_vortex_r", "vfx/moments/mp_redriver/vfx_dust_wind", "vfx/moments/mp_redriver/vfx_esparks_loop", "vfx/moments/mp_redriver/vfx_esparks_loop_lessfrequent",
        "vfx/moments/mp_redriver/vfx_explosion_bkg_fx_runner", "vfx/moments/mp_redriver/vfx_explosion_center_lg", "vfx/moments/mp_redriver/vfx_falling_dust", "vfx/moments/mp_redriver/vfx_falling_dust_r", "vfx/moments/mp_redriver/vfx_fire_lg",
        "vfx/moments/mp_redriver/vfx_fire_lg_far", "vfx/moments/mp_redriver/vfx_fire_sm", "vfx/moments/mp_redriver/vfx_fire_sm_far", "vfx/moments/mp_redriver/vfx_firelight_soft_glow_med", "vfx/moments/mp_redriver/vfx_fly_volume",
        "vfx/moments/mp_redriver/vfx_godray_rr", "vfx/moments/mp_redriver/vfx_godray_rr_02", "vfx/moments/mp_redriver/vfx_ground_dust_a", "vfx/moments/mp_redriver/vfx_ground_dust_b", "vfx/moments/mp_redriver/vfx_ground_dust_c",
        "vfx/moments/mp_redriver/vfx_insects", "vfx/moments/mp_redriver/vfx_leaf_burst", "vfx/moments/mp_redriver/vfx_lizard_walk_randcirc_dwn_r", "vfx/moments/mp_redriver/vfx_lizard_walk_randcirc_up_r", "vfx/moments/mp_redriver/vfx_lizard_walk_spread_dwn_r",
        "vfx/moments/mp_redriver/vfx_lizard_walk_spread_up_r", "vfx/moments/mp_redriver/vfx_lizard_walk_straight_r", "vfx/moments/mp_redriver/vfx_paper_blow_runner", "vfx/moments/mp_redriver/vfx_pipe_pour_r", "vfx/moments/mp_redriver/vfx_plume_lg",
        "vfx/moments/mp_redriver/vfx_pole_fire", "vfx/moments/mp_redriver/vfx_redriver_sunflare", "vfx/moments/mp_redriver/vfx_spark_drip_r", "vfx/moments/mp_redriver/vfx_trash_loop", "vfx/moments/mp_redriver/vfx_vol_light_lesswarm",
        "vfx/moments/mp_redriver/vfx_vol_light_warm", "vfx/moments/mp_redriver/vfx_vol_light_warm_sm", "vfx/moments/mp_redriver/vfx_vol_light_warm_sm_wide", "vfx/moments/mp_shipment_ns/vfx_dust_wind_kickup_confetti", "vfx/moments/mp_shipment_ns/vfx_fluorescent_light_studio",
        "vfx/moments/mp_shipment_ns/vfx_gate_warning_light_green", "vfx/moments/mp_shipment_ns/vfx_gate_warning_light_red", "vfx/moments/mp_shipment_ns/vfx_gate_warning_light_red_1sec", "vfx/moments/mp_shipment_ns/vfx_jet_cheap_contrail_blue", "vfx/moments/mp_shipment_ns/vfx_jet_cheap_contrail_red",
        "vfx/moments/mp_shipment_ns/vfx_jet_cheap_contrail_white", "vfx/moments/mp_shipment_ns/vfx_prize_room_confetti", "vfx/moments/mp_shipment_ns/vfx_prizeroom_sparkle_line", "vfx/moments/mp_shipment_ns/vfx_prizeroom_sparkle_single", "vfx/moments/mp_shipment_ns/vfx_prizeroom_white_dlight",
        "vfx/moments/mp_shipment_ns/vfx_puzzle_box_light", "vfx/moments/mp_shipment_ns/vfx_scrn_glow_sml", "vfx/moments/mp_shipment_ns/vfx_shns_area_cleanse_runner", "vfx/moments/mp_shipment_ns/vfx_shns_area_cleanse_runner_m1", "vfx/moments/mp_shipment_ns/vfx_shns_carestrike_runner",
        "vfx/moments/mp_shipment_ns/vfx_shns_carestrike_runner_m1", "vfx/moments/mp_shipment_ns/vfx_shns_crowd_1", "vfx/moments/mp_shipment_ns/vfx_shns_crowd_2", "vfx/moments/mp_shipment_ns/vfx_shns_crowd_idle_01", "vfx/moments/mp_shipment_ns/vfx_shns_gas_runner",
        "vfx/moments/mp_shipment_ns/vfx_shns_gas_runner_m1", "vfx/moments/mp_shipment_ns/vfx_shns_jackpot_runner", "vfx/moments/mp_shipment_ns/vfx_shns_jackpot_runner_m1", "vfx/moments/mp_shipment_ns/vfx_shns_kem_runner", "vfx/moments/mp_shipment_ns/vfx_shns_kem_runner_m1",
        "vfx/moments/mp_shipment_ns/vfx_shns_lens_flare_sun", "vfx/moments/mp_shipment_ns/vfx_shns_ns_logo_movie", "vfx/moments/mp_shipment_ns/vfx_shns_ns_logo_movie_m1", "vfx/moments/mp_shipment_ns/vfx_shns_puzzbox_jmbtron", "vfx/moments/mp_shipment_ns/vfx_shns_puzzbox_m1",
        "vfx/moments/mp_shipment_ns/vfx_shns_tech_diffs", "vfx/moments/mp_shipment_ns/vfx_shns_tech_diffs_m1", "vfx/moments/mp_shipment_ns/vfx_sparks_electric_wire_runner", "vfx/moments/mp_shipment_ns/vfx_wc_light_cone_white", "vfx/moments/mp_shipment_ns/vfx_wincircle_lights_run",
        "vfx/moments/mp_snow/mp_snow_lighthouse", "vfx/moments/mp_snow/satellite_fall_child0", "vfx/moments/mp_snow/satellite_fall_child1", "vfx/moments/mp_snow/satellite_fall_child2", "vfx/moments/mp_snow/satellite_fall_child3",
        "vfx/moments/mp_snow/satellite_fall_child4", "vfx/moments/mp_snow/satellite_fall_child5", "vfx/moments/mp_snow/satellite_fall_child6", "vfx/moments/mp_snow/satellite_fall_child7", "vfx/moments/mp_snow/satellite_fall_child8",
        "vfx/moments/mp_snow/satellite_fall_impact", "vfx/moments/mp_snow/satellite_fall_parent", "vfx/moments/mp_snow/vfx_falling_dirt_cave_runner", "vfx/moments/mp_snow/vfx_ground_embers_mp", "vfx/moments/mp_snow/vfx_oilrig_fire",
        "vfx/moments/mp_snow/vfx_snd_emt_snow_fire_med_sat_lp", "vfx/moments/mp_snow/vfx_snd_emt_snow_fire_small_wood", "vfx/moments/mp_snow/vfx_snd_emt_snow_fire_small_wood2", "vfx/moments/mp_snow/water_splashes_runner", "vfx/moments/mp_snow/water_splashes_sm_runner",
        "vfx/moments/mp_sovereign/vfx_can_afterleak", "vfx/moments/mp_sovereign/vfx_can_jet", "vfx/moments/mp_sovereign/vfx_condensation_pcloud", "vfx/moments/mp_sovereign/vfx_dust_impact_sov", "vfx/moments/mp_sovereign/vfx_flourescent_smoky",
        "vfx/moments/mp_sovereign/vfx_halon_exp", "vfx/moments/mp_sovereign/vfx_screen_master", "vfx/moments/mp_sovereign/vfx_screen_warning", "vfx/moments/mp_sovereign/vfx_serverfire_side_ov", "vfx/moments/mp_sovereign/vfx_sov_railgun",
        "vfx/moments/mp_sovereign/vfx_steam_basement_sov", "vfx/moments/mp_sovereign/vfx_steam_fan", "vfx/moments/mp_sovereign/vfx_steam_linepipes", "vfx/moments/mp_sovereign/vfx_steam_railgun", "vfx/moments/mp_sovereign/vfx_steam_sidevents",
        "vfx/moments/mp_sovereign/vfx_steamescape_sov", "vfx/moments/mp_sovereign/vfx_steamwide_sov", "vfx/moments/mp_sovereign/vfx_volume_table", "vfx/moments/mp_sovereign/vfx_walkway_impact_sov", "vfx/moments/mp_sovereign/vfx_walkway_impact_spark",
        "vfx/moments/mp_strikezone/vfx_beer_spill", "vfx/moments/mp_strikezone/vfx_hellfire", "vfx/moments/mp_strikezone/vfx_mparticlulate_sz", "vfx/moments/mp_strikezone/vfx_rog_impact", "vfx/moments/mp_strikezone/vfx_rog_impact_ambient",
        "vfx/moments/mp_strikezone/vfx_rog_impact_car", "vfx/moments/mp_strikezone/vfx_rog_impact_doorway", "vfx/moments/mp_strikezone/vfx_rog_impact_floor", "vfx/moments/mp_strikezone/vfx_rog_parent", "vfx/moments/mp_strikezone/vfx_sz_cloud_ash_embers_mp",
        "vfx/moments/mp_strikezone/vfx_wall_light", "vfx/moments/mp_swamp/vfx_black_widow_descent", "vfx/moments/mp_swamp/vfx_blinking_light", "vfx/moments/mp_swamp/vfx_blinking_light_rear", "vfx/moments/mp_swamp/vfx_campfire",
        "vfx/moments/mp_swamp/vfx_candle_castle", "vfx/moments/mp_swamp/vfx_candles", "vfx/moments/mp_swamp/vfx_cave_candle_ember", "vfx/moments/mp_swamp/vfx_cave_entrance_breach", "vfx/moments/mp_swamp/vfx_cave_steam",
        "vfx/moments/mp_swamp/vfx_cellar_door_breach", "vfx/moments/mp_swamp/vfx_crocodile_float_straight", "vfx/moments/mp_swamp/vfx_crocodile_float_straight_r", "vfx/moments/mp_swamp/vfx_dlight_flicker", "vfx/moments/mp_swamp/vfx_dust_dripping",
        "vfx/moments/mp_swamp/vfx_falling_dust_swamp_runner", "vfx/moments/mp_swamp/vfx_fireflies", "vfx/moments/mp_swamp/vfx_forest_spirit", "vfx/moments/mp_swamp/vfx_forest_spirit_cave_altair", "vfx/moments/mp_swamp/vfx_frog_jump_inwater_r",
        "vfx/moments/mp_swamp/vfx_frog_jump_onland_r", "vfx/moments/mp_swamp/vfx_frog_jump_wt_runner", "vfx/moments/mp_swamp/vfx_godray_cave", "vfx/moments/mp_swamp/vfx_jg_wfall_dripping", "vfx/moments/mp_swamp/vfx_lake_bubbles",
        "vfx/moments/mp_swamp/vfx_leaves", "vfx/moments/mp_swamp/vfx_lightbulbs", "vfx/moments/mp_swamp/vfx_mist_drift", "vfx/moments/mp_swamp/vfx_mist_glow_light", "vfx/moments/mp_swamp/vfx_mist_glow_light_cone",
        "vfx/moments/mp_swamp/vfx_mist_glow_light_sphere", "vfx/moments/mp_swamp/vfx_mist_ground", "vfx/moments/mp_swamp/vfx_mist_ground_altitude", "vfx/moments/mp_swamp/vfx_mist_ground_faraway", "vfx/moments/mp_swamp/vfx_owl_sit_anim",
        "vfx/moments/mp_swamp/vfx_pollen", "vfx/moments/mp_swamp/vfx_spider_hanging", "vfx/moments/mp_swamp/vfx_spider_web", "vfx/moments/mp_swamp/vfx_spirit_victim", "vfx/moments/mp_swamp/vfx_spirit_victim_killstreak",
        "vfx/moments/mp_swamp/vfx_swamp_bats", "vfx/moments/mp_swamp/vfx_swamp_bats_caveopn", "vfx/moments/mp_swamp/vfx_swamp_bats_inhouse", "vfx/moments/mp_swamp/vfx_swamp_blood_dripping", "vfx/moments/mp_swamp/vfx_swamp_smoldering_smoke",
        "vfx/moments/mp_swamp/vfx_swamp_waterfall_fill", "vfx/moments/mp_swamp/vfx_swamp_wfall_dripping", "vfx/moments/mp_swamp/vfx_tv_lit_dust_motes", "vfx/moments/mp_swamp/vfx_vehicle_fire", "vfx/moments/mp_swamp/vfx_water_dripping",
        "vfx/moments/mp_swamp/vfx_waterfall_fill", "vfx/moments/mp_warhawk/embers_burst_runner_cheap", "vfx/moments/mp_warhawk/explosion_war_bg_runner", "vfx/moments/mp_warhawk/mortar_impact_00", "vfx/moments/mp_warhawk/mortar_impact_01",
        "vfx/moments/mp_warhawk/mortar_impact_04", "vfx/moments/mp_warhawk/mortar_trail", "vfx/moments/mp_warhawk/vfx_mp_warhawk_breach_01", "vfx/moments/mp_zerosub/vfx_blood_explosion", "vfx/moments/mp_zerosub/vfx_boiler_smoke",
        "vfx/moments/mp_zerosub/vfx_button_light_green", "vfx/moments/mp_zerosub/vfx_button_light_red", "vfx/moments/mp_zerosub/vfx_dumdum_smokeonthewater", "vfx/moments/mp_zerosub/vfx_floodlight_snow_drift", "vfx/moments/mp_zerosub/vfx_indoors_sparks",
        "vfx/moments/mp_zerosub/vfx_indoors_steam", "vfx/moments/mp_zerosub/vfx_indoors_steam_vent", "vfx/moments/mp_zerosub/vfx_indoors_steam_vent_weak", "vfx/moments/mp_zerosub/vfx_light_spotlight_white", "vfx/moments/mp_zerosub/vfx_light_warning_orange",
        "vfx/moments/mp_zerosub/vfx_light_warning_orange_off1", "vfx/moments/mp_zerosub/vfx_light_warning_orange_off2", "vfx/moments/mp_zerosub/vfx_light_warning_orange_off3", "vfx/moments/mp_zerosub/vfx_light_warning_orange_outdoors", "vfx/moments/mp_zerosub/vfx_light_warning_red",
        "vfx/moments/mp_zerosub/vfx_melt_dripping1", "vfx/moments/mp_zerosub/vfx_melt_dripping2", "vfx/moments/mp_zerosub/vfx_meltzone_steam", "vfx/moments/mp_zerosub/vfx_meltzone_steam_s", "vfx/moments/mp_zerosub/vfx_playercentric_indoors",
        "vfx/moments/mp_zerosub/vfx_playercentric_snowamb", "vfx/moments/mp_zerosub/vfx_single_floodlight", "vfx/moments/mp_zerosub/vfx_snow_clouding_m", "vfx/moments/mp_zerosub/vfx_snow_drift", "vfx/moments/mp_zerosub/vfx_snow_drift_flatonly",
        "vfx/moments/mp_zerosub/vfx_snow_drift_icedrift_large", "vfx/moments/mp_zerosub/vfx_snow_drift_l", "vfx/moments/mp_zerosub/vfx_snow_drift_roofline", "vfx/moments/mp_zerosub/vfx_snow_drift_s", "vfx/moments/mp_zerosub/vfx_snow_drift_thickwflakes",
        "vfx/moments/mp_zerosub/vfx_snow_drift_twirlingonly", "vfx/moments/mp_zerosub/vfx_snow_drift_unevengrnd", "vfx/moments/mp_zerosub/vfx_snow_drift_wall", "vfx/moments/mp_zerosub/vfx_snow_drift_wall_heavy", "vfx/moments/mp_zerosub/vfx_snow_edgeblow_m",
        "vfx/moments/mp_zerosub/vfx_snow_roofswirl_m", "vfx/moments/mp_zerosub/vfx_sunflare", "vfx/moments/mp_zerosub/vfx_vista_snow_drift", "vfx/moments/mp_zerosub/vfx_yeti_breath_scr", "vfx/moments/mp_zerosub/vfx_yeti_doorway_window_blizzard",
        "vfx/moments/mp_zerosub/vfx_yeti_frost_scr", "vfx/moments/mp_zerosub/vfx_yeti_glowing_eye", "vfx/moments/mp_zerosub/vfx_yeti_shadow_scr", "vfx/moments/mp_zerosub/vfx_yeti_snow_scr", "vfx/moments/mp_zerosub/vfx_yeti_snowcover",
        "vfx/moments/mp_zerosub/vfx_yeti_snowcover_dissolve", "vfx/moments/mp_zerosub/vfx_yeti_snowcover_scr", "vfx/moments/mp_zerosub/vfx_yeti_snowcover_upflip", "vfx/moments/mp_zerosub/video_hockey_play1", "vfx/moments/mp_zerosub/video_hockey_play1_scale1pt5",
        "vfx/moments/mp_zerosub/video_hockey_play2", "vfx/moments/mp_zerosub/video_hockey_play2_scale1pt5", "vfx/moments/mp_zerosub/video_hockey_promo", "vfx/moments/mp_zerosub/video_hockey_promo_scale1pt5", "vfx/moments/mp_zulu/vfx_breach_wood_zulu",
        "vfx/moments/mp_zulu/vfx_crematorium_door_smk", "vfx/moments/mp_zulu/vfx_crematorium_innerglow", "vfx/moments/mp_zulu/vfx_mariachi_player_death", "vfx/moments/mp_zulu/vfx_smoky_fluorescent_light_zulu", "vfx/moments/mp_zulu/vfx_white_light_cone_zulu",
        "vfx/moments/mp_zulu/vfx_zulu_paper_blow_runner", "vfx/moments/nml/vfx_leafs_fall_main", "vfx/moments/satfarm/smoke_geotrail_missile_end_nolight", "vfx/moments/skyway/vfx_perif_contrail_01", "vfx/props/vfx_gas_pump_exp",
        "vfx/test/vfx_mp_boneyard_rocket_flame_begin"
    ];
}

maxix_get_audio_catalog_data()
{
    return [
        "a10_npc_fire_gatling_cooldown", "a10_plr_fire_gatling_cooldown", "a10_plr_fire_gatling_lp", "ac130iw6_25mm_fire_loop_cooldown", "ac130iw6_flare_burst",
        "air_raid_siren", "alien_drill_scanner_off", "alien_drill_scanner_plant", "alien_drill_scanner_shutdown", "alien_fence_gen_off",
        "alien_fence_shock", "alien_feral_instinct_bed", "alien_heli_drill_drop", "alien_heli_intro_takeoff", "alien_heli_npc_foley",
        "alien_heli_rescue_dz_flyin", "alien_heli_rescue_exfil_lr", "alien_hive_destroyed", "alien_incendiary_impact", "alien_killstreak_equip",
        "alien_laser_drill_plant", "alien_laser_drill_shutdown", "alien_laser_drill_stop", "alien_seeker_quake", "alien_seeker_spawn",
        "ammo_crate_use", "anml_wolf_shot_death", "ball_drone_targeting", "barrel_mtl_explode", "bmp_fire",
        "breach_beep", "breathing_better", "breathing_hurt", "breathing_hurt_alien", "bullet_impact_headshot",
        "bullet_impact_headshot_plr", "claymore_activated", "copycat_steal_class", "counter_uav_activate", "counter_uav_deactivate",
        "crate_impact", "detpack_explo_concrete", "detpack_explo_default", "detpack_explo_metal", "detpack_explo_wood",
        "earn_superbonus", "emp_activate", "emt_boneyard_ns_close_alarm_01", "emt_boneyard_ns_close_alarm_02", "emt_boneyard_ns_console_beep_02",
        "emt_puzzle_box_counter", "exp_helicopter_fuel", "exp_stinger_armor_destroy", "extinction_item_pickup", "Fem_breathing_better",
        "Fem_breathing_hurt", "female_death_american_1_plr", "fire_small_out", "fire_trap_fire_end_lp", "flatscreen_sparks",
        "generic_death_american_1_plr", "generic_death_american_2_plr", "generic_death_american_3_plr", "grenade_explode_metal", "grenade_pickup",
        "halon_exhaust_fan", "halon_fire_alarm", "halon_gas_amb", "harrier_jet_crash", "ied_warning",
        "ims_destroyed", "ims_fire", "ims_launch", "ims_plant", "ims_trigger",
        "item_blast_shield_on", "javelin_clu_aquiring_lock", "javelin_clu_lock", "kem_explosion", "killstreak_mariachi_music_plr",
        "knife_death_", "maaws_reticle_locked", "mantle_cloth_plr_24_up", "metaldetector_alarm", "metaldetector_reset",
        "metaldetector_sparks", "missile_incoming", "missile_locking", "mortar_siren", "mouse_click",
        "mouse_over", "mp_bomb_plant", "mp_boneyard_cc_rockettestinitiatingin", "mp_boneyard_fd_attentionallpersonelthis", "mp_boneyard_ld_supplydronehasbeen",
        "mp_box_guns_ammo", "mp_card_slide", "mp_challenge_complete", "mp_dig_door_rumble", "mp_dig_fire_wall",
        "mp_dig_obelisk_fall_base", "mp_dig_plr_spawn_with_powers", "mp_dig_scarab_plr_overtaken", "mp_dig_tomb_die1", "mp_dig_torch_rotate",
        "mp_dig_treasure_smoke", "mp_dig_uk_tomb1", "mp_dig_uk_tomb_special", "MP_hit_alert", "mp_intel_fail",
        "mp_intel_received", "mp_intel_success", "mp_killconfirm_tags_deny", "mp_killconfirm_tags_pickup", "mp_killstreak_disappear",
        "mp_level_up", "mp_mine_wolf_spawn", "mp_splash_screen_default", "mp_suitcase_pickup", "mp_war_objective_lost",
        "mp_war_objective_taken", "mp_zero_monster_spawn", "mp_zero_npc_monster_attack", "mp_zero_plr_monster_attack", "mp_zerosub_monster_approach",
        "mp_zerosub_monster_death", "mtl_steam_pipe_hiss_loop_end", "mtl_steam_pipe_hit", "mugger_got_mugged", "mugger_you_mugged",
        "mus_alien_exfil", "mus_predator_music_spawn", "nuke_explosion", "nuke_incoming", "nuke_wave",
        "odin_negative_action", "odin_positive_action", "oldschool_return", "oracle_radar_pulse_plr", "pet_trap_activate",
        "pir_ghost_death", "pir_ghost_disappear", "pir_ghost_reappear", "player_hit_while_ads_hurt", "plr_keys_pckup",
        "plr_locker_open", "pond_ice_crack", "pre_quake_mtl_groan", "predator_explosion", "predator_explosion_boom_local",
        "radio_destroyed_static", "reaper_damaged", "reaper_fire", "recondrone_damaged", "recondrone_destroyed",
        "recondrone_lockon", "recondrone_tag", "rr_car_alarm_off", "scavenger_pack_pickup", "scn_axe_kill_npc",
        "scn_axe_kill_plr", "scn_beggining_launch_explode", "scn_beginning_launch_sfx", "scn_beginning_launch_sfx_dist", "scn_boneyard_ns_console_press",
        "scn_breach_gate_lock", "scn_breach_gate_open_left", "scn_breach_gate_open_right", "scn_bus_groan", "scn_bus_slide",
        "scn_cargo_button_buzzer", "scn_cargo_button_push", "scn_cortex_use_runout", "scn_crane_button_activate", "scn_crane_platform_start",
        "scn_crane_rattle", "scn_crane_start", "scn_crane_stop", "scn_crane_stop_impt", "scn_dome_crane_explo_01",
        "scn_dome_crane_platform_01", "scn_dome_crane_platform_02", "scn_dome_crane_platform_03", "scn_dome_ns_glass_door_close", "scn_dome_ns_glass_door_open",
        "scn_dscnt_alien_pod_hit", "scn_elevator_beep", "scn_elevator_doors_closing", "scn_elevator_doors_opening", "scn_elevator_startup",
        "scn_elevator_stopping", "scn_fire_event_01", "scn_fire_event_01_b", "scn_fire_event_01_bp2", "scn_fire_event_01_lpstart",
        "scn_fire_event_01_lpstop", "scn_fire_event_01p2", "scn_fire_event_01p3", "scn_fire_event_02", "scn_fire_event_02_fire1",
        "scn_fire_event_02_fire2", "scn_fire_event_02b", "scn_fire_event_02c", "scn_pole_fall", "scn_police_car_crush",
        "scn_predator_first_raise_shing_npc", "scn_predator_melee_swing_plr", "scn_predator_npc_cloak_off", "scn_predator_npc_cloak_off_waterfall", "scn_predator_npc_cloak_on",
        "scn_predator_plr_cloak_off", "scn_predator_plr_cloak_off_waterfall", "scn_predator_plr_cloak_on", "scn_predator_plr_switch_vision_to_normal", "scn_predator_plr_switch_vision_to_predator",
        "scn_predator_plr_vocal_laugh", "scn_predator_spawn_whip", "scn_predator_weap_plr_lock_01", "scn_predator_weap_plr_lock_03", "scn_predator_weap_plr_lose_lock",
        "scn_predator_weap_plr_reload_done", "scn_prison_gate_left", "scn_prison_gate_right", "scn_prison_tree_fall", "scn_satellite_impact",
        "scn_satellite_skip", "scn_shp_carestrike_jets", "scn_shuttle_debris_01", "scn_shuttle_debris_02", "scn_shuttle_debris_04",
        "scn_shuttle_debris_05", "scn_shuttle_debris_fall_01", "scn_shuttle_debris_fall_02", "scn_shuttle_dist_debris_01", "scn_shuttle_dist_debris_02",
        "scn_shuttle_dist_debris_06", "scrambler_pullout_lift_plr", "sentry_explode", "sentry_explode_smoke", "sentry_gun_beep",
        "sentry_gun_plant", "stinger_locked", "stinger_locking", "tactical_insert_flare_pu", "tactical_spawn",
        "talon_damaged", "talon_destroyed", "talon_missile_fire", "talon_missile_fire_plr", "talon_reload",
        "talon_reload_plr", "talon_rocket_reload", "talon_rocket_reload_plr", "tesla_shock", "trophy_detect_projectile",
        "trophy_fire", "trophy_turret_plant_plr", "ui_craft_deny", "ui_craft_fail", "ui_craft_success",
        "ui_extinction_egg_splash", "ui_mp_kem_timer", "ui_mp_nukebomb_timer", "ui_mp_suitcasebomb_timer", "ui_mp_timer_countdown",
        "veh_ac130_sonic_boom", "veh_ac130iw6_ext_dist_fade", "water_tank_hit", "water_tank_splash", "watersplash_lrg",
        "weap_ammo_pickup", "weap_gryphon_fire_plr", "weap_pickup_propanetank_plr", "weap_raise_large_plr", "WEAP_SHOTGUNATTACH_FIRE_NPC",
        "zulu_mariachi_activate"
    ];
}

maxix_build_fx_catalog_items()
{
    self maxix_ensure_asset_catalogs();
    self.maxix_fx_targets = level.maxix_fx_catalog;
    items = [];
    self.maxix_fx_menu_map = [];
    page_size = 6;
    total = self.maxix_fx_targets.size;
    start_index = self.maxix_fx_catalog_page * page_size;
    if (start_index >= total && self.maxix_fx_catalog_page > 0) { self.maxix_fx_catalog_page = 0; start_index = 0; }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;
    for (i = start_index; i < end_index; i++)
    {
        items[items.size] = self maxix_catalog_display_name(self.maxix_fx_targets[i]);
        self.maxix_fx_menu_map[self.maxix_fx_menu_map.size] = i;
    }
    if (self.maxix_fx_catalog_page > 0) { items[items.size] = "< PREVIOUS PAGE"; self.maxix_fx_menu_map[self.maxix_fx_menu_map.size] = -1; }
    if (end_index < total) { items[items.size] = "NEXT PAGE >"; self.maxix_fx_menu_map[self.maxix_fx_menu_map.size] = -2; }
    items[items.size] = "REFRESH CATALOG"; self.maxix_fx_menu_map[self.maxix_fx_menu_map.size] = -3;
    items[items.size] = "BACK"; self.maxix_fx_menu_map[self.maxix_fx_menu_map.size] = -4;
    return items;
}

maxix_build_audio_catalog_items()
{
    self maxix_ensure_asset_catalogs();
    self.maxix_audio_targets = level.maxix_audio_catalog;
    items = [];
    self.maxix_audio_menu_map = [];
    page_size = 6;
    total = self.maxix_audio_targets.size;
    start_index = self.maxix_audio_catalog_page * page_size;
    if (start_index >= total && self.maxix_audio_catalog_page > 0) { self.maxix_audio_catalog_page = 0; start_index = 0; }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;
    for (i = start_index; i < end_index; i++)
    {
        items[items.size] = self maxix_catalog_display_name(self.maxix_audio_targets[i]);
        self.maxix_audio_menu_map[self.maxix_audio_menu_map.size] = i;
    }
    if (self.maxix_audio_catalog_page > 0) { items[items.size] = "< PREVIOUS PAGE"; self.maxix_audio_menu_map[self.maxix_audio_menu_map.size] = -1; }
    if (end_index < total) { items[items.size] = "NEXT PAGE >"; self.maxix_audio_menu_map[self.maxix_audio_menu_map.size] = -2; }
    items[items.size] = "REFRESH CATALOG"; self.maxix_audio_menu_map[self.maxix_audio_menu_map.size] = -3;
    items[items.size] = "BACK"; self.maxix_audio_menu_map[self.maxix_audio_menu_map.size] = -4;
    return items;
}

maxix_play_catalog_fx(fx_name)
{
    if (!isDefined(fx_name) || fx_name == "") return;
    fx_handle = loadfx(fx_name);
    if (!isDefined(fx_handle))
    {
        self iPrintLn("^3[MAXIX]^7 FX asset unavailable in this build: " + fx_name);
        return;
    }
    forward = AnglesToForward(self GetPlayerAngles());
    fx_origin = self GetOrigin() + (forward * 96) + (0, 0, 16);
    PlayFX(fx_handle, fx_origin);
    self iPrintLn("^5[MAXIX FX]^7 " + fx_name);
}

maxix_play_catalog_sound(sound_alias)
{
    if (!isDefined(sound_alias) || sound_alias == "") return;
    self PlayLocalSound(sound_alias);
    self iPrintLn("^5[MAXIX AUDIO]^7 " + sound_alias);
}

maxix_get_dvar_groups()
{
    return ["AIM / AGENT", "BG / PHYSICS", "BOT", "CG / HUD", "UI / CLIENT", "GAMEPLAY", "GAMETYPES", "RENDERING", "VEHICLES", "AUDIO", "OTHER", "BACK"];
}

maxix_get_dvar_catalog(group_name)
{
    switch (group_name)
    {
        case "AIM / AGENT": return self maxix_get_dvar_group_aim_agent();
        case "BG / PHYSICS": return self maxix_get_dvar_group_bg_physics();
        case "BOT": return self maxix_get_dvar_group_bot();
        case "CG / HUD": return self maxix_get_dvar_group_cg_hud();
        case "UI / CLIENT": return self maxix_get_dvar_group_ui_client();
        case "GAMEPLAY": return self maxix_get_dvar_group_gameplay();
        case "GAMETYPES": return self maxix_get_dvar_group_gametypes();
        case "RENDERING": return self maxix_get_dvar_group_rendering();
        case "VEHICLES": return self maxix_get_dvar_group_vehicles();
        case "AUDIO": return self maxix_get_dvar_group_audio();
        case "OTHER": return self maxix_get_dvar_group_other();
    }
    return [];
}

maxix_get_dvar_group_aim_agent()
{
    return [
        "agent_jumpGravity", "agent_jumpSpeed", "agent_jumpWallGravity", "agent_jumpWallSpeed", "aim_autoaim_enabled",
        "aim_target_sentient_radius"
    ];
}

maxix_get_dvar_group_bg_physics()
{
    return [
        "bg_alienBulletExplRadius", "bg_bulletExplDmgFactor", "bg_bulletExplRadius", "bg_bunnyHopAuto", "bg_climbAnything",
        "bg_compassShowEnemies", "bg_disableBarrierClips", "bg_disableBarrierClipsClient", "bg_idleSwingSpeed", "bg_omnimovement",
        "bg_shieldHitEncodeHeightVM", "bg_shieldHitEncodeHeightWorld", "bg_shieldHitEncodeWidthVM", "bg_shieldHitEncodeWidthWorld", "bg_shock_lookControl",
        "bg_shock_lookControl_fadeTime", "bg_shock_lookControl_maxpitchspeed", "bg_shock_lookControl_maxyawspeed", "bg_shock_lookControl_mousesensitivityscale", "bg_shock_movement",
        "bg_shock_screenBlurBlendFadeTime", "bg_shock_screenBlurBlendTime", "bg_shock_screenFlashShotFadeTime", "bg_shock_screenFlashWhiteFadeTime", "bg_shock_screenType",
        "bg_shock_sound", "bg_shock_soundDryLevel", "bg_shock_soundEnd", "bg_shock_soundEndAbort", "bg_shock_soundFadeInTime",
        "bg_shock_soundFadeOutTime", "bg_shock_soundLoop", "bg_shock_soundLoopEndDelay", "bg_shock_soundLoopFadeTime", "bg_shock_soundLoopSilent",
        "bg_shock_soundModEndDelay", "bg_shock_soundRoomType", "bg_shock_soundWetLevel", "bg_shock_viewKickFadeTime", "bg_shock_viewKickPeriod",
        "bg_shock_viewKickRadius", "bg_shock_volume_aircraft", "bg_shock_volume_alarm", "bg_shock_volume_ambdist1", "bg_shock_volume_ambdist2",
        "bg_shock_volume_ambient", "bg_shock_volume_announcer", "bg_shock_volume_auto", "bg_shock_volume_auto2", "bg_shock_volume_auto2d",
        "bg_shock_volume_autodog", "bg_shock_volume_body", "bg_shock_volume_body2d", "bg_shock_volume_bulletflesh1", "bg_shock_volume_bulletflesh1npc",
        "bg_shock_volume_bulletflesh1npc_npc", "bg_shock_volume_bulletflesh2", "bg_shock_volume_bulletflesh2npc", "bg_shock_volume_bulletflesh2npc_npc", "bg_shock_volume_bulletimpact",
        "bg_shock_volume_bulletwhizbyin", "bg_shock_volume_bulletwhizbyout", "bg_shock_volume_effects1", "bg_shock_volume_effects2", "bg_shock_volume_effects2d1",
        "bg_shock_volume_effects2d2", "bg_shock_volume_effects2dlim", "bg_shock_volume_effects3", "bg_shock_volume_element", "bg_shock_volume_element2d",
        "bg_shock_volume_element_ext", "bg_shock_volume_element_int", "bg_shock_volume_element_lim", "bg_shock_volume_explosion1", "bg_shock_volume_explosion2",
        "bg_shock_volume_explosion3", "bg_shock_volume_explosion4", "bg_shock_volume_explosion5", "bg_shock_volume_explosiondist1", "bg_shock_volume_explosiondist2",
        "bg_shock_volume_explosiveimpact", "bg_shock_volume_foley_dog_mvmt", "bg_shock_volume_foley_dog_step", "bg_shock_volume_foley_npc_mvmt", "bg_shock_volume_foley_npc_step",
        "bg_shock_volume_foley_npc_weap", "bg_shock_volume_foley_plr_mvmt", "bg_shock_volume_foley_plr_step", "bg_shock_volume_foley_plr_step_unres", "bg_shock_volume_foley_plr_weap",
        "bg_shock_volume_hurt", "bg_shock_volume_item", "bg_shock_volume_local", "bg_shock_volume_local2", "bg_shock_volume_local3",
        "bg_shock_volume_menu", "bg_shock_volume_menulim1", "bg_shock_volume_menulim2", "bg_shock_volume_mission", "bg_shock_volume_missionfx",
        "bg_shock_volume_music", "bg_shock_volume_music_emitter", "bg_shock_volume_musicnopause", "bg_shock_volume_nonshock", "bg_shock_volume_nonshock2",
        "bg_shock_volume_norestrict", "bg_shock_volume_norestrict2d", "bg_shock_volume_physics", "bg_shock_volume_player1", "bg_shock_volume_player2",
        "bg_shock_volume_plr_weap_fire_2d", "bg_shock_volume_plr_weap_mech_2d", "bg_shock_volume_reload", "bg_shock_volume_reload2d", "bg_shock_volume_shellshock",
        "bg_shock_volume_vehicle", "bg_shock_volume_vehicle2d", "bg_shock_volume_vehiclelimited", "bg_shock_volume_voice", "bg_shock_volume_voice_dog",
        "bg_shock_volume_voice_dog_attack", "bg_shock_volume_voice_dog_dist", "bg_shock_volume_weapon", "bg_shock_volume_weapon2d", "bg_shock_volume_weapon_dist",
        "bg_shock_volume_weapon_drone", "bg_shock_volume_weapon_mid", "bg_surfacePenetration", "bg_swingSpeed", "bg_torsoSwingSpeed",
        "bg_underbarrelWeaponEnabled"
    ];
}

maxix_get_dvar_group_bot()
{
    return [
        "bot_AutoConnectDefault", "bot_DifficultyDefault"
    ];
}

maxix_get_dvar_group_cg_hud()
{
    return [
        "cg_airstrikeKillCamFarBlur", "cg_airstrikeKillCamFarBlurDist", "cg_airstrikeKillCamFarBlurStart", "cg_airstrikeKillCamFov", "cg_airstrikeKillCamNearBlur",
        "cg_airstrikeKillCamNearBlurEnd", "cg_airstrikeKillCamNearBlurStart", "cg_blood", "cg_brass", "cg_centertime",
        "cg_chatHeight", "cg_chatTime", "cg_ColorBlind_EnemyTeam", "cg_ColorBlind_MyParty", "cg_ColorBlind_MyTeam",
        "cg_connectionIconSize", "cg_constantSizeHeadIcons", "cg_crosshairAlpha", "cg_crosshairAlphaMin", "cg_crosshairDynamic",
        "cg_crosshairEnemyColor", "cg_crosshairVerticalOffset", "cg_cullBulletAngle", "cg_cullBullets", "cg_cursorHints",
        "cg_deadChatWithDead", "cg_deadChatWithTeam", "cg_deadHearAllLiving", "cg_deadHearTeamLiving", "cg_descriptiveText",
        "cg_draw2D", "cg_drawBreathHint", "cg_drawBuildName", "cg_drawCrosshair", "cg_drawCrosshairNames",
        "cg_drawCrosshairNamesPosX", "cg_drawCrosshairNamesPosY", "cg_drawDamageDirection", "cg_drawDamageFlash", "cg_drawEffectNum",
        "cg_drawFPS", "cg_drawFPSLabels", "cg_drawFriendlyHUDGrenades", "cg_drawFriendlyNames", "cg_drawFriendlyNamesAlways",
        "cg_drawGun", "cg_drawHealth", "cg_drawMantleHint", "cg_drawMaterial", "cg_drawpaused",
        "cg_drawPing", "cg_drawScriptUsage", "cg_drawSnapshot", "cg_drawSpectatorMessages", "cg_drawStatsSource",
        "cg_drawTalk", "cg_drawTechset", "cg_drawTurretCrosshair", "cg_drawViewpos", "cg_equipmentSounds",
        "cg_errordecay", "cg_everyoneHearsEveryone", "cg_explosiveKillCamBackDist", "cg_explosiveKillCamGroundBackDist", "cg_explosiveKillCamGroundUpDist",
        "cg_explosiveKillCamStopDecelDist", "cg_explosiveKillCamStopDist", "cg_explosiveKillCamUpDist", "cg_explosiveKillCamWallOutDist", "cg_explosiveKillCamWallSideDist",
        "cg_flashbangNameFadeIn", "cg_flashbangNameFadeOut", "cg_foliagesnd_alias", "cg_footsteps", "cg_footstepsSprint",
        "cg_fov", "cg_fovMin", "cg_fovScale", "cg_friendlyNameFadeIn", "cg_friendlyNameFadeOut",
        "cg_gameBoldMessageWidth", "cg_gameMessageWidth", "cg_gun_x", "cg_gun_y", "cg_gun_z",
        "cg_headIconMinScreenRadius", "cg_hearKillerTime", "cg_hearVictimEnabled", "cg_hearVictimTime", "cg_heliKillCamFarBlur",
        "cg_heliKillCamFarBlurDist", "cg_heliKillCamFarBlurStart", "cg_heliKillCamFov", "cg_heliKillCamNearBlur", "cg_heliKillCamNearBlurEnd",
        "cg_heliKillCamNearBlurStart", "cg_hintFadeTime", "cg_hudChatIntermissionPosition", "cg_hudChatPosition", "cg_hudDamageIconHeight",
        "cg_hudDamageIconInScope", "cg_hudDamageIconOffset", "cg_hudDamageIconTime", "cg_hudDamageIconWidth", "cg_hudGrenadeIconEnabledFlash",
        "cg_hudGrenadeIconHeight", "cg_hudGrenadeIconInScope", "cg_hudGrenadeIconMaxHeight", "cg_hudGrenadeIconMaxRangeFlash", "cg_hudGrenadeIconMaxRangeFrag",
        "cg_hudGrenadeIconOffset", "cg_hudGrenadeIconWidth", "cg_hudGrenadePointerHeight", "cg_hudGrenadePointerPivot", "cg_hudGrenadePointerPulseFreq",
        "cg_hudGrenadePointerPulseMax", "cg_hudGrenadePointerPulseMin", "cg_hudGrenadePointerWidth", "cg_hudlegacysplitscreenscale", "cg_hudLighting_basic_additiveLumOffset",
        "cg_hudLighting_basic_additiveLumScale", "cg_hudLighting_basic_additiveOffset", "cg_hudLighting_basic_additiveScale", "cg_hudLighting_basic_ambientLumOffset", "cg_hudLighting_basic_ambientLumScale",
        "cg_hudLighting_basic_ambientOffset", "cg_hudLighting_basic_ambientScale", "cg_hudLighting_basic_diffuseLumOffset", "cg_hudLighting_basic_diffuseLumScale", "cg_hudLighting_basic_diffuseOffset",
        "cg_hudLighting_basic_diffuseScale", "cg_hudLighting_basic_specExponent", "cg_hudLighting_basic_specLumOffset", "cg_hudLighting_basic_specLumScale", "cg_hudLighting_basic_specOffset",
        "cg_hudLighting_basic_specScale", "cg_hudLighting_blood_additiveLumOffset", "cg_hudLighting_blood_additiveLumScale", "cg_hudLighting_blood_additiveOffset", "cg_hudLighting_blood_additiveScale",
        "cg_hudLighting_blood_ambientLumOffset", "cg_hudLighting_blood_ambientLumScale", "cg_hudLighting_blood_ambientOffset", "cg_hudLighting_blood_ambientScale", "cg_hudLighting_blood_diffuseLumOffset",
        "cg_hudLighting_blood_diffuseLumScale", "cg_hudLighting_blood_diffuseOffset", "cg_hudLighting_blood_diffuseScale", "cg_hudLighting_blood_specExponent", "cg_hudLighting_blood_specLumOffset",
        "cg_hudLighting_blood_specLumScale", "cg_hudLighting_blood_specOffset", "cg_hudLighting_blood_specScale", "cg_hudLighting_fadeSharpness", "cg_hudMapBorderWidth",
        "cg_hudMapFriendlyHeight", "cg_hudMapFriendlyWidth", "cg_hudMapPlayerHeight", "cg_hudMapPlayerWidth", "cg_hudMapRadarLineThickness",
        "cg_hudObjectiveTextScale", "cg_hudProneY", "cg_hudSayPosition", "cg_hudSplitscreenCompassElementScale", "cg_hudsplitscreencompassscale",
        "cg_hudsplitscreenstancescale", "cg_hudStanceFlash", "cg_hudVotePosition", "cg_invalidCmdHintBlinkInterval", "cg_invalidCmdHintDuration",
        "cg_javelinKillCamCloseZDist", "cg_javelinKillCamDownDist", "cg_javelinKillCamFov", "cg_javelinKillCamLookLerpDist", "cg_javelinKillCamPassDist",
        "cg_javelinKillCamPassTime", "cg_javelinKillCamUpDist", "cg_killCamDefaultLerpTime", "cg_killCamTurretLerpTime", "cg_landingSounds",
        "cg_mapLocationSelectionCursorSpeed", "cg_marks_ents_player_only", "cg_minCullBulletDist", "cg_objectiveText", "cg_overheadIconSize",
        "cg_overheadNamesFarDist", "cg_overheadNamesFarScale", "cg_overheadNamesFont", "cg_overheadNamesGlow", "cg_overheadNamesMaxDist",
        "cg_overheadNamesNearDist", "cg_overheadNamesSize", "cg_overheadRankSize", "cg_remoteMissileKillCamBackDist", "cg_remoteMissileKillCamUpDist",
        "cg_rocketKillCamBackDist", "cg_rocketKillCamUpDist", "cg_scoreboardBannerHeight", "cg_scoreboardFont", "cg_scoreboardHeaderFontScale",
        "cg_scoreboardHeight", "cg_scoreboardItemHeight", "cg_scoreboardMyColor", "cg_scoreboardMyPartyColor", "cg_scoreboardPingGraph",
        "cg_scoreboardPingHeight", "cg_scoreboardPingText", "cg_scoreboardPingWidth", "cg_scoreboardRankFontScale", "cg_scoreboardScrollStep",
        "cg_scoreboardTextOffset", "cg_scoreboardWidth", "cg_ScoresPing_BgColor", "cg_ScoresPing_HighColor", "cg_ScoresPing_LowColor",
        "cg_ScoresPing_MedColor", "cg_scriptIconSize", "cg_showmiss", "cg_sprintMeterDisabledColor", "cg_sprintMeterEmptyColor",
        "cg_sprintMeterFullColor", "cg_subtitleMinTime", "cg_subtitleWidthStandard", "cg_subtitleWidthWidescreen", "cg_teamChatsOnly",
        "cg_TeamColor_Allies", "cg_TeamColor_Axis", "cg_TeamColor_EnemyTeam", "cg_TeamColor_Free", "cg_TeamColor_MyParty",
        "cg_TeamColor_MyTeam", "cg_TeamColor_Spectator", "cg_turretKillCamBackDist", "cg_turretKillCamFov", "cg_turretKillCamUpDist",
        "cg_turretRemoteKillCamBackDist", "cg_turretRemoteKillCamFov", "cg_turretRemoteKillCamUpDist", "cg_vectorFieldsForceUniform", "cg_viewVehicleInfluence",
        "cg_viewZSmoothingMax", "cg_viewZSmoothingMin", "cg_viewZSmoothingTime", "cg_voiceIconSize", "cg_waterSheeting_distortionScaleFactor",
        "cg_waterSheeting_magnitude", "cg_waterSheeting_radius", "cg_weapHitCullAngle", "cg_weapHitCullEnable", "cg_weaponCycleDelay",
        "cg_weaponHintsCoD1Style", "cg_weaponVisInterval", "cg_youInKillCamSize"
    ];
}

maxix_get_dvar_group_ui_client()
{
    return [
        "cl_anglespeedkey", "cl_bypassMouseInput", "cl_connectionAttempts", "cl_connectTimeout", "cl_demo_uploadfb",
        "cl_dirSelConvergenceTime", "cl_freelook", "cl_hudDrawsBehindUI", "cl_ingame", "cl_inhibit_stats_upload",
        "cl_lessprint", "cl_loadApexDLL", "cl_loadHairDLL", "cl_loadHBAODLL", "cl_loadNVMRDLL",
        "cl_loadNVPSMDLL", "cl_loadTXAADLL", "cl_maxpackets", "cl_maxPing", "cl_migrationTimeout",
        "cl_modifiedDebugPlacement", "cl_motdString", "cl_mouseAccel", "cl_noprint", "cl_packetdup",
        "cl_paused", "cl_pitchspeed", "cl_pushToTalk", "cl_rawInput", "cl_serverStatusResendTime",
        "cl_showmouserate", "cl_textChatEnabled", "cl_timeout", "cl_voice", "cl_yawspeed",
        "com_animCheck", "com_cinematicEndInWhite", "com_completionResolveCommand", "com_errorMessage", "com_errorResolveCommand",
        "com_filter_output", "com_maxfps", "com_maxFrameTime", "com_playerProfile", "com_recommendedSet",
        "compass", "compassClampIcons", "compassCoords", "compassECoordCutoff", "compassFriendlyHeight",
        "compassFriendlyWidth", "compassHideSansObjectivePointer", "compassHideVehicles", "compassMaxRange", "compassMinRadius",
        "compassMinRange", "compassObjectiveArrowHeight", "compassObjectiveArrowOffset", "compassObjectiveArrowRotateDist", "compassObjectiveArrowWidth",
        "compassObjectiveDetailDist", "compassObjectiveDrawLines", "compassObjectiveHeight", "compassObjectiveIconHeight", "compassObjectiveIconWidth",
        "compassObjectiveMaxHeight", "compassObjectiveMaxRange", "compassObjectiveMinAlpha", "compassObjectiveMinDistRange", "compassObjectiveMinHeight",
        "compassObjectiveNearbyDist", "compassObjectiveNumRings", "compassObjectiveRingSize", "compassObjectiveRingTime", "compassObjectiveTextHeight",
        "compassObjectiveTextScale", "compassObjectiveWidth", "compassPlayerHeight", "compassPlayerWidth", "compassPrototypeElevation",
        "compassPrototypeFiring", "compassRadarLineThickness", "compassRadarPingFadeTime", "compassRotation", "compassSize",
        "compassSoundPingFadeTime", "compassTickertapeStretch", "con_gameMsgWindow0FadeInTime", "con_gameMsgWindow0FadeOutTime", "con_gameMsgWindow0Filter",
        "con_gameMsgWindow0LineCount", "con_gameMsgWindow0MsgTime", "con_gameMsgWindow0ScrollTime", "con_gameMsgWindow0SplitscreenScale", "con_gameMsgWindow1FadeInTime",
        "con_gameMsgWindow1FadeOutTime", "con_gameMsgWindow1Filter", "con_gameMsgWindow1LineCount", "con_gameMsgWindow1MsgTime", "con_gameMsgWindow1ScrollTime",
        "con_gameMsgWindow1SplitscreenScale", "con_gameMsgWindow2FadeInTime", "con_gameMsgWindow2FadeOutTime", "con_gameMsgWindow2Filter", "con_gameMsgWindow2LineCount",
        "con_gameMsgWindow2MsgTime", "con_gameMsgWindow2ScrollTime", "con_gameMsgWindow2SplitscreenScale", "con_gameMsgWindow3FadeInTime", "con_gameMsgWindow3FadeOutTime",
        "con_gameMsgWindow3Filter", "con_gameMsgWindow3LineCount", "con_gameMsgWindow3MsgTime", "con_gameMsgWindow3ScrollTime", "con_gameMsgWindow3SplitscreenScale",
        "con_inputBoxColor", "con_inputCmdMatchColor", "con_inputDvarInactiveValueColor", "con_inputDvarMatchColor", "con_inputDvarValueColor",
        "con_inputHintBoxColor", "con_outputBarColor", "con_outputSliderColor", "con_outputWindowColor", "con_typewriterColorBase",
        "con_typewriterColorGlowCheckpoint", "con_typewriterColorGlowCompleted", "con_typewriterColorGlowFailed", "con_typewriterColorGlowUpdated", "con_typewriterDecayDuration",
        "con_typewriterDecayStartTime", "con_typewriterPrintSpeed", "in_mouse", "net_authPort", "net_ip",
        "net_masterServerPort", "net_noudp", "net_port", "net_socksEnabled", "net_socksPassword",
        "net_socksPort", "net_socksServer", "net_socksUsername", "sys_configSum", "sys_configureGHz",
        "sys_cpuGHz", "sys_cpuName", "sys_gpu", "sys_lockThreads", "sys_quitMigrateTime",
        "sys_smp_allowed", "sys_SSE", "sys_sysMB", "ui_ability_end_milliseconds", "ui_ability_recharging",
        "ui_ability_timer", "ui_ac130", "ui_ac130_105mm_ammo", "ui_ac130_25mm_ammo", "ui_ac130_40mm_ammo",
        "ui_ac130_coord1_posx", "ui_ac130_coord1_posy", "ui_ac130_coord1_posz", "ui_ac130_coord2_posx", "ui_ac130_coord2_posy",
        "ui_ac130_coord2_posz", "ui_ac130_coord3_posx", "ui_ac130_coord3_posy", "ui_ac130_coord3_posz", "ui_ac130_darken",
        "ui_ac130_thermal", "ui_ac130_use_time", "ui_ac130_weapon", "ui_ac130usetime", "ui_activeAbility_name",
        "ui_adrenaline", "ui_allow_classchange", "ui_allow_controlschange", "ui_allow_teamchange", "ui_allowvote",
        "ui_altscene", "ui_autodetectGamepad", "ui_autodetectGamepadDone", "ui_bigFont", "ui_borderLowLightScale",
        "ui_browserFriendlyfire", "ui_browserKillcam", "ui_browserMod", "ui_browserShowDedicated", "ui_browserShowEmpty",
        "ui_browserShowFull", "ui_browserShowPassword", "ui_browserShowPure", "ui_buildLocation", "ui_buildSize",
        "ui_challenge_1_ref", "ui_challenge_2_ref", "ui_challenge_3_ref", "ui_challenge_4_ref", "ui_challenge_5_ref",
        "ui_challenge_6_ref", "ui_challenge_7_ref", "ui_changeclass_menu_open", "ui_changeteam_menu_open", "ui_cinematicsTimestamp",
        "ui_class_menu_open", "ui_connectScreenTextGlowColor", "ui_contextualMenuLocation", "ui_controls_menu_open", "ui_currentFeederMapIndex",
        "ui_currentMap", "ui_customClassName", "ui_customModeEditName", "ui_customModeName", "ui_danger_team",
        "ui_debugMode", "ui_disableInGameStore", "ui_disableTokenRedemption", "ui_drawCrosshair", "ui_editSquadMemberIndex",
        "ui_extraBigFont", "ui_eyes_on_end_milliseconds", "ui_friendlyfire", "ui_game_state", "ui_gametype",
        "ui_halftime", "ui_hitloc_0", "ui_hitloc_1", "ui_hitloc_2", "ui_hitloc_3",
        "ui_hitloc_4", "ui_hitloc_5", "ui_hitloc_damage_0", "ui_hitloc_damage_1", "ui_hitloc_damage_2",
        "ui_hitloc_damage_3", "ui_hitloc_damage_4", "ui_hitloc_damage_5", "ui_hud_hardcore", "ui_hud_obituaries",
        "ui_hud_showobjicons", "ui_inactiveBaseColor", "ui_inactivePartyColor", "ui_inhostmigration", "ui_joinGametype",
        "ui_juiced_end_milliseconds", "ui_killstreak_show_selections", "ui_killstreak_show_selections_icon_1", "ui_killstreak_show_selections_icon_2", "ui_killstreak_show_selections_icon_3",
        "ui_mapname", "ui_mapvote_entrya_gametype", "ui_mapvote_entrya_mapname", "ui_mapvote_entryb_gametype", "ui_mapvote_entryb_mapname",
        "ui_maxclients", "ui_missingMapName", "ui_mousePitch", "ui_multiplayer", "ui_myPartyColor",
        "ui_netGametype", "ui_netGametypeName", "ui_netSource", "ui_numteams", "ui_oldmapname",
        "ui_onlineRequired", "ui_opensummary", "ui_override_halftime", "ui_overtime", "ui_partyFull",
        "ui_passiveAbility_name", "ui_player_blue_eggs", "ui_player_green_eggs", "ui_player_money", "ui_player_perks",
        "ui_player_purple_eggs", "ui_player_red_eggs", "ui_player_weap1", "ui_player_weap2", "ui_player_yellow_eggs",
        "ui_playerPartyColor", "ui_playlistActionButtonAlpha", "ui_playlistCategoryDisabledColor", "ui_playlistCategoryEnabledColor", "ui_playlistPopulationRefreshTime",
        "ui_promotion", "ui_reaper_ammocount", "ui_reaper_targetdistance", "ui_regen_faster_end_milliseconds", "ui_remoteTankUseTime",
        "ui_scorelimit", "ui_selectedFeederMap", "ui_serverStatusTimeOut", "ui_showBranding", "ui_showDLCMaps",
        "ui_showInfo", "ui_showList", "ui_showmap", "ui_showMenuOnly", "ui_showMinimap",
        "ui_sliderSteps", "ui_smallFont", "ui_squad_mode", "ui_textScrollFadeTime", "ui_textScrollPauseEnd",
        "ui_textScrollPauseStart", "ui_textScrollSpeed", "ui_timelimit"
    ];
}

maxix_get_dvar_group_gameplay()
{
    return [
        "g_allowvote", "g_banIPs", "g_clonePlayerMaxVelocity", "g_deadChat", "g_dropForwardSpeed",
        "g_dropHorzSpeedRand", "g_dropUpSpeedBase", "g_dropUpSpeedRand", "g_dumpScripts", "g_dumpStringTables",
        "g_earthquakeEnable", "g_enableElevators", "g_fogColorIntensityReadOnly", "g_fogColorReadOnly", "g_fogHalfDistReadOnly",
        "g_fogMaxOpacityReadOnly", "g_fogStartDistReadOnly", "g_friendlyfireDist", "g_friendlyNameDist", "g_gametype",
        "g_giveAll", "g_gravity", "g_hardcore", "g_inactivity", "g_keyboarduseholdtime",
        "g_knockback", "g_listEntity", "g_log", "g_mantleBlockTimeBuffer", "g_maxDroppedWeapons",
        "g_minGrenadeDamageSpeed", "g_password", "g_playerCollision", "g_playerCollisionEjectSpeed", "g_playerEjection",
        "g_rocketPushbackScale", "g_ScoresColor_Allies", "g_ScoresColor_Axis", "g_ScoresColor_EnemyTeam", "g_ScoresColor_Free",
        "g_ScoresColor_MyParty", "g_ScoresColor_MyTeam", "g_ScoresColor_Spectator", "g_scriptMainMenu", "g_speed",
        "g_sunFogBeginFadeAngleReadOnly", "g_sunFogColorIntensityReadOnly", "g_sunFogColorReadOnly", "g_sunFogDirReadOnly", "g_sunFogEnabledReadOnly",
        "g_sunFogEndFadeAngleReadOnly", "g_sunFogScaleReadOnly", "g_TeamIcon_Allies", "g_TeamIcon_Axis", "g_TeamIcon_EnemyAllies",
        "g_TeamIcon_EnemyAxis", "g_TeamIcon_Free", "g_TeamIcon_MyAllies", "g_TeamIcon_MyAxis", "g_TeamIcon_Spectator",
        "g_TeamName_Allies", "g_TeamName_Axis", "g_TeamTitleColor_EnemyTeam", "g_TeamTitleColor_MyTeam", "g_TeamTitleColor_Spectator",
        "g_useholdspawndelay", "g_useholdtime", "g_voiceChatTalkingDuration", "match_making_telemetry_chance", "party_aliensUseDedicatedServer",
        "party_alternateMapVoteStatus", "party_dlc_only_intended_mappacks", "party_firstSubpartyIndex", "party_followPartyHostOutOfGames", "party_gamesize",
        "party_gametype", "party_inactiveHeartbeatPeriod", "party_initial_dlc_search_timer", "party_IsLocalClientSelected", "party_joinInProgressPingBias",
        "party_kickplayerquestion", "party_listFocus", "party_lobbyPlayerCount", "party_mapname", "party_mapvote_entrya_mapname",
        "party_mapvote_entryb_mapname", "party_matchedPlayerCount", "party_maxplayers", "party_maxPrivatePartyPlayers", "party_maxTeamDiff",
        "party_membersMissingMapPack", "party_minLobbyTime", "party_minplayers", "party_nextMapVoteStatus", "party_oneSlotOpenPingBias",
        "party_over25FullPingBias", "party_over50FullPingBias", "party_over75FullPingBias", "party_partyPlayerCount", "party_partyPlayerCountNum",
        "party_playervisible", "party_resume_dlc_search_timer", "party_search_for_dlc_content", "party_selectedIndex", "party_selectedIndexChangedTime",
        "party_statusString", "party_teambased", "party_teamsVisible", "party_timer", "session_immediateDeleteTinySessions",
        "session_modify_retry_on_failure", "session_nonblocking", "sv_allowClientConsole", "sv_allowedClan1", "sv_allowedClan2",
        "sv_archiveClientsPositions", "sv_botsAutoJoin", "sv_cheats", "sv_checkMinPlayers", "sv_clientArchive",
        "sv_connectTimeout", "sv_cumulThinkTime", "sv_error_on_baseline_failure", "sv_hostname", "sv_hugeSnapshotDelay",
        "sv_hugeSnapshotSize", "sv_kickBanTime", "sv_local_client_snapshot_msec", "sv_maxclients", "sv_minPingClamp",
        "sv_network_fps", "sv_paused", "sv_privateClients", "sv_privateClientsForClients", "sv_privatePassword",
        "sv_reconnectlimit", "sv_rejoinTimeout", "sv_remote_client_snapshot_msec", "sv_running", "sv_sayName",
        "sv_showAverageBPS", "sv_testValue", "sv_timeout", "sv_trackFrameMsecThreshold", "sv_useExtraCompress",
        "sv_zlib_threshold", "sv_zombietime"
    ];
}

maxix_get_dvar_group_gametypes()
{
    return [
        "scr_aliens_casual", "scr_aliens_hardcore", "scr_aliens_infinite", "scr_aliens_maxagents", "scr_aliens_numlives",
        "scr_aliens_playerrespawndelay", "scr_aliens_promode", "scr_aliens_ricochet", "scr_aliens_roundlimit", "scr_aliens_scorelimit",
        "scr_aliens_timelimit", "scr_aliens_waverespawndelay", "scr_aliens_winlimit", "scr_aliens_xpscale", "scr_altBlitzSpawns",
        "scr_altFFASpawns", "scr_anchorSpawns", "scr_blitz_numlives", "scr_blitz_playerrespawndelay", "scr_blitz_promode",
        "scr_blitz_roundlimit", "scr_blitz_roundswitch", "scr_blitz_scoredelay", "scr_blitz_scorelimit", "scr_blitz_timelimit",
        "scr_blitz_waverespawndelay", "scr_blitz_winlimit", "scr_chaos_mode", "scr_conf_numlives", "scr_conf_playerrespawndelay",
        "scr_conf_promode", "scr_conf_roundlimit", "scr_conf_scorelimit", "scr_conf_timelimit", "scr_conf_waverespawndelay",
        "scr_conf_winlimit", "scr_cranked_numlives", "scr_cranked_playerrespawndelay", "scr_cranked_promode", "scr_cranked_roundlimit",
        "scr_cranked_scorelimit", "scr_cranked_scorelimit_ffa", "scr_cranked_teambased", "scr_cranked_timelimit", "scr_cranked_waverespawndelay",
        "scr_cranked_winlimit", "scr_default_maxagents", "scr_defcon", "scr_diehard", "scr_disableClientSpawnTraces",
        "scr_dm_numlives", "scr_dm_playerrespawndelay", "scr_dm_promode", "scr_dm_roundlimit", "scr_dm_scorelimit",
        "scr_dm_timelimit", "scr_dm_waverespawndelay", "scr_dm_winlimit", "scr_dom_numlives", "scr_dom_playerrespawndelay",
        "scr_dom_promode", "scr_dom_roundlimit", "scr_dom_scorelimit", "scr_dom_timelimit", "scr_dom_waverespawndelay",
        "scr_dom_winlimit", "scr_explBulletMod", "scr_frontlineSpawns", "scr_game_allowkillcam", "scr_game_deathpointloss",
        "scr_game_forceuav", "scr_game_graceperiod", "scr_game_hardpoints", "scr_game_killstreakdelay", "scr_game_onlyheadshots",
        "scr_game_perks", "scr_game_spectatetype", "scr_game_suicidepointloss", "scr_gameended", "scr_grind_numlives",
        "scr_grind_playerrespawndelay", "scr_grind_promode", "scr_grind_roundlimit", "scr_grind_scorelimit", "scr_grind_timelimit",
        "scr_grind_waverespawndelay", "scr_grind_winlimit", "scr_grnd_dropTime", "scr_grnd_numlives", "scr_grnd_playerrespawndelay",
        "scr_grnd_promode", "scr_grnd_roundlimit", "scr_grnd_scorelimit", "scr_grnd_timelimit", "scr_grnd_waverespawndelay",
        "scr_grnd_winlimit", "scr_grnd_zoneSwitchTime", "scr_gun_scorelimit", "scr_gun_winlimit", "scr_hardcore",
        "scr_hardpoint_allowartillery", "scr_hardpoint_allowhelicopter", "scr_hardpoint_allowuav", "scr_horde_difficulty", "scr_horde_maxagents",
        "scr_horde_numlives", "scr_horde_playerrespawndelay", "scr_horde_promode", "scr_horde_roundlimit", "scr_horde_scorelimit",
        "scr_horde_timelimit", "scr_horde_waverespawndelay", "scr_horde_winlimit", "scr_infect_numlives", "scr_infect_playerrespawndelay",
        "scr_infect_promode", "scr_infect_roundlimit", "scr_infect_timelimit", "scr_infect_waverespawndelay", "scr_infect_winlimit",
        "scr_maxPerPlayerExplosives", "scr_mugger_numlives", "scr_mugger_playerrespawndelay", "scr_mugger_promode", "scr_mugger_roundlimit",
        "scr_mugger_scorelimit", "scr_mugger_timelimit", "scr_mugger_waverespawndelay", "scr_mugger_winlimit", "scr_nukeCancelMode",
        "scr_nukeTimer", "scr_objectivetext", "scr_oldschool", "scr_patientZero", "scr_player_forcerespawn",
        "scr_player_healthregentime", "scr_player_maxhealth", "scr_player_numlives", "scr_player_respawndelay", "scr_player_sprinttime",
        "scr_player_suicidespawndelay", "scr_playlist_type", "scr_RequiredMapAspectratio", "scr_restxp_cap", "scr_restxp_enable",
        "scr_restxp_levelsPerDay", "scr_restxp_minRestTime", "scr_restxp_restedAwardScale", "scr_restxp_timescale", "scr_riotShieldXPBullets",
        "scr_sd_bombtimer", "scr_sd_defusetime", "scr_sd_multibomb", "scr_sd_numlives", "scr_sd_planttime",
        "scr_sd_playerrespawndelay", "scr_sd_promode", "scr_sd_roundlimit", "scr_sd_roundswitch", "scr_sd_scorelimit",
        "scr_sd_timelimit", "scr_sd_waverespawndelay", "scr_sd_winlimit", "scr_siege_caprate", "scr_siege_numlives",
        "scr_siege_playerrespawndelay", "scr_siege_precap", "scr_siege_promode", "scr_siege_roundlimit", "scr_siege_roundswitch",
        "scr_siege_rushtimer", "scr_siege_rushtimeramount", "scr_siege_scorelimit", "scr_siege_timelimit", "scr_siege_waverespawndelay",
        "scr_siege_winlimit", "scr_sotf_crateamount", "scr_sotf_crategunamount", "scr_sotf_cratetimer", "scr_sotf_ffa_crateamount",
        "scr_sotf_ffa_crategunamount", "scr_sotf_ffa_cratetimer", "scr_sotf_ffa_numlives", "scr_sotf_ffa_playerrespawndelay", "scr_sotf_ffa_promode",
        "scr_sotf_ffa_roundlimit", "scr_sotf_ffa_scorelimit", "scr_sotf_ffa_timelimit", "scr_sotf_ffa_waverespawndelay", "scr_sotf_ffa_winlimit",
        "scr_sotf_numlives", "scr_sotf_playerrespawndelay", "scr_sotf_promode", "scr_sotf_roundlimit", "scr_sotf_scorelimit",
        "scr_sotf_timelimit", "scr_sotf_waverespawndelay", "scr_sotf_winlimit", "scr_sr_bombtimer", "scr_sr_defusetime",
        "scr_sr_multibomb", "scr_sr_numlives", "scr_sr_planttime", "scr_sr_playerrespawndelay", "scr_sr_promode",
        "scr_sr_roundlimit", "scr_sr_roundswitch", "scr_sr_scorelimit", "scr_sr_timelimit", "scr_sr_waverespawndelay",
        "scr_sr_winlimit", "scr_team_fftype", "scr_team_kickteamkillers", "scr_team_respawntime", "scr_team_teamkillpointloss",
        "scr_team_teamkillspawndelay", "scr_thirdPerson", "scr_tispawndelay", "scr_trackPlayerAbilities", "scr_war_halftime",
        "scr_war_numlives", "scr_war_playerrespawndelay", "scr_war_promode", "scr_war_roundlimit", "scr_war_roundswitch",
        "scr_war_scorelimit", "scr_war_timelimit", "scr_war_waverespawndelay", "scr_war_winlimit", "scr_xpscale"
    ];
}

maxix_get_dvar_group_rendering()
{
    return [
        "r_aaMode", "r_adaptiveSubdiv", "r_adaptiveSubdivBaseFactor", "r_adaptiveSubdivPatchFactor", "r_altModelLightingUpdate",
        "r_amdGPU", "r_amdGPUVideoMemoryScale", "r_apex_turbulence", "r_apexTurbulence_LOD_MaxDist", "r_apexTurbulence_LOD_MinDist",
        "r_apexTurbulence_LOD_MinPercent", "r_artUseTweaks", "r_aspectRatio", "r_aspectRatioCustom", "r_asyncCompute",
        "r_atlasAnimFPS", "r_autopriority", "r_blacklevel", "r_blur", "r_brightness",
        "r_cacheModelLighting", "r_cacheSModelLighting", "r_cc_contrastPow1", "r_cc_contrastPow2", "r_cc_contrastScale1",
        "r_cc_contrastScale2", "r_cc_desaturation1", "r_cc_desaturation2", "r_cc_lerp1", "r_cc_lerp2",
        "r_cc_mode", "r_cc_toneBias1", "r_cc_toneBias2", "r_charLightAmbient", "r_charLightAmbient_NG",
        "r_clampLodScale", "r_clear", "r_clearColor", "r_clearColor2", "r_cmdbuf_worker",
        "r_colorGradingEnable", "r_colorMap", "r_combinePostOpaqueFx", "r_contrast", "r_debugLineWidth",
        "r_defaultPatchCount", "r_depthPrepass", "r_desaturation", "r_detailMap", "r_diffuseColorScale",
        "r_displacementMap", "r_displacementPatchCount", "r_displayMaxHeight", "r_displayMaxWidth", "r_displayMode",
        "r_displayRefresh", "r_distortion", "r_dlightLimit", "r_dof_bias", "r_dof_enable",
        "r_dof_farBlur", "r_dof_farEnd", "r_dof_farStart", "r_dof_hq", "r_dof_nearBlur",
        "r_dof_nearEnd", "r_dof_nearStart", "r_dof_tweak", "r_dof_viewModelEnd", "r_dof_viewModelStart",
        "r_drawSun", "r_drawWater", "r_elevatedPriority", "r_envMapExponent", "r_envMapMaxIntensity",
        "r_envMapMinIntensity", "r_envMapOverride", "r_envMapSunIntensity", "r_fastModelPrimaryLightCheck", "r_fastModelPrimaryLightLink",
        "r_filmAltShader", "r_filmTweakBrightness", "r_filmTweakContrast", "r_filmTweakDarkTint", "r_filmTweakDesaturation",
        "r_filmTweakDesaturationDark", "r_filmTweakEnable", "r_filmTweakInvert", "r_filmTweakLightTint", "r_filmTweakMediumTint",
        "r_filmUseTweaks", "r_flushAfterExecute", "r_fog", "r_fog_depthhack_scale", "r_forceLetterbox4x3",
        "r_forceLod", "r_fullbright", "r_fur_shader", "r_fxaaSubpixel", "r_FXAverageColorFunc",
        "r_glare_amountMin", "r_glare_enable", "r_glare_mergeWithBloom", "r_glare_mirrorAmount", "r_glare_mirrorEnd",
        "r_glare_mirrorPower", "r_glare_mirrorStart", "r_glare_normalAmount", "r_glare_normalEnd", "r_glare_normalPower",
        "r_glare_normalStart", "r_glare_useTweaks", "r_globalGenericMaterialScale", "r_glow_allowed", "r_glow_allowed_script_forced",
        "r_hbaoBias", "r_hbaoBlurEnable", "r_hbaoBlurSharpness", "r_hbaoCoarseAO", "r_hbaoDebug",
        "r_hbaoDetailAO", "r_hbaoPowerExponent", "r_hbaoRadius", "r_hbaoSceneScale", "r_hbaoStrengthBlend",
        "r_hbaoStrengthFixed", "r_hbaoStrengthScale", "r_hbaoUseScriptScale", "r_hdrColorizationBeforeEmissive", "r_hdrSkyColorTint",
        "r_hdrSkyIntensity", "r_hdrSkyIntensityUseTweaks", "r_heroLighting", "r_highLodDist", "r_hudOutlineAlpha0",
        "r_hudOutlineAlpha1", "r_hudOutlineCurvyBlurRadius", "r_hudOutlineCurvyDarkenScale", "r_hudOutlineCurvyDepth", "r_hudOutlineCurvyLumScale",
        "r_hudOutlineCurvyWhen", "r_hudOutlineCurvyWidth", "r_hudOutlineEnable", "r_hudOutlineHaloBlurRadius", "r_hudOutlineHaloDarkenScale",
        "r_hudOutlineHaloLumScale", "r_hudOutlineHaloWhen", "r_hudOutlinePostMode", "r_hudOutlineWhen", "r_hudOutlineWidth",
        "r_ignore", "r_ignoref", "r_imageQuality", "r_lateAllocParamCacheAllowed", "r_lateAllocParamCacheDefault",
        "r_lateAllocParamCacheDisplacement", "r_lateAllocParamCacheSubdiv", "r_letterbox4x3", "r_lightCacheLessFrequentMaxDistance", "r_lightCacheLessFrequentPeriod",
        "r_lightGridContrast", "r_lightGridEnableTweaks", "r_lightGridIntensity", "r_lightGridSHBands", "r_lightGridUseTweakedValues",
        "r_lightMap", "r_litSurfaceHDRScalar", "r_loadForRenderer", "r_lockPvs", "r_lod4Dist",
        "r_lod5Dist", "r_lodBiasRigid", "r_lodBiasSkinned", "r_lodScaleRigid", "r_lodScaleSkinned",
        "r_lowestLodDist", "r_lowLodDist", "r_materialBloomDesaturation", "r_materialBloomHQDesaturation", "r_materialBloomHQEnable",
        "r_materialBloomHQFalloffScale1", "r_materialBloomHQFalloffScale2", "r_materialBloomHQFalloffWeight1", "r_materialBloomHQFalloffWeight2", "r_materialBloomHQGamma",
        "r_materialBloomHQHaziness", "r_materialBloomHQRadius", "r_materialBloomHQScriptMasterEnable", "r_materialBloomHQSensitivity", "r_materialBloomIntensity",
        "r_materialBloomLuminanceCutoff", "r_materialBloomPinch", "r_materialBloomRadius", "r_materialBloomUseTweaks", "r_mbCameraRotationInfluence",
        "r_mbCameraTranslationInfluence", "r_mbEnable", "r_mbEnableA", "r_mbFastEnable", "r_mbFastEnableA",
        "r_mbFastPreset", "r_mbModelVelocityScalar", "r_mbPostfxMaxNumSamples", "r_mbStaticVelocityScalar", "r_mbViewModelEnable",
        "r_mbViewModelVelocityScalar", "r_mediumLodDist", "r_mode", "r_monitor", "r_msaaEnable",
        "r_msaaResolveMode", "r_multiGPU", "r_normalMap", "r_nvidiaGPU", "r_nvidiaGPUCount",
        "r_offchipTessellationAllowed", "r_offchipTessellationTfThreshold", "r_offchipTessellationWaveThreshold", "r_omitUnusedRenderTargets", "r_outdoor",
        "r_outdoorFeather", "r_patchCountAllowed", "r_picmip", "r_picmip_bump", "r_picmip_manual",
        "r_picmip_spec", "r_picmip_water", "r_polygonOffsetBias", "r_polygonOffsetClamp", "r_polygonOffsetScale",
        "r_portalBevels", "r_portalBevelsOnly", "r_portalMinClipArea", "r_portalMinRecurseDepth", "r_portalWalkLimit",
        "r_postAA", "r_postfxMacroclutEnable", "r_postfxMacroclutWorker", "r_predatorAllyBrightness", "r_predatorAllyContrast",
        "r_predatorAllyHueRot", "r_predatorAllyOutputColorBias", "r_predatorAllyOutputColorScale", "r_predatorAllyPostBrightness", "r_predatorAllyPostContrast",
        "r_predatorAllyPosterHardness", "r_predatorAllySaturation", "r_predatorColdBrightness", "r_predatorColdContrast", "r_predatorColdCycleFreq",
        "r_predatorColdCycleMax", "r_predatorColdCycleMin", "r_predatorColdCyclePhase", "r_predatorColdHueRot", "r_predatorColdOutputColorBias",
        "r_predatorColdOutputColorScale", "r_predatorColdPostBrightness", "r_predatorColdPostContrast", "r_predatorColdPosterBias", "r_predatorColdPosterBiasSpeed",
        "r_predatorColdPosterColorCount", "r_predatorColdPosterHardness", "r_predatorColdSaturation", "r_predatorDisable", "r_predatorEnemyBrightness",
        "r_predatorEnemyContrast", "r_predatorEnemyHueRot", "r_predatorEnemyOutputColorBias", "r_predatorEnemyOutputColorScale", "r_predatorEnemyPostBrightness",
        "r_predatorEnemyPostContrast", "r_predatorEnemyPosterHardness", "r_predatorEnemySaturation", "r_predatorForce", "r_predatorHotCycleFreq",
        "r_predatorHotCycleMax", "r_predatorHotCycleMin", "r_predatorHotCyclePhase", "r_predatorHotPosterBias", "r_predatorHotPosterBiasSpeed",
        "r_predatorHotPosterColorCount", "r_preloadShaders", "r_primaryLightTweakDiffuseStrength", "r_primaryLightTweakDiffuseStrength_NG", "r_primaryLightTweakSpecularStrength",
        "r_primaryLightTweakSpecularStrength_NG", "r_primaryLightUseTweaks", "r_primaryLightUseTweaks_NG", "r_reactiveMotionActorRadius", "r_reactiveMotionActorVelocityMax",
        "r_reactiveMotionEffectorStrengthScale", "r_reactiveMotionHelicopterLimit", "r_reactiveMotionHelicopterRadius", "r_reactiveMotionHelicopterStrength", "r_reactiveMotionPlayerHeightAdjust",
        "r_reactiveMotionPlayerRadius", "r_reactiveMotionVelocityTailScale", "r_reactiveMotionWindAmplitudeScale", "r_reactiveMotionWindAreaScale", "r_reactiveMotionWindDir",
        "r_reactiveMotionWindFrequencyScale", "r_reactiveMotionWindStrength", "r_reactiveTurbulenceEnable", "r_reactiveTurbulenceVelocityClamp", "r_rendererInUse",
        "r_rimLight0Color", "r_rimLight0Heading", "r_rimLight0Pitch", "r_rimLightBias", "r_rimLightDiffuseIntensity",
        "r_rimLightPower", "r_rimLightSpecIntensity", "r_rimLightUseTweaks", "r_scaleViewport", "r_showBlurScene",
        "r_showBlurSceneScissor", "r_showCharacterSceneTexture", "r_showLightGrid", "r_showMissingLightGrid", "r_showModelLightingLowWaterMark",
        "r_showPIPTexture", "r_showPortals", "r_showPortalsOverview", "r_showReflectionProbeSelection", "r_singleCell",
        "r_SkinnedCacheSize", "r_SkinnedCacheThreshold", "r_skipPvs", "r_sky_fog_intensity", "r_sky_fog_max_angle",
        "r_sky_fog_min_angle", "r_skyFogUseTweaks", "r_smaaThreshold", "r_smodelInstancedRenderer", "r_smodelInstancedThreshold",
        "r_smp_backend", "r_smp_worker", "r_smp_worker_thread0", "r_smp_worker_thread1", "r_smp_worker_thread2",
        "r_smp_worker_thread3", "r_smp_worker_thread4", "r_smp_worker_thread5", "r_smp_worker_thread6", "r_smp_worker_thread7",
        "r_specularColorScale", "r_specularMap", "r_spotLightEntityShadows", "r_spotLightShadows", "r_ssao",
        "r_ssaoBlurSharpness", "r_ssaoBlurStep", "r_ssaoDepthScale", "r_ssaoDepthScaleViewModel", "r_ssaoDiminish",
        "r_ssaoFadeDepth", "r_ssaoGapFalloff", "r_ssaoGradientFalloff", "r_ssaoMinPixelWidth", "r_ssaoPower",
        "r_ssaoRejectDepth", "r_ssaoScriptScale", "r_ssaoStrength", "r_ssaoUseScriptScale", "r_ssaoUseTweaks",
        "r_ssaoWidth", "r_sse_skinning", "r_ssrFadeInDuration", "r_ssrPositionCorrection", "r_subdiv",
        "r_subdivLimit", "r_subdivPatchCount", "r_subdomainLimit", "r_subdomainScale", "r_subwindow",
        "r_sun_from_dvars", "r_sun_fx_position", "r_sunblind_fadein", "r_sunblind_fadeout", "r_sunblind_max_angle",
        "r_sunblind_max_darken", "r_sunblind_min_angle", "r_sunflare_fadein", "r_sunflare_fadeout", "r_sunflare_max_alpha",
        "r_sunflare_max_angle", "r_sunflare_max_size", "r_sunflare_min_angle", "r_sunflare_min_size", "r_sunflare_shader",
        "r_sunglare_fadein", "r_sunglare_fadeout", "r_sunglare_max_angle", "r_sunglare_max_lighten", "r_sunglare_min_angle",
        "r_sunshadowmap_cmdbuf_worker", "r_sunsprite_shader", "r_sunsprite_size", "r_surfaceHDRScalarUseTweaks", "r_tessellation",
        "r_tessellationCutoffDistance", "r_tessellationCutoffDistanceBase", "r_tessellationCutoffFalloff", "r_tessellationCutoffFalloffBase", "r_tessellationEyeScale",
        "r_tessellationFactor", "r_tessellationHeightAuto", "r_tessellationHeightScale", "r_tessellationHybrid", "r_tessellationLodBias",
        "r_texFilterAnisoMax", "r_texFilterAnisoMin", "r_texFilterDisable", "r_texFilterMipBias", "r_texFilterMipMode",
        "r_texFilterProbeBilinear", "r_texShowMipMode", "r_thermalColorOffset", "r_thermalColorScale", "r_thermalDetailScale",
        "r_thermalFadeColor", "r_thermalFadeControl", "r_thermalFadeMax", "r_thermalFadeMin", "r_txaa",
        "r_txaaDebug", "r_txaaDepthRange", "r_txaaLimitPixels1", "r_txaaLimitPixels2", "r_umbra",
        "r_umbraAccurateOcclusionThreshold", "r_umbraDistanceReference", "r_umbraExclusive", "r_umbraQueryParts", "r_umbraShadowCasters",
        "r_umbraUseDpvsCullDist", "r_unlitSurfaceHDRScalar", "r_useComputeSkinning", "r_useLayeredMaterials", "r_usePrebuiltSpotShadow",
        "r_usePrebuiltSunShadow", "r_useShadowGeomOpt", "r_vc_makelog", "r_vc_showlog", "r_viewModelLightAmbient",
        "r_viewModelLightAmbient_NG", "r_viewModelPrimaryLightTweakDiffuseStrength", "r_viewModelPrimaryLightTweakDiffuseStrength_NG", "r_viewModelPrimaryLightTweakSpecularStrength", "r_viewModelPrimaryLightTweakSpecularStrength_NG",
        "r_viewModelPrimaryLightUseTweaks", "r_viewModelPrimaryLightUseTweaks_NG", "r_volumeLightScatter", "r_volumeLightScatterAngularAtten", "r_volumeLightScatterBackgroundDistance",
        "r_volumeLightScatterColor", "r_volumeLightScatterDepthAttenFar", "r_volumeLightScatterDepthAttenNear", "r_volumeLightScatterLinearAtten", "r_volumeLightScatterQuadraticAtten",
        "r_volumeLightScatterUseTweaks", "r_vsync", "r_warningRepeatDelay", "r_zfar", "r_znear"
    ];
}

maxix_get_dvar_group_vehicles()
{
    return [
        "veh_aiOverSteerScale", "veh_boneControllerLodDist"
    ];
}

maxix_get_dvar_group_audio()
{
    return [
        "snd_cinematicVolumeScale", "snd_dopplerAuditionEnable", "snd_dopplerBaseSpeedOfSound", "snd_dopplerEnable", "snd_dopplerPitchMax",
        "snd_dopplerPitchMin", "snd_dopplerPlayerVelocityScale", "snd_dopplerSmoothing", "snd_draw3D", "snd_drawInfo",
        "snd_enable2D", "snd_enable3D", "snd_enableEq", "snd_enableReverb", "snd_enableStream",
        "snd_errorOnMissing", "snd_levelFadeTime", "snd_loadFadeTime", "snd_newWhizby", "snd_occlusionDelay",
        "snd_occlusionLerpTime", "snd_omnidirectionalPercentage", "snd_slaveFadeTime", "snd_touchStreamFilesOnLoad", "snd_useHardOuterEntchannelPriorities",
        "snd_volume"
    ];
}

maxix_get_dvar_group_other()
{
    return [
        "abilities_active", "accessToSubscriberContent", "aci", "actionSlotsHide", "aimassist_enabled",
        "allow_cod_anywhere", "allow_online_squads", "allow_secondscreen", "allow_secondscreen_ingame_recv", "allow_secondscreen_ingame_send",
        "allowKillStreaks", "ammoCounterHide", "badHost_detectMinServerTime", "badhost_maxDoISuckFrames", "band_12players",
        "band_18players", "band_2players", "band_4players", "band_8players", "bd_logger_enabled",
        "ca_do_mlc", "ca_intra_only", "camera_thirdPerson", "cameraShakeRemoteHelo_Angles", "cameraShakeRemoteHelo_Freqs",
        "cameraShakeRemoteHelo_SpeedRange", "cameraShakeRemoteMissile_Angles", "cameraShakeRemoteMissile_Freqs", "cameraShakeRemoteMissile_SpeedRange", "clientSideEffects",
        "cod_anywhere_errorMessage", "cod_anywhere_showPopup", "cod_anywhere_single_task_popup_text", "commerce_dl_retry_step", "commerce_manifest_file_max_retry_time",
        "commerce_manifest_file_retry_step", "commerce_max_dl_retry_time", "commerce_max_retry_time", "commerce_retry_step", "counterDownloadInterval",
        "counterUploadInterval", "cpu_speed_12players", "cpu_speed_18players", "cpu_speed_8players", "cSplineDebugRender",
        "cSplineDebugRenderCorridor", "cSplineDebugRenderData", "cSplineDebugRenderSplineId", "dc_lobbymerge", "dedicated_dhclient",
        "demonwareConsideredConnectedTime", "developer", "developer_script", "didyouknow", "discard_playerstats_on_suspend",
        "drawEntityCount", "drawEntityCountPos", "drawEntityCountSize", "drawKillcamData", "drawKillcamDataPos",
        "drawKillcamDataSize", "drawServerBandwidth", "drawServerBandwidthPos", "ds_dcid", "ds_dcid_override",
        "ds_info", "ds_info_enable", "ds_introRequestTimeout", "ds_keepaliveInterval", "ds_keepaliveTimeout",
        "ds_parklist", "ds_pingclient_maxpings", "ds_pingclient_maxpings_per_tick", "ds_pingclient_minpings", "ds_pingclient_nowaitonline",
        "ds_pingclient_odsf", "ds_pingclient_resend_ms", "ds_reacquireAfterDisconnect", "ds_serverAcquireTimeout", "ds_serverAcquisitionPeriod",
        "ds_serverConnectTimeout", "ds_serverListExpiryPeriod", "dsping_dc_0", "dsping_dc_1", "dsping_dc_10",
        "dsping_dc_11", "dsping_dc_12", "dsping_dc_13", "dsping_dc_14", "dsping_dc_15",
        "dsping_dc_16", "dsping_dc_17", "dsping_dc_18", "dsping_dc_19", "dsping_dc_2",
        "dsping_dc_20", "dsping_dc_21", "dsping_dc_22", "dsping_dc_23", "dsping_dc_24",
        "dsping_dc_25", "dsping_dc_26", "dsping_dc_27", "dsping_dc_28", "dsping_dc_29",
        "dsping_dc_3", "dsping_dc_30", "dsping_dc_31", "dsping_dc_32", "dsping_dc_33",
        "dsping_dc_34", "dsping_dc_35", "dsping_dc_36", "dsping_dc_37", "dsping_dc_38",
        "dsping_dc_39", "dsping_dc_4", "dsping_dc_40", "dsping_dc_41", "dsping_dc_42",
        "dsping_dc_43", "dsping_dc_44", "dsping_dc_45", "dsping_dc_46", "dsping_dc_47",
        "dsping_dc_48", "dsping_dc_49", "dsping_dc_5", "dsping_dc_50", "dsping_dc_51",
        "dsping_dc_52", "dsping_dc_53", "dsping_dc_54", "dsping_dc_55", "dsping_dc_56",
        "dsping_dc_57", "dsping_dc_58", "dsping_dc_59", "dsping_dc_6", "dsping_dc_60",
        "dsping_dc_61", "dsping_dc_62", "dsping_dc_63", "dsping_dc_7", "dsping_dc_8",
        "dsping_dc_9", "dvl", "dw_addrHandleTimeout", "dw_ignore_hack", "dw_leaderboard_write_active",
        "dw_matchmaking_fall_off", "dw_presence_active", "dw_presence_coop_join_active", "dw_presence_get_delay", "dw_presence_get_rate",
        "dw_presence_put_delay", "dw_presence_put_rate", "dw_region_lookup_timeout", "dw_shared_presence_active", "dw_shared_presence_get_delay",
        "dw_shared_presence_get_rate", "dw_shared_presence_put_delay", "dw_shared_presence_put_rate", "dynEnt_active", "elite_clan_active",
        "elite_clan_cool_off_time", "elite_clan_delay", "elite_clan_division_icon_active", "elite_clan_get_clan_max_retry_time", "elite_clan_get_clan_retry_step",
        "elite_clan_get_members_max_retry_time", "elite_clan_get_members_retry_step", "elite_clan_get_private_member_profile_max_retry_time", "elite_clan_get_private_member_profile_retry_step", "elite_clan_get_private_profile_max_retry_time",
        "elite_clan_get_private_profile_retry_step", "elite_clan_get_public_profile_max_retry_time", "elite_clan_get_public_profile_retry_step", "elite_clan_get_team_stats_max_retry_time", "elite_clan_get_team_stats_retry_step",
        "elite_clan_motd_throttle_time", "elite_clan_remote_view_active", "elite_clan_remote_view_max_retry_time", "elite_clan_remote_view_retry_step", "elite_clan_send_message_to_members_max_retry_time",
        "elite_clan_send_message_to_members_retry_step", "elite_clan_set_private_member_profile_max_retry_time", "elite_clan_set_private_member_profile_retry_step", "elite_clan_single_task_popup_text", "elite_clan_using_title",
        "elite_edl", "elite_edl_xl", "enable_eliteCACDownload", "enable_eliteCACDownloadInGameLobby", "enable_recordRecentActivity",
        "enableAntilagReporting", "enableReportingRegisteredParties", "enableServerReporting", "entitlements_active", "entitlements_config_file_max_retry_time",
        "entitlements_config_file_retry_step", "entitlements_cool_off_time", "entitlements_delay", "entitlements_key_archive_max_retry_time", "entitlements_key_archive_retry_step",
        "entitlementSystemOk", "extendedLoadoutsEnable", "extinction_cac_enabled", "extinction_hardcore_enabled", "extinction_intel_enabled",
        "extinction_map_selection_enabled", "extinction_tokens_enabled", "extinctionBonus_period", "facebook_active", "facebook_delay",
        "facebook_friends_active", "facebook_friends_max_retry_time", "facebook_friends_refresh_time", "facebook_friends_retry_step", "facebook_friends_showing_count",
        "facebook_friends_throttle_time", "facebook_max_retry_time", "facebook_password", "facebook_password_asterisk", "facebook_popup_text",
        "facebook_retry_step", "facebook_upload_photo_active", "facebook_upload_video_active", "facebook_username", "fixedtime",
        "FoFIconMaxSize", "FoFIconMinSize", "FoFIconScale", "FoFIconSpawnTimeDelay", "FoFIconSpawnTimeFade",
        "friendsCacheSteamFriends", "friendsMaxSteamLookupsPerFrame", "friendsWidgetMinimumRefreshTimer", "fs_basegame", "fs_basepath",
        "fs_basepath_output", "fs_cdpath", "fs_copyfiles", "fs_debug", "fs_game",
        "fs_homepath", "fs_ignoreLocalized", "fx_alphaThreshold", "fx_count", "fx_cull_elem_draw",
        "fx_cull_elem_spawn", "fx_debugBolt", "fx_deferelem", "fx_draw", "fx_draw_omniLight",
        "fx_draw_simd", "fx_draw_spotLight", "fx_drawClouds", "fx_enable", "fx_freeze",
        "fx_killEffectOnRewind", "fx_mark_profile", "fx_marks", "fx_marks_ents", "fx_marks_nearlimit",
        "fx_marks_smodels", "fx_maxNumApexFx", "fx_profile", "fx_profileFilter", "fx_profileFilterElemCountZero",
        "fx_profileSkip", "fx_profileSort", "fx_visMinTraceDist", "gamedate", "gamedvr_active",
        "gameMode", "gamename", "glass_angular_vel", "glass_break", "glass_crack_pattern_scale",
        "glass_damageToDestroy", "glass_damageToWeaken", "glass_edge_angle", "glass_fall_delay", "glass_fall_gravity",
        "glass_fall_ratio", "glass_fringe_maxcoverage", "glass_fringe_maxsize", "glass_fx_chance", "glass_hinge_friction",
        "glass_linear_vel", "glass_max_pieces_per_frame", "glass_max_shatter_fx_per_frame", "glass_meleeDamage", "glass_physics_chance",
        "glass_physics_maxdist", "glass_radiusDamageMultiplier", "glass_shard_maxsize", "glass_shattered_scale", "glass_trace_interval",
        "gpad_button_deadzone", "gpad_dpadDebounceTime", "gpad_menu_scroll_delay_first", "gpad_menu_scroll_delay_rest_accel", "gpad_menu_scroll_delay_rest_end",
        "gpad_menu_scroll_delay_rest_start", "gpad_stick_deadzone_max", "gpad_stick_deadzone_min", "gpad_stick_pressed", "gpad_stick_pressed_hysteresis",
        "groupDownloadInterval", "groupUploadInterval", "heli_barrelMaxVelocity", "heli_barrelRotation", "heli_barrelSlowdown",
        "hiDef", "hud_bloodOverlayLerpRate", "hud_deathQuoteFadeTime", "hud_drawHud", "hud_enable",
        "hud_fade_ammodisplay", "hud_fade_compass", "hud_fade_healthbar", "hud_fade_offhand", "hud_fade_sprint",
        "hud_flash_period_offhand", "hud_flash_time_offhand", "hud_health_pulserate_critical", "hud_health_pulserate_injured", "hud_health_startpulse_critical",
        "hud_health_startpulse_injured", "hudElemPausedBrightness", "igs_announcer", "igs_crossgame", "igs_fo",
        "igs_s1", "igs_shp", "igs_smappacks", "igs_sosp", "igs_sripper",
        "igs_sve", "igs_svp", "igs_svr", "igs_svs", "igs_swap",
        "igs_swp", "igs_td", "intro", "iotd_active", "iotd_retry",
        "isMatchMakingGame", "jump_enableFallDamage", "jump_height", "jump_ladderPushVel", "jump_slowdownEnable",
        "jump_spreadAdd", "laserDebug", "laserEndOffset", "laserFlarePct", "laserFlarePct_alt",
        "laserLight", "laserLightBeginOffset", "laserLightBodyTweak", "laserLightEndOffset", "laserLightRadius",
        "laserLightRadius_alt", "laserLightWithoutNightvision", "laserRadius", "laserRadius_alt", "laserRange",
        "laserRange_alt", "laserRangePlayer", "lb_filter", "lb_maxrows", "lb_minrefresh",
        "lb_readDelay", "lb_throttle_time", "lb_times_in_window", "lb_window", "live_displayLogOnErrorReason",
        "live_qosec_firstupdatems", "live_qosec_lastupdatems", "live_qosec_maxtime", "live_qosec_minpercent", "live_qosec_minprobes",
        "livestreaming_active", "loading_sre_fatal", "lobby_animationSpeed", "lobby_animationTilesHigh", "lobby_animationTilesWide",
        "lobby_numAnimationFrames", "lobby_searchingPartyColor", "loc_language", "loc_translate", "log_host_migration_chance",
        "log_mapvote_chance", "log_party_state", "log_teambalance_chance", "logger_dev", "lowAmmoWarningColor1",
        "lowAmmoWarningColor2", "lowAmmoWarningNoAmmoColor1", "lowAmmoWarningNoAmmoColor2", "lowAmmoWarningNoReloadColor1", "lowAmmoWarningNoReloadColor2",
        "lowAmmoWarningPulseFreq", "lowAmmoWarningPulseMax", "lowAmmoWarningPulseMin", "lsp_enumertion_max_retry_time", "lsp_enumertion_retry_step",
        "lui_FFotDSupportEnabled", "LUI_MemErrorsFatal", "lui_menuFlowEnabled", "lui_splitscreensignin_menu", "lui_splitscreenupscaling",
        "lui_systemlink_menu", "LUI_WorkerCmdGC", "lui_xboxlive_menu", "m_filter", "m_forward",
        "m_pitch", "m_side", "m_yaw", "mapname", "mapPackMPGroupFourFlags",
        "mapPackMPGroupFreeFlags", "mapPackMPGroupOneFlags", "mapPackMPGroupThreeFlags", "mapPackMPGroupTwoFlags", "mapvote_logging",
        "masterServerIP", "masterServerPort", "matchdata_active", "matchdata_maxcompressionbuffer", "matchmaking_debug",
        "max_xp_per_match", "maxVoicePacketsPerSec", "maxVoicePacketsPerSecForServer", "mdsd", "melee_debug",
        "migration_dvarErrors", "min_wait_for_players", "missileRemoteFOV", "missileRemoteSteerPitchRange", "missileRemoteSteerPitchRate",
        "missileRemoteSteerYawRate", "mm_country_code", "mm_skill_calculation_type", "mm_skill_enforcement", "mm_skill_lower_bucket",
        "mm_skill_strict_enforcement", "mm_skill_type", "mm_skill_upper_bucket", "mm_sph_1", "mm_sph_10",
        "mm_sph_11", "mm_sph_12", "mm_sph_13", "mm_sph_14", "mm_sph_15",
        "mm_sph_16", "mm_sph_17", "mm_sph_18", "mm_sph_2", "mm_sph_3",
        "mm_sph_4", "mm_sph_5", "mm_sph_6", "mm_sph_7", "mm_sph_8",
        "mm_sph_9", "mm_split_population", "mm_test_type", "monkeytoy", "motd",
        "motd_store_link", "motionTrackerBlurDuration", "motionTrackerCenterX", "motionTrackerCenterY", "motionTrackerPingFadeTime",
        "motionTrackerPingPitchAddPerEnemy", "motionTrackerPingPitchBase", "motionTrackerPingPitchNearby", "motionTrackerPingSize", "name",
        "nat_autoOpen", "nat_open", "nat_upnp", "netinfo_logging", "nextmap",
        "nightVisionDisableEffects", "nightVisionFadeInOutTime", "nightVisionPowerOnTime", "num_available_map_packs", "objectiveFontSize",
        "objectiveTextOffsetY", "onlinegame", "overrideNVGModelWithKnife", "overtimeTimeLimit", "p2pAuth_allow_kick",
        "p2pAuth_allow_steam_p2p", "p2pAuth_disable", "painVisionLerpOutRate", "painVisionTriggerHealth", "partyChatDisallowed",
        "partymigrate_broadcast_interval", "partymigrate_cpuBonusPing", "partymigrate_cpuBonusThreshold", "partymigrate_logResults", "partymigrate_makeHostTimeout",
        "partymigrate_pingtest_active", "partymigrate_pingtest_filterThreshold", "partymigrate_pingtest_minThreshold", "partymigrate_pingtest_retry", "partymigrate_pingtest_timeout",
        "partymigrate_preferSameHost", "partymigrate_selectiontime", "partymigrate_timeout", "partymigrate_timeoutmax", "partymigrate_uploadtest_minThreshold",
        "password", "past_title_data_active", "past_title_data_read_failure_interval_hours", "past_title_data_read_success_interval_hours", "perk_armorPiercingDamage",
        "perk_blastShieldClampHP", "perk_blastShieldClampHP_HC", "perk_blastShieldScale", "perk_blastShieldScale_HC", "perk_bulletPenetrationMultiplier",
        "perk_extendedMagsMGAmmo", "perk_extendedMagsPistolAmmo", "perk_extendedMagsRifleAmmo", "perk_extendedMagsSMGAmmo", "perk_extendedMagsSpreadAmmo",
        "perk_extraBreath", "perk_fastRegenRate", "perk_fastRegenWaitMS", "perk_fastSnipeScale", "perk_footstepVolumeAlly",
        "perk_footstepVolumeEnemy", "perk_footstepVolumePlayer", "perk_footstepVolumeSelectiveHearingMin", "perk_grenadeDeath", "perk_improvedExtraBreath",
        "perk_lightWeightViewBobScale", "perk_parabolicAngle", "perk_parabolicIcon", "perk_parabolicRadius", "perk_quickDrawSpeedScale",
        "perk_quickDrawSpeedScaleSniper", "perk_scavengerMode", "perk_sprintMultiplier", "perk_sprintRecoveryMultiplierActual", "perk_sprintRecoveryMultiplierVisual",
        "perk_weapRateMultiplier", "perk_weapReloadMultiplier", "perk_weapSpreadMultiplier", "phys_autoDisableAngular", "phys_autoDisableFastAngular",
        "phys_autoDisableFastLinear", "phys_autoDisableFastTime", "phys_autoDisableLinear", "phys_autoDisableTime", "phys_bulletSpinScale",
        "phys_bulletUpBias", "phys_cfm", "phys_collUseEntities", "phys_contact_cfm", "phys_contact_cfm_ragdoll",
        "phys_contact_cfm_vehicle", "phys_contact_cfm_vehicleSoft", "phys_contact_erp", "phys_contact_erp_ragdoll", "phys_contact_erp_vehicle",
        "phys_contact_erp_vehicleSoft", "phys_csl", "phys_dragAngular", "phys_dragLinear", "phys_erp",
        "phys_frictionScale", "phys_gravity", "phys_gravity_ragdoll", "phys_gravityChangeWakeupRadius", "phys_jitterMaxMass",
        "phys_joint_cfm", "phys_joint_stop_cfm", "phys_joint_stop_erp", "phys_jointPullThreshold", "phys_mcv",
        "phys_mcv_ragdoll", "phys_mcv_vehicle", "phys_noIslands", "phys_qsi", "phys_reorderConst",
        "physVeh_collideWithClipOnly", "physVeh_explodeForce", "physVeh_explodeSpinScale", "physVeh_jump", "physVeh_minImpactMomentum",
        "physVeh_pathConstraintCfm", "physVeh_pathConstraintErp", "physVeh_slideReductionForHighSpeed", "physVeh_StepsPerFrame", "pickupPrints",
        "player_breath_snd_delay", "player_breath_snd_lerp", "player_current_floor", "player_MGUseRadius", "player_stunWhiteFlash",
        "player_sustainAmmo", "player_throwbackInnerRadius", "player_throwbackOuterRadius", "player_useRadius", "playercard_cache_download_max_retry_time",
        "playercard_cache_download_retry_step", "playercard_cache_upload_max_retry_time", "playercard_cache_upload_retry_step", "playercard_cache_validity_life", "playerPositionRecordSampleTime",
        "playlist", "playlistAggrFilename", "playlistFilename", "playListUpdateCheckMinutes", "pm_bouncing",
        "pm_gamesetup_mode_altmodes", "pm_gamesetup_mode_altmodes_dropzone", "pm_gamesetup_mode_altmodes_gungame", "pm_gamesetup_mode_altmodes_infected", "pm_gamesetup_mode_altmodes_jug",
        "pm_gamesetup_mode_altmodes_mugger", "pm_gamesetup_mode_altmodes_oneinthechamber", "pm_gamesetup_mode_altmodes_teamjug", "pm_gamesetup_options_createdefaultclass", "pm_gamesetup_options_customclassrestrictions",
        "pm_improvedMechanics", "pm_improvedMechanicsClient", "prestige_shop_active", "privateMatch_joinPassword", "privateMatch_serverPassword",
        "profileMenuOption_blacklevel", "profileMenuOption_offensiveContentMode", "profileMenuOption_safeAreaHorz", "profileMenuOption_safeAreaVert", "profileMenuOption_sensitivity",
        "profileMenuOption_volume", "protocol", "pt_AliensReadyUpPrivateInUse", "pt_AliensReadyUpPublicInUse", "pt_AliensReadyUpPublicStartTimerLength",
        "pt_allMembersDoQoS", "pt_allMembersDoQoSTimeout", "pt_backoutOnClientPresence", "pt_connectAttempts", "pt_connectTimeout",
        "pt_currentSearchTier", "pt_defaultSearchTier", "pt_gameStartTimerLength", "pt_logHostSelectionChance", "pt_maxSearchTier",
        "pt_memberTimeout", "pt_migrateBeforeAdvertise", "pt_migrationBandwidthBonusPing", "pt_migrationBandwidthBonusThreshold", "pt_migrationCPUWeight",
        "pt_migrationNotInstalledWeight", "pt_migrationPingBad", "pt_migrationPingWeight", "pt_migrationQuitsBad", "pt_migrationQuitsWeight",
        "pt_migrationRAMWeight", "pt_migrationThreshold", "pt_migrationUploadBad", "pt_migrationUploadWeight", "pt_migrationWifiPenalty",
        "pt_msPerTier", "pt_percentUnacceptableQoS", "pt_pregameStartTimerLength", "pt_rejoin", "pt_reservedAnonymousSlotTime",
        "pt_reservedCommittedSlotTime", "pt_reservedJoiningSlotTime", "pt_searchConnectAttempts", "pt_searchPauseTime", "pt_searchRandomDelay",
        "pt_searchResultsLifetime", "pt_searchResultsMin", "pt_startAllowingUnacceptableQos", "pt_stillConnectingWaitTime", "pt_useHostPingForDesirability",
        "pt_useMigrationWeights", "radarjamDistMax", "radarjamDistMin", "radarjamSinCurve", "radius_damage_debug",
        "ragdoll_baselerp_time", "ragdoll_bullet_force", "ragdoll_bullet_upbias", "ragdoll_debug", "ragdoll_debug_axisid",
        "ragdoll_debug_bodyid", "ragdoll_debug_boneid", "ragdoll_debug_jointid", "ragdoll_dump_anims", "ragdoll_enable",
        "ragdoll_explode_force", "ragdoll_explode_upbias", "ragdoll_exploding_bullet_force", "ragdoll_exploding_bullet_upbias", "ragdoll_fps",
        "ragdoll_idle_min_velsq", "ragdoll_jitter_scale", "ragdoll_jointlerp_time", "ragdoll_max_life", "ragdoll_max_simulating",
        "ragdoll_max_stretch_pct", "ragdoll_mp_limit", "ragdoll_mp_resume_share_after_killcam", "ragdoll_rotvel_scale", "ragdoll_self_collision_scale",
        "ragdoll_stretch_iters", "rate", "rcon_password", "relay_backoffTime", "relay_disconnectOnFailedRetries",
        "relay_handshakeWindow", "relay_isEnabled", "relay_sendRetryAttempts", "relay_sendThrottle", "relay_timeout",
        "RemoteCameraSounds_DryLevel", "RemoteCameraSounds_RoomType", "RemoteCameraSounds_WetLevel", "rendezvousServerIP", "rendezvousServerPort",
        "requireOpenNat", "reset_mm_data", "restrictMapPacksToGroups", "safeArea_adjusted_horizontal", "safeArea_adjusted_vertical",
        "safeArea_horizontal", "safeArea_vertical", "screenshots_active", "search_weight_asn", "search_weight_country_code",
        "search_weight_lat_long", "sensitivity", "sentry_placement_debug", "sentry_placement_feet_offset", "sentry_placement_feet_trace_dist_z",
        "sentry_placement_trace_dist", "sentry_placement_trace_min_normal", "sentry_placement_trace_pitch", "sentry_placement_trace_radius", "sentry_placement_trace_radius_canon_safety",
        "server1", "server10", "server11", "server12", "server13",
        "server14", "server15", "server16", "server2", "server3",
        "server4", "server5", "server6", "server7", "server8",
        "server9", "shieldBlastDamageProtection_120", "shieldBlastDamageProtection_180", "shieldBlastDamageProtection_30", "shieldBlastDamageProtection_60",
        "shieldImpactBulletShakeDuration", "shieldImpactBulletShakeScale", "shieldImpactExplosionHighShakeDuration", "shieldImpactExplosionHighShakeScale", "shieldImpactExplosionLowShakeDuration",
        "shieldImpactExplosionLowShakeScale", "shieldImpactExplosionThreshold", "shieldImpactMissileShakeDuration", "shieldImpactMissileShakeScale", "shortversion",
        "slide_enable", "sm_cameraOffset", "sm_dynlightAllSModels", "sm_enable", "sm_fastSunShadow",
        "sm_lightScore_eyeProjectDist", "sm_lightScore_spotProjectFrac", "sm_maxLightsWithShadows", "sm_minSpotLightScore", "sm_polygonOffsetBias",
        "sm_polygonOffsetClamp", "sm_polygonOffsetScale", "sm_qualitySpotShadow", "sm_spotDistCull", "sm_spotEnable",
        "sm_spotLightScoreModelScale", "sm_spotLimit", "sm_spotShadowFadeTime", "sm_strictCull", "sm_sunEnable",
        "sm_sunSampleSizeNear", "sm_sunShadowCenter", "sm_sunShadowCenterMode", "sm_sunShadowScale", "sm_sunShadowScaleLocked",
        "social_feed_clans_active", "social_feed_motd_active", "social_feed_news_active", "social_feed_social_active", "social_feed_squads_active",
        "speech_active", "splitscreen", "squad_can_host_server", "squad_cile", "squad_dont_advertise",
        "squad_find_match", "squad_find_match_max_retry_time", "squad_find_match_retry_step", "squad_lobby_type", "squad_match",
        "squad_min_human_players", "squad_no_migrations", "squad_report_text", "squad_rxb", "squad_rxbm",
        "squad_send_results", "squad_team_balance", "squad_use_hosts_squad", "squad_vs_squad", "steam_ingame_p2p_throttle",
        "stringtable_debug", "svwp", "systemlink", "tb_report", "team_rebalance",
        "theater_active", "thermal_playerModel", "thermalBlurFactorNoScope", "thermalBlurFactorScope", "tracer_explosiveColor1",
        "tracer_explosiveColor2", "tracer_explosiveColor3", "tracer_explosiveColor4", "tracer_explosiveColor5", "tracer_explosiveOverride",
        "tracer_explosiveWidth", "tracer_firstPersonMaxWidth", "tracer_stoppingPowerColor1", "tracer_stoppingPowerColor2", "tracer_stoppingPowerColor3",
        "tracer_stoppingPowerColor4", "tracer_stoppingPowerColor5", "tracer_stoppingPowerOverride", "tracer_stoppingPowerWidth", "tracer_thermalWidthMult",
        "transients_verbose", "uiscript_debug", "use_filtered_query_pass", "use_weighted_dlc_exactmatch_pass", "use_weighted_pass",
        "useonlinestats", "useRelativeTeamColors", "userGroup_active", "userGroup_cool_off_time", "userGroup_coop_delay",
        "userGroup_max_retry_time", "userGroup_refresh_time_secs", "userGroup_retry_step", "userGroup_RetryTime", "useStatsGroups",
        "useTagFlashSilenced", "using_mlg", "validate_apply_clamps", "validate_apply_revert", "validate_apply_revert_full",
        "validate_clamp_assists", "validate_clamp_experience", "validate_clamp_headshots", "validate_clamp_hits", "validate_clamp_kills",
        "validate_clamp_losses", "validate_clamp_misses", "validate_clamp_ties", "validate_clamp_totalshots", "validate_clamp_weaponXP",
        "validate_clamp_wins", "validate_drop_on_fail", "vehAudio_inAirPitchDownLerp", "vehAudio_inAirPitchUpLerp", "vehAudio_spawnVolumeTime",
        "vehCam_freeLook", "vehCam_mode", "vehDroneDebugDrawPath", "vehHelicopterBoundsRadius", "vehHelicopterDecelerationFwd",
        "vehHelicopterDecelerationSide", "vehHelicopterDecelerationUp", "vehHelicopterHeadSwayDontSwayTheTurret", "vehHelicopterHoverSpeedThreshold", "vehHelicopterInvertUpDown",
        "vehHelicopterJitterJerkyness", "vehHelicopterLookaheadTime", "vehHelicopterMaxAccel", "vehHelicopterMaxAccelVertical", "vehHelicopterMaxPitch",
        "vehHelicopterMaxRoll", "vehHelicopterMaxSpeed", "vehHelicopterMaxSpeedVertical", "vehHelicopterMaxYawAccel", "vehHelicopterMaxYawRate",
        "vehHelicopterPitchOffset", "vehHelicopterRightStickDeadzone", "vehHelicopterScaleMovement", "vehHelicopterSoftCollisions", "vehHelicopterStrafeDeadzone",
        "vehHelicopterTiltFromAcceleration", "vehHelicopterTiltFromControllerAxes", "vehHelicopterTiltFromDeceleration", "vehHelicopterTiltFromFwdAndYaw", "vehHelicopterTiltFromFwdAndYaw_VelAtMaxTilt",
        "vehHelicopterTiltFromVelocity", "vehHelicopterTiltMomentum", "vehHelicopterTiltSpeed", "vehHelicopterYawOnLeftStick", "vehicle_debug_render_spline_plane",
        "vehUGVPitchTrack", "vehUGVRollTrack", "vehUGVWheelInfluence", "version", "vid_xpos",
        "vid_ypos", "viewangNow", "viewModelDebugNotetracks", "viewModelHacks", "viewposNow",
        "waypointDebugDraw", "waypointDistScaleRangeMax", "waypointDistScaleRangeMin", "waypointDistScaleSmallest", "waypointIconHeight",
        "waypointIconWidth", "waypointOffscreenCornerRadius", "waypointOffscreenDistanceThresholdAlpha", "waypointOffscreenPadBottom", "waypointOffscreenPadLeft",
        "waypointOffscreenPadRight", "waypointOffscreenPadTop", "waypointOffscreenPointerDistance", "waypointOffscreenPointerHeight", "waypointOffscreenPointerWidth",
        "waypointOffscreenRoundedCorners", "waypointOffscreenScaleLength", "waypointOffscreenScaleSmallest", "waypointPlayerOffsetCrouch", "waypointPlayerOffsetProne",
        "waypointPlayerOffsetStand", "waypointScreenCenterFadeAdsMin", "waypointScreenCenterFadeHipMin", "waypointScreenCenterFadeRadius", "waypointSplitscreenScale",
        "waypointTweakY", "weap_thermoDebuffMod", "wideScreen", "winvoice_loopback", "winvoice_mic_mute",
        "winvoice_mic_outTime", "winvoice_mic_reclevel", "winvoice_mic_scaler", "winvoice_mic_threshold", "winvoice_save_voice",
        "xblive_competitionmatch", "xblive_hostingprivateparty", "xblive_loggedin", "xblive_privatematch", "xblive_privatematch_solo",
        "current_class_location"
    ];
}

maxix_refresh_dvar_targets()
{
    if (!isDefined(level.maxix_dvar_type_map))
        level maxix_initialize_dvar_type_map();
    self.maxix_dvar_targets = self maxix_get_dvar_catalog(self.maxix_dvar_group);
    self.maxix_dvar_menu_map = [];
}

maxix_build_dvar_items()
{
    if (!isDefined(self.maxix_dvar_targets) || self.maxix_dvar_targets.size == 0) self maxix_refresh_dvar_targets();
    items = [];
    self.maxix_dvar_menu_map = [];
    page_size = 6;
    total = self.maxix_dvar_targets.size;
    start_index = self.maxix_dvar_page * page_size;
    if (start_index >= total && self.maxix_dvar_page > 0) { self.maxix_dvar_page = 0; start_index = 0; }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;
    if (total == 0)
    {
        items[items.size] = "NO DVAR SNAPSHOT ENTRIES";
        self.maxix_dvar_menu_map[self.maxix_dvar_menu_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = self maxix_catalog_display_name(self.maxix_dvar_targets[i]);
            self.maxix_dvar_menu_map[self.maxix_dvar_menu_map.size] = i;
        }
    }
    if (self.maxix_dvar_page > 0) { items[items.size] = "< PREVIOUS PAGE"; self.maxix_dvar_menu_map[self.maxix_dvar_menu_map.size] = -1; }
    if (end_index < total) { items[items.size] = "NEXT PAGE >"; self.maxix_dvar_menu_map[self.maxix_dvar_menu_map.size] = -2; }
    items[items.size] = "REFRESH GROUP"; self.maxix_dvar_menu_map[self.maxix_dvar_menu_map.size] = -3;
    items[items.size] = "BACK"; self.maxix_dvar_menu_map[self.maxix_dvar_menu_map.size] = -4;
    return items;
}

maxix_get_editable_boolean_dvars()
{
    return [
        "abilities_active", "accessToSubscriberContent", "actionSlotsHide", "agent_jumpSpeed", "aim_autoaim_enabled",
        "aimassist_enabled", "allow_cod_anywhere", "allow_online_squads", "allow_secondscreen", "allow_secondscreen_ingame_recv",
        "allow_secondscreen_ingame_send", "allowKillStreaks", "ammoCounterHide", "bg_bulletExplDmgFactor", "bg_bunnyHopAuto",
        "bg_climbAnything", "bg_compassShowEnemies", "bg_disableBarrierClips", "bg_disableBarrierClipsClient", "bg_omnimovement",
        "bg_shock_lookControl", "bg_shock_lookControl_maxpitchspeed", "bg_shock_lookControl_maxyawspeed", "bg_shock_lookControl_mousesensitivityscale", "bg_shock_movement",
        "bg_shock_screenFlashShotFadeTime", "bg_shock_screenFlashWhiteFadeTime", "bg_shock_sound", "bg_shock_soundDryLevel", "bg_shock_viewKickRadius",
        "bg_shock_volume_menu", "bg_shock_volume_shellshock", "bg_surfacePenetration", "bg_underbarrelWeaponEnabled", "ca_do_mlc",
        "ca_intra_only", "camera_thirdPerson", "cg_airstrikeKillCamNearBlurStart", "cg_blood", "cg_brass",
        "cg_connectionIconSize", "cg_constantSizeHeadIcons", "cg_crosshairAlpha", "cg_crosshairDynamic", "cg_crosshairEnemyColor",
        "cg_crosshairVerticalOffset", "cg_cullBullets", "cg_deadChatWithDead", "cg_deadChatWithTeam", "cg_deadHearAllLiving",
        "cg_deadHearTeamLiving", "cg_descriptiveText", "cg_draw2D", "cg_drawBreathHint", "cg_drawBuildName",
        "cg_drawCrosshair", "cg_drawCrosshairNames", "cg_drawDamageDirection", "cg_drawDamageFlash", "cg_drawEffectNum",
        "cg_drawFPSLabels", "cg_drawFriendlyHUDGrenades", "cg_drawFriendlyNames", "cg_drawFriendlyNamesAlways", "cg_drawGun",
        "cg_drawHealth", "cg_drawMantleHint", "cg_drawpaused", "cg_drawPing", "cg_drawScriptUsage",
        "cg_drawSnapshot", "cg_drawSpectatorMessages", "cg_drawStatsSource", "cg_drawTechset", "cg_drawTurretCrosshair",
        "cg_drawViewpos", "cg_equipmentSounds", "cg_everyoneHearsEveryone", "cg_footsteps", "cg_footstepsSprint",
        "cg_fovMin", "cg_fovScale", "cg_friendlyNameFadeIn", "cg_gun_x", "cg_gun_y",
        "cg_gun_z", "cg_hearVictimEnabled", "cg_heliKillCamNearBlurStart", "cg_hudDamageIconInScope", "cg_hudGrenadeIconEnabledFlash",
        "cg_hudGrenadeIconInScope", "cg_hudlegacysplitscreenscale", "cg_hudLighting_basic_additiveLumOffset", "cg_hudLighting_basic_additiveLumScale", "cg_hudLighting_basic_ambientLumOffset",
        "cg_hudLighting_basic_ambientLumScale", "cg_hudLighting_basic_diffuseLumOffset", "cg_hudLighting_basic_diffuseLumScale", "cg_hudLighting_basic_specLumOffset", "cg_hudLighting_basic_specLumScale",
        "cg_hudLighting_blood_additiveLumOffset", "cg_hudLighting_blood_additiveLumScale", "cg_hudLighting_blood_diffuseLumOffset", "cg_hudLighting_blood_diffuseLumScale", "cg_hudsplitscreencompassscale",
        "cg_hudsplitscreenstancescale", "cg_landingSounds", "cg_marks_ents_player_only", "cg_scoreboardFont", "cg_scoreboardPingGraph",
        "cg_scoreboardPingText", "cg_scriptIconSize", "cg_showmiss", "cg_teamChatsOnly", "cg_vectorFieldsForceUniform",
        "cg_viewVehicleInfluence", "cg_viewZSmoothingMin", "cg_voiceIconSize", "cg_weapHitCullEnable", "cg_weaponCycleDelay",
        "cg_weaponHintsCoD1Style", "clientSideEffects", "cod_anywhere_showPopup", "com_animCheck", "com_cinematicEndInWhite",
        "com_filter_output", "com_maxfps", "com_recommendedSet", "compass", "compassClampIcons",
        "compassHideSansObjectivePointer", "compassHideVehicles", "compassObjectiveDrawLines", "compassObjectiveMinAlpha", "compassObjectiveMinDistRange",
        "compassPrototypeElevation", "compassPrototypeFiring", "compassRotation", "compassSize", "con_gameMsgWindow1LineCount",
        "cSplineDebugRender", "cSplineDebugRenderCorridor", "cSplineDebugRenderData", "cSplineDebugRenderSplineId", "dc_lobbymerge",
        "dedicated_dhclient", "developer", "developer_script", "discard_playerstats_on_suspend", "drawEntityCount",
        "drawKillcamData", "drawServerBandwidth", "ds_info_enable", "ds_pingclient_nowaitonline", "ds_pingclient_odsf",
        "ds_reacquireAfterDisconnect", "dvl", "dynEnt_active", "enable_eliteCACDownload", "enable_eliteCACDownloadInGameLobby",
        "enable_recordRecentActivity", "enableAntilagReporting", "enableReportingRegisteredParties", "enableServerReporting", "entitlements_active",
        "entitlements_delay", "entitlementSystemOk", "extendedLoadoutsEnable", "extinction_cac_enabled", "extinction_hardcore_enabled",
        "extinction_intel_enabled", "extinction_map_selection_enabled", "extinction_tokens_enabled", "fixedtime", "FoFIconSpawnTimeDelay",
        "fs_copyfiles", "fs_debug", "fs_ignoreLocalized", "fx_alphaThreshold", "fx_count",
        "fx_cull_elem_draw", "fx_cull_elem_spawn", "fx_debugBolt", "fx_deferelem", "fx_draw",
        "fx_draw_omniLight", "fx_draw_simd", "fx_draw_spotLight", "fx_drawClouds", "fx_enable",
        "fx_freeze", "fx_killEffectOnRewind", "fx_mark_profile", "fx_marks", "fx_marks_ents",
        "fx_marks_smodels", "fx_profile", "fx_profileFilterElemCountZero", "fx_profileSkip", "g_allowvote",
        "g_deadChat", "g_dumpScripts", "g_dumpStringTables", "g_earthquakeEnable", "g_enableElevators",
        "g_fogColorIntensityReadOnly", "g_fogMaxOpacityReadOnly", "g_fogStartDistReadOnly", "g_giveAll", "g_hardcore",
        "g_inactivity", "g_keyboarduseholdtime", "g_listEntity", "g_playerCollision", "g_playerEjection",
        "g_rocketPushbackScale", "g_sunFogBeginFadeAngleReadOnly", "g_sunFogColorIntensityReadOnly", "g_sunFogEnabledReadOnly", "g_sunFogScaleReadOnly",
        "gamedvr_active", "glass_break", "glass_crack_pattern_scale", "gpad_dpadDebounceTime", "hiDef",
        "hud_drawHud", "hud_enable", "hud_fade_ammodisplay", "hud_fade_compass", "hud_fade_offhand",
        "hud_health_pulserate_injured", "hud_health_startpulse_injured", "igs_crossgame", "igs_fo", "igs_s1",
        "igs_shp", "igs_smappacks", "igs_sosp", "igs_sripper", "igs_sve",
        "igs_svp", "igs_svr", "igs_svs", "igs_swap", "igs_swp",
        "igs_td", "in_mouse", "intro", "iotd_active", "iotd_retry",
        "isMatchMakingGame", "jump_enableFallDamage", "jump_slowdownEnable", "laserDebug", "laserFlarePct_alt",
        "laserLight", "laserLightWithoutNightvision", "lb_minrefresh", "lb_readDelay", "lb_throttle_time",
        "lb_window", "live_displayLogOnErrorReason", "live_qosec_minprobes", "livestreaming_active", "loading_sre_fatal",
        "loc_language", "loc_translate", "log_party_state", "logger_dev", "lowAmmoWarningPulseMin",
        "lui_FFotDSupportEnabled", "LUI_MemErrorsFatal", "lui_menuFlowEnabled", "lui_splitscreensignin_menu", "lui_splitscreenupscaling",
        "lui_systemlink_menu", "LUI_WorkerCmdGC", "lui_xboxlive_menu", "m_filter", "mapPackMPGroupFourFlags",
        "mapPackMPGroupFreeFlags", "mapPackMPGroupOneFlags", "mapPackMPGroupThreeFlags", "mapPackMPGroupTwoFlags", "mapvote_logging",
        "matchdata_active", "matchmaking_debug", "max_xp_per_match", "mdsd", "melee_debug",
        "migration_dvarErrors", "mm_skill_calculation_type", "mm_skill_enforcement", "mm_skill_strict_enforcement", "mm_sph_1",
        "mm_sph_10", "mm_sph_11", "mm_sph_12", "mm_sph_13", "mm_sph_14",
        "mm_sph_15", "mm_sph_16", "mm_sph_17", "mm_sph_18", "mm_sph_2",
        "mm_sph_3", "mm_sph_4", "mm_sph_5", "mm_sph_6", "mm_sph_7",
        "mm_sph_8", "mm_sph_9", "mm_split_population", "mm_test_type", "monkeytoy",
        "motd_store_link", "motionTrackerCenterX", "motionTrackerPingPitchAddPerEnemy", "motionTrackerPingPitchBase", "nat_autoOpen",
        "nat_open", "nat_upnp", "netinfo_logging", "nightVisionDisableEffects", "onlinegame",
        "overrideNVGModelWithKnife", "overtimeTimeLimit", "p2pAuth_allow_kick", "p2pAuth_allow_steam_p2p", "p2pAuth_disable",
        "past_title_data_active", "perk_scavengerMode", "phys_collUseEntities", "phys_frictionScale", "phys_noIslands",
        "phys_reorderConst", "physVeh_collideWithClipOnly", "physVeh_jump", "physVeh_slideReductionForHighSpeed", "pickupPrints",
        "player_breath_snd_delay", "player_current_floor", "player_stunWhiteFlash", "player_sustainAmmo", "playlist",
        "pm_bouncing", "pm_gamesetup_mode_altmodes", "pm_gamesetup_mode_altmodes_dropzone", "pm_gamesetup_mode_altmodes_gungame", "pm_gamesetup_mode_altmodes_infected",
        "pm_gamesetup_mode_altmodes_jug", "pm_gamesetup_mode_altmodes_mugger", "pm_gamesetup_mode_altmodes_oneinthechamber", "pm_gamesetup_mode_altmodes_teamjug", "pm_gamesetup_options_createdefaultclass",
        "pm_gamesetup_options_customclassrestrictions", "pm_improvedMechanics", "pm_improvedMechanicsClient", "prestige_shop_active", "profileMenuOption_blacklevel",
        "profileMenuOption_offensiveContentMode", "profileMenuOption_safeAreaHorz", "profileMenuOption_safeAreaVert", "pt_AliensReadyUpPrivateInUse", "pt_AliensReadyUpPublicInUse",
        "pt_allMembersDoQoS", "pt_logHostSelectionChance", "pt_migrateBeforeAdvertise", "pt_migrationCPUWeight", "pt_migrationThreshold",
        "pt_rejoin", "pt_useHostPingForDesirability", "pt_useMigrationWeights", "r_altModelLightingUpdate", "r_amdGPU",
        "r_apex_turbulence", "r_artUseTweaks", "r_asyncCompute", "r_autopriority", "r_blacklevel",
        "r_blur", "r_brightness", "r_cacheModelLighting", "r_cacheSModelLighting", "r_cc_desaturation1",
        "r_cc_desaturation2", "r_cc_lerp1", "r_clampLodScale", "r_cmdbuf_worker", "r_colorGradingEnable",
        "r_combinePostOpaqueFx", "r_contrast", "r_debugLineWidth", "r_defaultPatchCount", "r_desaturation",
        "r_distortion", "r_dof_enable", "r_drawSun", "r_drawWater", "r_elevatedPriority",
        "r_envMapOverride", "r_fastModelPrimaryLightLink", "r_filmAltShader", "r_filmTweakBrightness", "r_filmTweakEnable",
        "r_filmTweakInvert", "r_filmUseTweaks", "r_flushAfterExecute", "r_fog", "r_forceLetterbox4x3",
        "r_fullbright", "r_fur_shader", "r_glare_enable", "r_glare_mergeWithBloom", "r_glare_mirrorAmount",
        "r_glare_mirrorPower", "r_glare_normalAmount", "r_glare_normalPower", "r_glare_useTweaks", "r_globalGenericMaterialScale",
        "r_glow_allowed", "r_glow_allowed_script_forced", "r_hbaoBlurEnable", "r_hbaoCoarseAO", "r_hbaoDebug",
        "r_hbaoStrengthBlend", "r_hbaoStrengthFixed", "r_hbaoStrengthScale", "r_hbaoUseScriptScale", "r_hdrColorizationBeforeEmissive",
        "r_hdrSkyIntensity", "r_hdrSkyIntensityUseTweaks", "r_heroLighting", "r_hudOutlineCurvyDarkenScale", "r_hudOutlineCurvyLumScale",
        "r_hudOutlineEnable", "r_hudOutlineHaloBlurRadius", "r_hudOutlineHaloDarkenScale", "r_hudOutlineHaloLumScale", "r_hudOutlineWidth",
        "r_ignore", "r_ignoref", "r_lateAllocParamCacheAllowed", "r_letterbox4x3", "r_lightGridContrast",
        "r_lightGridEnableTweaks", "r_lightGridSHBands", "r_lightGridUseTweakedValues", "r_litSurfaceHDRScalar", "r_loadForRenderer",
        "r_lockPvs", "r_lodBiasRigid", "r_lodBiasSkinned", "r_lodScaleRigid", "r_lodScaleSkinned",
        "r_materialBloomDesaturation", "r_materialBloomHQDesaturation", "r_materialBloomHQEnable", "r_materialBloomHQScriptMasterEnable", "r_materialBloomIntensity",
        "r_materialBloomPinch", "r_materialBloomUseTweaks", "r_mbCameraRotationInfluence", "r_mbCameraTranslationInfluence", "r_mbEnableA",
        "r_mbFastEnable", "r_mbFastEnableA", "r_mbModelVelocityScalar", "r_mbStaticVelocityScalar", "r_mbViewModelEnable",
        "r_mbViewModelVelocityScalar", "r_monitor", "r_msaaEnable", "r_multiGPU", "r_nvidiaGPU",
        "r_nvidiaGPUCount", "r_offchipTessellationAllowed", "r_offchipTessellationWaveThreshold", "r_omitUnusedRenderTargets", "r_outdoor",
        "r_patchCountAllowed", "r_picmip", "r_picmip_bump", "r_picmip_manual", "r_picmip_spec",
        "r_picmip_water", "r_polygonOffsetClamp", "r_portalBevelsOnly", "r_portalWalkLimit", "r_postfxMacroclutEnable",
        "r_postfxMacroclutWorker", "r_predatorAllyPostBrightness", "r_predatorAllyPostContrast", "r_predatorColdBrightness", "r_predatorColdContrast",
        "r_predatorColdCycleFreq", "r_predatorColdCycleMin", "r_predatorColdHueRot", "r_predatorColdOutputColorBias", "r_predatorColdPosterBias",
        "r_predatorColdPosterBiasSpeed", "r_predatorColdSaturation", "r_predatorDisable", "r_predatorEnemyHueRot", "r_predatorEnemyOutputColorBias",
        "r_predatorEnemyPostBrightness", "r_predatorEnemyPostContrast", "r_predatorForce", "r_predatorHotCycleFreq", "r_predatorHotCycleMax",
        "r_predatorHotCycleMin", "r_predatorHotCyclePhase", "r_predatorHotPosterBias", "r_preloadShaders", "r_primaryLightTweakDiffuseStrength",
        "r_primaryLightTweakDiffuseStrength_NG", "r_primaryLightTweakSpecularStrength", "r_primaryLightTweakSpecularStrength_NG", "r_primaryLightUseTweaks", "r_primaryLightUseTweaks_NG",
        "r_reactiveMotionHelicopterLimit", "r_reactiveMotionPlayerHeightAdjust", "r_reactiveMotionWindAreaScale", "r_reactiveMotionWindStrength", "r_reactiveTurbulenceEnable",
        "r_rimLightBias", "r_rimLightDiffuseIntensity", "r_rimLightPower", "r_rimLightSpecIntensity", "r_rimLightUseTweaks",
        "r_scaleViewport", "r_showBlurScene", "r_showBlurSceneScissor", "r_showCharacterSceneTexture", "r_showLightGrid",
        "r_showMissingLightGrid", "r_showModelLightingLowWaterMark", "r_showPIPTexture", "r_showPortals", "r_showPortalsOverview",
        "r_singleCell", "r_skipPvs", "r_sky_fog_intensity", "r_sky_fog_min_angle", "r_skyFogUseTweaks",
        "r_smodelInstancedRenderer", "r_smp_backend", "r_smp_worker", "r_smp_worker_thread0", "r_smp_worker_thread1",
        "r_smp_worker_thread2", "r_smp_worker_thread3", "r_smp_worker_thread4", "r_smp_worker_thread5", "r_smp_worker_thread6",
        "r_smp_worker_thread7", "r_spotLightEntityShadows", "r_spotLightShadows", "r_ssaoBlurStep", "r_ssaoDiminish",
        "r_ssaoMinPixelWidth", "r_ssaoPower", "r_ssaoScriptScale", "r_ssaoUseScriptScale", "r_ssaoUseTweaks",
        "r_sse_skinning", "r_subdiv", "r_subdomainScale", "r_sun_from_dvars", "r_sunflare_fadein",
        "r_sunflare_fadeout", "r_sunflare_max_alpha", "r_sunflare_min_size", "r_sunshadowmap_cmdbuf_worker", "r_surfaceHDRScalarUseTweaks",
        "r_tessellationHeightAuto", "r_tessellationHeightScale", "r_tessellationHybrid", "r_tessellationLodBias", "r_texFilterAnisoMin",
        "r_texFilterDisable", "r_texFilterMipBias", "r_texFilterProbeBilinear", "r_thermalColorOffset", "r_thermalDetailScale",
        "r_txaa", "r_txaaDebug", "r_txaaLimitPixels1", "r_umbraExclusive", "r_umbraUseDpvsCullDist",
        "r_unlitSurfaceHDRScalar", "r_useComputeSkinning", "r_useLayeredMaterials", "r_useShadowGeomOpt", "r_vc_makelog",
        "r_vc_showlog", "r_viewModelPrimaryLightTweakDiffuseStrength", "r_viewModelPrimaryLightTweakDiffuseStrength_NG", "r_viewModelPrimaryLightTweakSpecularStrength", "r_viewModelPrimaryLightTweakSpecularStrength_NG",
        "r_viewModelPrimaryLightUseTweaks", "r_viewModelPrimaryLightUseTweaks_NG", "r_volumeLightScatter", "r_volumeLightScatterDepthAttenFar", "r_volumeLightScatterDepthAttenNear",
        "r_volumeLightScatterLinearAtten", "r_volumeLightScatterQuadraticAtten", "r_volumeLightScatterUseTweaks", "r_vsync", "r_zfar",
        "radarjamSinCurve", "radius_damage_debug", "ragdoll_debug", "ragdoll_dump_anims", "ragdoll_enable",
        "ragdoll_jitter_scale", "ragdoll_rotvel_scale", "relay_disconnectOnFailedRetries", "relay_isEnabled", "requireOpenNat",
        "reset_mm_data", "restrictMapPacksToGroups", "safeArea_adjusted_horizontal", "safeArea_adjusted_vertical", "scr_aliens_casual",
        "scr_aliens_hardcore", "scr_aliens_infinite", "scr_aliens_numlives", "scr_aliens_playerrespawndelay", "scr_aliens_promode",
        "scr_aliens_ricochet", "scr_aliens_roundlimit", "scr_aliens_timelimit", "scr_aliens_waverespawndelay", "scr_aliens_winlimit",
        "scr_aliens_xpscale", "scr_altBlitzSpawns", "scr_altFFASpawns", "scr_anchorSpawns", "scr_blitz_numlives",
        "scr_blitz_playerrespawndelay", "scr_blitz_promode", "scr_blitz_roundswitch", "scr_blitz_waverespawndelay", "scr_blitz_winlimit",
        "scr_chaos_mode", "scr_conf_numlives", "scr_conf_playerrespawndelay", "scr_conf_promode", "scr_conf_roundlimit",
        "scr_conf_waverespawndelay", "scr_conf_winlimit", "scr_cranked_numlives", "scr_cranked_playerrespawndelay", "scr_cranked_promode",
        "scr_cranked_roundlimit", "scr_cranked_teambased", "scr_cranked_waverespawndelay", "scr_cranked_winlimit", "scr_defcon",
        "scr_diehard", "scr_disableClientSpawnTraces", "scr_dm_numlives", "scr_dm_playerrespawndelay", "scr_dm_promode",
        "scr_dm_roundlimit", "scr_dm_waverespawndelay", "scr_dm_winlimit", "scr_dom_numlives", "scr_dom_playerrespawndelay",
        "scr_dom_promode", "scr_dom_roundlimit", "scr_dom_timelimit", "scr_dom_waverespawndelay", "scr_dom_winlimit",
        "scr_explBulletMod", "scr_frontlineSpawns", "scr_game_allowkillcam", "scr_game_deathpointloss", "scr_game_forceuav",
        "scr_game_hardpoints", "scr_game_onlyheadshots", "scr_game_perks", "scr_game_spectatetype", "scr_game_suicidepointloss",
        "scr_gameended", "scr_grind_numlives", "scr_grind_playerrespawndelay", "scr_grind_promode", "scr_grind_roundlimit",
        "scr_grind_waverespawndelay", "scr_grind_winlimit", "scr_grnd_numlives", "scr_grnd_playerrespawndelay", "scr_grnd_promode",
        "scr_grnd_roundlimit", "scr_grnd_waverespawndelay", "scr_grnd_winlimit", "scr_gun_winlimit", "scr_hardcore",
        "scr_hardpoint_allowartillery", "scr_hardpoint_allowhelicopter", "scr_hardpoint_allowuav", "scr_horde_numlives", "scr_horde_playerrespawndelay",
        "scr_horde_promode", "scr_horde_roundlimit", "scr_horde_scorelimit", "scr_horde_timelimit", "scr_horde_waverespawndelay",
        "scr_horde_winlimit", "scr_infect_numlives", "scr_infect_playerrespawndelay", "scr_infect_promode", "scr_infect_roundlimit",
        "scr_infect_waverespawndelay", "scr_infect_winlimit", "scr_mugger_numlives", "scr_mugger_playerrespawndelay", "scr_mugger_promode",
        "scr_mugger_roundlimit", "scr_mugger_waverespawndelay", "scr_mugger_winlimit", "scr_nukeCancelMode", "scr_oldschool",
        "scr_player_forcerespawn", "scr_player_numlives", "scr_player_respawndelay", "scr_player_suicidespawndelay", "scr_playlist_type",
        "scr_RequiredMapAspectratio", "scr_restxp_enable", "scr_restxp_timescale", "scr_sd_multibomb", "scr_sd_numlives",
        "scr_sd_playerrespawndelay", "scr_sd_promode", "scr_sd_roundlimit", "scr_sd_scorelimit", "scr_sd_waverespawndelay",
        "scr_siege_numlives", "scr_siege_playerrespawndelay", "scr_siege_precap", "scr_siege_promode", "scr_siege_roundlimit",
        "scr_siege_rushtimer", "scr_siege_scorelimit", "scr_siege_waverespawndelay", "scr_sotf_crateamount", "scr_sotf_ffa_crategunamount",
        "scr_sotf_ffa_numlives", "scr_sotf_ffa_playerrespawndelay", "scr_sotf_ffa_promode", "scr_sotf_ffa_roundlimit", "scr_sotf_ffa_waverespawndelay",
        "scr_sotf_ffa_winlimit", "scr_sotf_numlives", "scr_sotf_playerrespawndelay", "scr_sotf_promode", "scr_sotf_roundlimit",
        "scr_sotf_waverespawndelay", "scr_sotf_winlimit", "scr_sr_multibomb", "scr_sr_numlives", "scr_sr_playerrespawndelay",
        "scr_sr_promode", "scr_sr_roundlimit", "scr_sr_scorelimit", "scr_sr_waverespawndelay", "scr_team_fftype",
        "scr_team_kickteamkillers", "scr_team_respawntime", "scr_team_teamkillpointloss", "scr_thirdPerson", "scr_tispawndelay",
        "scr_trackPlayerAbilities", "scr_war_halftime", "scr_war_numlives", "scr_war_playerrespawndelay", "scr_war_promode",
        "scr_war_roundlimit", "scr_war_roundswitch", "scr_war_waverespawndelay", "scr_war_winlimit", "scr_xpscale",
        "screenshots_active", "sentry_placement_debug", "session_immediateDeleteTinySessions", "session_modify_retry_on_failure", "session_nonblocking",
        "slide_enable", "sm_cameraOffset", "sm_dynlightAllSModels", "sm_enable", "sm_fastSunShadow",
        "sm_polygonOffsetClamp", "sm_qualitySpotShadow", "sm_spotDistCull", "sm_spotEnable", "sm_spotLightScoreModelScale",
        "sm_spotShadowFadeTime", "sm_strictCull", "sm_sunEnable", "sm_sunShadowCenterMode", "sm_sunShadowScale",
        "sm_sunShadowScaleLocked", "snd_dopplerAuditionEnable", "snd_dopplerEnable", "snd_enable2D", "snd_enable3D",
        "snd_enableEq", "snd_enableReverb", "snd_enableStream", "snd_errorOnMissing", "snd_newWhizby",
        "snd_touchStreamFilesOnLoad", "snd_useHardOuterEntchannelPriorities", "snd_volume", "speech_active", "splitscreen",
        "stringtable_debug", "svwp", "sys_smp_allowed", "sys_SSE", "systemlink",
        "tb_report", "team_rebalance", "theater_active", "tracer_explosiveOverride", "tracer_stoppingPowerOverride",
        "transients_verbose", "ui_ability_end_milliseconds", "ui_ability_recharging", "ui_ability_timer", "ui_ac130",
        "ui_ac130_105mm_ammo", "ui_ac130_25mm_ammo", "ui_ac130_40mm_ammo", "ui_ac130_coord1_posx", "ui_ac130_coord1_posy",
        "ui_ac130_coord1_posz", "ui_ac130_coord2_posx", "ui_ac130_coord2_posy", "ui_ac130_coord2_posz", "ui_ac130_coord3_posx",
        "ui_ac130_coord3_posy", "ui_ac130_coord3_posz", "ui_ac130_darken", "ui_ac130_thermal", "ui_ac130_use_time",
        "ui_ac130_weapon", "ui_adrenaline", "ui_allow_classchange", "ui_allow_controlschange", "ui_allow_teamchange",
        "ui_allowvote", "ui_altscene", "ui_autodetectGamepad", "ui_autodetectGamepadDone", "ui_browserShowDedicated",
        "ui_browserShowEmpty", "ui_browserShowFull", "ui_changeclass_menu_open", "ui_changeteam_menu_open", "ui_cinematicsTimestamp",
        "ui_class_menu_open", "ui_controls_menu_open", "ui_currentMap", "ui_debugMode", "ui_disableInGameStore",
        "ui_disableTokenRedemption", "ui_drawCrosshair", "ui_editSquadMemberIndex", "ui_eyes_on_end_milliseconds", "ui_friendlyfire",
        "ui_halftime", "ui_hud_hardcore", "ui_hud_obituaries", "ui_hud_showobjicons", "ui_inhostmigration",
        "ui_joinGametype", "ui_juiced_end_milliseconds", "ui_killstreak_show_selections", "ui_mousePitch", "ui_multiplayer",
        "ui_netGametype", "ui_netSource", "ui_numteams", "ui_onlineRequired", "ui_opensummary",
        "ui_override_halftime", "ui_overtime", "ui_partyFull", "ui_player_blue_eggs", "ui_player_green_eggs",
        "ui_player_money", "ui_player_perks", "ui_player_purple_eggs", "ui_player_red_eggs", "ui_player_yellow_eggs",
        "ui_playlistActionButtonAlpha", "ui_promotion", "ui_reaper_ammocount", "ui_regen_faster_end_milliseconds", "ui_showBranding",
        "ui_showDLCMaps", "ui_showInfo", "ui_showList", "ui_showmap", "ui_showMinimap",
        "ui_squad_mode", "ui_textScrollPauseStart", "uiscript_debug", "use_filtered_query_pass", "use_weighted_dlc_exactmatch_pass",
        "use_weighted_pass", "useonlinestats", "useRelativeTeamColors", "useStatsGroups", "useTagFlashSilenced",
        "using_mlg", "veh_aiOverSteerScale", "vehCam_freeLook", "vehDroneDebugDrawPath", "vehHelicopterDecelerationSide",
        "vehHelicopterHeadSwayDontSwayTheTurret", "vehHelicopterInvertUpDown", "vehHelicopterLookaheadTime", "vehHelicopterPitchOffset", "vehHelicopterScaleMovement",
        "vehHelicopterSoftCollisions", "vehHelicopterTiltFromControllerAxes", "vehHelicopterTiltFromFwdAndYaw", "vehHelicopterTiltFromFwdAndYaw_VelAtMaxTilt", "vehHelicopterTiltFromVelocity",
        "vehicle_debug_render_spline_plane", "vid_xpos", "vid_ypos", "viewModelDebugNotetracks", "viewModelHacks",
        "waypointDebugDraw", "waypointOffscreenPadRight", "waypointOffscreenPadTop", "waypointOffscreenRoundedCorners", "waypointOffscreenScaleSmallest",
        "waypointScreenCenterFadeAdsMin", "wideScreen", "winvoice_loopback", "winvoice_mic_mute", "winvoice_mic_scaler",
        "winvoice_save_voice"
    ];
}

maxix_get_editable_numeric_dvars()
{
    return [
        "aci", "agent_jumpGravity", "agent_jumpWallGravity", "agent_jumpWallSpeed", "aim_target_sentient_radius",
        "badHost_detectMinServerTime", "badhost_maxDoISuckFrames", "bg_alienBulletExplRadius", "bg_bulletExplRadius", "bg_idleSwingSpeed",
        "bg_shock_lookControl_fadeTime", "bg_shock_screenBlurBlendFadeTime", "bg_shock_screenBlurBlendTime", "bg_shock_soundFadeInTime", "bg_shock_soundFadeOutTime",
        "bg_shock_soundLoopEndDelay", "bg_shock_soundLoopFadeTime", "bg_shock_soundModEndDelay", "bg_shock_soundWetLevel", "bg_shock_viewKickFadeTime",
        "bg_shock_viewKickPeriod", "bg_shock_volume_aircraft", "bg_shock_volume_alarm", "bg_shock_volume_ambdist1", "bg_shock_volume_ambdist2",
        "bg_shock_volume_ambient", "bg_shock_volume_announcer", "bg_shock_volume_auto", "bg_shock_volume_auto2", "bg_shock_volume_auto2d",
        "bg_shock_volume_autodog", "bg_shock_volume_body", "bg_shock_volume_body2d", "bg_shock_volume_bulletflesh1", "bg_shock_volume_bulletflesh1npc",
        "bg_shock_volume_bulletflesh1npc_npc", "bg_shock_volume_bulletflesh2", "bg_shock_volume_bulletflesh2npc", "bg_shock_volume_bulletflesh2npc_npc", "bg_shock_volume_bulletimpact",
        "bg_shock_volume_bulletwhizbyin", "bg_shock_volume_bulletwhizbyout", "bg_shock_volume_effects1", "bg_shock_volume_effects2", "bg_shock_volume_effects2d1",
        "bg_shock_volume_effects2d2", "bg_shock_volume_effects2dlim", "bg_shock_volume_effects3", "bg_shock_volume_element", "bg_shock_volume_element2d",
        "bg_shock_volume_element_ext", "bg_shock_volume_element_int", "bg_shock_volume_element_lim", "bg_shock_volume_explosion1", "bg_shock_volume_explosion2",
        "bg_shock_volume_explosion3", "bg_shock_volume_explosion4", "bg_shock_volume_explosion5", "bg_shock_volume_explosiondist1", "bg_shock_volume_explosiondist2",
        "bg_shock_volume_explosiveimpact", "bg_shock_volume_foley_dog_mvmt", "bg_shock_volume_foley_dog_step", "bg_shock_volume_foley_npc_mvmt", "bg_shock_volume_foley_npc_step",
        "bg_shock_volume_foley_npc_weap", "bg_shock_volume_foley_plr_mvmt", "bg_shock_volume_foley_plr_step", "bg_shock_volume_foley_plr_step_unres", "bg_shock_volume_foley_plr_weap",
        "bg_shock_volume_hurt", "bg_shock_volume_item", "bg_shock_volume_local", "bg_shock_volume_local2", "bg_shock_volume_local3",
        "bg_shock_volume_menulim1", "bg_shock_volume_menulim2", "bg_shock_volume_mission", "bg_shock_volume_missionfx", "bg_shock_volume_music",
        "bg_shock_volume_music_emitter", "bg_shock_volume_musicnopause", "bg_shock_volume_nonshock", "bg_shock_volume_nonshock2", "bg_shock_volume_norestrict",
        "bg_shock_volume_norestrict2d", "bg_shock_volume_physics", "bg_shock_volume_player1", "bg_shock_volume_player2", "bg_shock_volume_plr_weap_fire_2d",
        "bg_shock_volume_plr_weap_mech_2d", "bg_shock_volume_reload", "bg_shock_volume_reload2d", "bg_shock_volume_vehicle", "bg_shock_volume_vehicle2d",
        "bg_shock_volume_vehiclelimited", "bg_shock_volume_voice", "bg_shock_volume_voice_dog", "bg_shock_volume_voice_dog_attack", "bg_shock_volume_voice_dog_dist",
        "bg_shock_volume_weapon", "bg_shock_volume_weapon2d", "bg_shock_volume_weapon_dist", "bg_shock_volume_weapon_drone", "bg_shock_volume_weapon_mid",
        "bg_swingSpeed", "bg_torsoSwingSpeed", "cg_airstrikeKillCamFarBlur", "cg_airstrikeKillCamFarBlurDist", "cg_airstrikeKillCamFarBlurStart",
        "cg_airstrikeKillCamFov", "cg_airstrikeKillCamNearBlur", "cg_airstrikeKillCamNearBlurEnd", "cg_centertime", "cg_chatHeight",
        "cg_chatTime", "cg_crosshairAlphaMin", "cg_cullBulletAngle", "cg_cursorHints", "cg_drawCrosshairNamesPosX",
        "cg_drawCrosshairNamesPosY", "cg_errordecay", "cg_explosiveKillCamBackDist", "cg_explosiveKillCamGroundBackDist", "cg_explosiveKillCamGroundUpDist",
        "cg_explosiveKillCamStopDecelDist", "cg_explosiveKillCamStopDist", "cg_explosiveKillCamUpDist", "cg_explosiveKillCamWallOutDist", "cg_explosiveKillCamWallSideDist",
        "cg_flashbangNameFadeIn", "cg_flashbangNameFadeOut", "cg_fov", "cg_friendlyNameFadeOut", "cg_gameBoldMessageWidth",
        "cg_gameMessageWidth", "cg_headIconMinScreenRadius", "cg_hearKillerTime", "cg_hearVictimTime", "cg_heliKillCamFarBlur",
        "cg_heliKillCamFarBlurDist", "cg_heliKillCamFarBlurStart", "cg_heliKillCamFov", "cg_heliKillCamNearBlur", "cg_heliKillCamNearBlurEnd",
        "cg_hintFadeTime", "cg_hudDamageIconHeight", "cg_hudDamageIconOffset", "cg_hudDamageIconTime", "cg_hudDamageIconWidth",
        "cg_hudGrenadeIconHeight", "cg_hudGrenadeIconMaxHeight", "cg_hudGrenadeIconMaxRangeFlash", "cg_hudGrenadeIconMaxRangeFrag", "cg_hudGrenadeIconOffset",
        "cg_hudGrenadeIconWidth", "cg_hudGrenadePointerHeight", "cg_hudGrenadePointerPulseFreq", "cg_hudGrenadePointerPulseMax", "cg_hudGrenadePointerPulseMin",
        "cg_hudGrenadePointerWidth", "cg_hudLighting_basic_specExponent", "cg_hudLighting_blood_ambientLumOffset", "cg_hudLighting_blood_ambientLumScale", "cg_hudLighting_blood_specExponent",
        "cg_hudLighting_blood_specLumOffset", "cg_hudLighting_blood_specLumScale", "cg_hudLighting_fadeSharpness", "cg_hudMapBorderWidth", "cg_hudMapFriendlyHeight",
        "cg_hudMapFriendlyWidth", "cg_hudMapPlayerHeight", "cg_hudMapPlayerWidth", "cg_hudMapRadarLineThickness", "cg_hudObjectiveTextScale",
        "cg_hudProneY", "cg_hudSplitscreenCompassElementScale", "cg_invalidCmdHintBlinkInterval", "cg_invalidCmdHintDuration", "cg_javelinKillCamCloseZDist",
        "cg_javelinKillCamDownDist", "cg_javelinKillCamFov", "cg_javelinKillCamLookLerpDist", "cg_javelinKillCamPassDist", "cg_javelinKillCamPassTime",
        "cg_javelinKillCamUpDist", "cg_killCamDefaultLerpTime", "cg_killCamTurretLerpTime", "cg_mapLocationSelectionCursorSpeed", "cg_minCullBulletDist",
        "cg_overheadIconSize", "cg_overheadNamesFarDist", "cg_overheadNamesFarScale", "cg_overheadNamesFont", "cg_overheadNamesMaxDist",
        "cg_overheadNamesNearDist", "cg_overheadNamesSize", "cg_overheadRankSize", "cg_remoteMissileKillCamBackDist", "cg_remoteMissileKillCamUpDist",
        "cg_rocketKillCamBackDist", "cg_rocketKillCamUpDist", "cg_scoreboardBannerHeight", "cg_scoreboardHeaderFontScale", "cg_scoreboardHeight",
        "cg_scoreboardItemHeight", "cg_scoreboardPingHeight", "cg_scoreboardPingWidth", "cg_scoreboardRankFontScale", "cg_scoreboardScrollStep",
        "cg_scoreboardTextOffset", "cg_scoreboardWidth", "cg_subtitleMinTime", "cg_subtitleWidthStandard", "cg_subtitleWidthWidescreen",
        "cg_turretKillCamBackDist", "cg_turretKillCamFov", "cg_turretKillCamUpDist", "cg_turretRemoteKillCamBackDist", "cg_turretRemoteKillCamFov",
        "cg_turretRemoteKillCamUpDist", "cg_viewZSmoothingMax", "cg_viewZSmoothingTime", "cg_waterSheeting_magnitude", "cg_waterSheeting_radius",
        "cg_weapHitCullAngle", "cg_weaponVisInterval", "cg_youInKillCamSize", "com_maxFrameTime", "compassECoordCutoff",
        "compassFriendlyHeight", "compassFriendlyWidth", "compassMaxRange", "compassMinRadius", "compassMinRange",
        "compassObjectiveArrowHeight", "compassObjectiveArrowOffset", "compassObjectiveArrowRotateDist", "compassObjectiveArrowWidth", "compassObjectiveDetailDist",
        "compassObjectiveHeight", "compassObjectiveIconHeight", "compassObjectiveIconWidth", "compassObjectiveMaxHeight", "compassObjectiveMaxRange",
        "compassObjectiveMinHeight", "compassObjectiveNearbyDist", "compassObjectiveNumRings", "compassObjectiveRingSize", "compassObjectiveRingTime",
        "compassObjectiveTextHeight", "compassObjectiveTextScale", "compassObjectiveWidth", "compassPlayerHeight", "compassPlayerWidth",
        "compassRadarLineThickness", "compassRadarPingFadeTime", "compassSoundPingFadeTime", "compassTickertapeStretch", "con_gameMsgWindow0FadeInTime",
        "con_gameMsgWindow0FadeOutTime", "con_gameMsgWindow0LineCount", "con_gameMsgWindow0MsgTime", "con_gameMsgWindow0ScrollTime", "con_gameMsgWindow0SplitscreenScale",
        "con_gameMsgWindow1FadeInTime", "con_gameMsgWindow1FadeOutTime", "con_gameMsgWindow1MsgTime", "con_gameMsgWindow1ScrollTime", "con_gameMsgWindow1SplitscreenScale",
        "con_gameMsgWindow2FadeInTime", "con_gameMsgWindow2FadeOutTime", "con_gameMsgWindow2LineCount", "con_gameMsgWindow2MsgTime", "con_gameMsgWindow2ScrollTime",
        "con_gameMsgWindow2SplitscreenScale", "con_gameMsgWindow3FadeInTime", "con_gameMsgWindow3FadeOutTime", "con_gameMsgWindow3LineCount", "con_gameMsgWindow3MsgTime",
        "con_gameMsgWindow3ScrollTime", "con_gameMsgWindow3SplitscreenScale", "con_typewriterDecayDuration", "con_typewriterDecayStartTime", "con_typewriterPrintSpeed",
        "counterDownloadInterval", "counterUploadInterval", "demonwareConsideredConnectedTime", "drawEntityCountSize", "drawKillcamDataSize",
        "ds_dcid", "ds_dcid_override", "ds_introRequestTimeout", "ds_keepaliveInterval", "ds_keepaliveTimeout",
        "ds_parklist", "ds_pingclient_maxpings", "ds_pingclient_maxpings_per_tick", "ds_pingclient_minpings", "ds_pingclient_resend_ms",
        "ds_serverAcquireTimeout", "ds_serverAcquisitionPeriod", "ds_serverConnectTimeout", "ds_serverListExpiryPeriod", "entitlements_config_file_max_retry_time",
        "entitlements_config_file_retry_step", "entitlements_cool_off_time", "entitlements_key_archive_max_retry_time", "entitlements_key_archive_retry_step", "extinctionBonus_period",
        "FoFIconMaxSize", "FoFIconMinSize", "FoFIconScale", "FoFIconSpawnTimeFade", "fx_marks_nearlimit",
        "fx_maxNumApexFx", "fx_visMinTraceDist", "g_clonePlayerMaxVelocity", "g_dropForwardSpeed", "g_dropHorzSpeedRand",
        "g_dropUpSpeedBase", "g_dropUpSpeedRand", "g_fogHalfDistReadOnly", "g_friendlyfireDist", "g_friendlyNameDist",
        "g_gravity", "g_knockback", "g_mantleBlockTimeBuffer", "g_maxDroppedWeapons", "g_minGrenadeDamageSpeed",
        "g_playerCollisionEjectSpeed", "g_speed", "g_sunFogEndFadeAngleReadOnly", "g_useholdspawndelay", "g_useholdtime",
        "g_voiceChatTalkingDuration", "glass_damageToDestroy", "glass_damageToWeaken", "glass_fall_gravity", "glass_fringe_maxcoverage",
        "glass_fringe_maxsize", "glass_fx_chance", "glass_hinge_friction", "glass_max_pieces_per_frame", "glass_max_shatter_fx_per_frame",
        "glass_meleeDamage", "glass_physics_chance", "glass_physics_maxdist", "glass_radiusDamageMultiplier", "glass_shard_maxsize",
        "glass_shattered_scale", "glass_trace_interval", "gpad_button_deadzone", "gpad_menu_scroll_delay_first", "gpad_menu_scroll_delay_rest_accel",
        "gpad_menu_scroll_delay_rest_end", "gpad_menu_scroll_delay_rest_start", "gpad_stick_deadzone_max", "gpad_stick_deadzone_min", "gpad_stick_pressed",
        "gpad_stick_pressed_hysteresis", "groupDownloadInterval", "groupUploadInterval", "heli_barrelMaxVelocity", "heli_barrelRotation",
        "heli_barrelSlowdown", "hud_bloodOverlayLerpRate", "hud_deathQuoteFadeTime", "hud_fade_healthbar", "hud_fade_sprint",
        "hud_flash_period_offhand", "hud_flash_time_offhand", "hud_health_pulserate_critical", "hud_health_startpulse_critical", "hudElemPausedBrightness",
        "igs_announcer", "jump_height", "jump_ladderPushVel", "jump_spreadAdd", "laserEndOffset",
        "laserFlarePct", "laserLightBeginOffset", "laserLightBodyTweak", "laserLightEndOffset", "laserLightRadius",
        "laserLightRadius_alt", "laserRadius", "laserRadius_alt", "laserRange", "laserRange_alt",
        "laserRangePlayer", "lb_maxrows", "lb_times_in_window", "live_qosec_firstupdatems", "live_qosec_lastupdatems",
        "live_qosec_maxtime", "live_qosec_minpercent", "lobby_animationSpeed", "lobby_animationTilesHigh", "lobby_animationTilesWide",
        "lobby_numAnimationFrames", "log_host_migration_chance", "log_mapvote_chance", "log_teambalance_chance", "lowAmmoWarningPulseFreq",
        "lowAmmoWarningPulseMax", "lsp_enumertion_max_retry_time", "lsp_enumertion_retry_step", "m_forward", "m_pitch",
        "m_side", "m_yaw", "masterServerPort", "match_making_telemetry_chance", "matchdata_maxcompressionbuffer",
        "maxVoicePacketsPerSec", "maxVoicePacketsPerSecForServer", "min_wait_for_players", "missileRemoteFOV", "missileRemoteSteerPitchRate",
        "missileRemoteSteerYawRate", "mm_country_code", "mm_skill_lower_bucket", "mm_skill_type", "mm_skill_upper_bucket",
        "motionTrackerBlurDuration", "motionTrackerCenterY", "motionTrackerPingFadeTime", "motionTrackerPingPitchNearby", "motionTrackerPingSize",
        "nightVisionFadeInOutTime", "nightVisionPowerOnTime", "num_available_map_packs", "objectiveFontSize", "objectiveTextOffsetY",
        "painVisionLerpOutRate", "painVisionTriggerHealth", "past_title_data_read_failure_interval_hours", "past_title_data_read_success_interval_hours", "perk_armorPiercingDamage",
        "perk_blastShieldClampHP", "perk_blastShieldClampHP_HC", "perk_blastShieldScale", "perk_blastShieldScale_HC", "perk_bulletPenetrationMultiplier",
        "perk_extendedMagsMGAmmo", "perk_extendedMagsPistolAmmo", "perk_extendedMagsRifleAmmo", "perk_extendedMagsSMGAmmo", "perk_extendedMagsSpreadAmmo",
        "perk_extraBreath", "perk_fastRegenRate", "perk_fastRegenWaitMS", "perk_fastSnipeScale", "perk_footstepVolumeAlly",
        "perk_footstepVolumeEnemy", "perk_footstepVolumePlayer", "perk_footstepVolumeSelectiveHearingMin", "perk_improvedExtraBreath", "perk_lightWeightViewBobScale",
        "perk_parabolicAngle", "perk_parabolicRadius", "perk_quickDrawSpeedScale", "perk_quickDrawSpeedScaleSniper", "perk_sprintMultiplier",
        "perk_sprintRecoveryMultiplierActual", "perk_sprintRecoveryMultiplierVisual", "perk_weapRateMultiplier", "perk_weapReloadMultiplier", "perk_weapSpreadMultiplier",
        "phys_autoDisableAngular", "phys_autoDisableFastAngular", "phys_autoDisableFastLinear", "phys_autoDisableFastTime", "phys_autoDisableLinear",
        "phys_autoDisableTime", "phys_bulletSpinScale", "phys_bulletUpBias", "phys_cfm", "phys_contact_cfm",
        "phys_contact_cfm_ragdoll", "phys_contact_cfm_vehicle", "phys_contact_cfm_vehicleSoft", "phys_contact_erp", "phys_contact_erp_ragdoll",
        "phys_contact_erp_vehicle", "phys_contact_erp_vehicleSoft", "phys_csl", "phys_dragAngular", "phys_dragLinear",
        "phys_erp", "phys_gravity", "phys_gravity_ragdoll", "phys_gravityChangeWakeupRadius", "phys_jitterMaxMass",
        "phys_joint_cfm", "phys_joint_stop_cfm", "phys_joint_stop_erp", "phys_jointPullThreshold", "phys_mcv",
        "phys_mcv_ragdoll", "phys_mcv_vehicle", "phys_qsi", "physVeh_explodeForce", "physVeh_explodeSpinScale",
        "physVeh_minImpactMomentum", "physVeh_pathConstraintCfm", "physVeh_pathConstraintErp", "physVeh_StepsPerFrame", "player_breath_snd_lerp",
        "player_MGUseRadius", "player_throwbackInnerRadius", "player_throwbackOuterRadius", "player_useRadius", "playercard_cache_download_max_retry_time",
        "playercard_cache_download_retry_step", "playercard_cache_upload_max_retry_time", "playercard_cache_upload_retry_step", "playercard_cache_validity_life", "playerPositionRecordSampleTime",
        "playListUpdateCheckMinutes", "profileMenuOption_sensitivity", "profileMenuOption_volume", "protocol", "pt_AliensReadyUpPublicStartTimerLength",
        "pt_allMembersDoQoSTimeout", "pt_backoutOnClientPresence", "pt_connectAttempts", "pt_connectTimeout", "pt_currentSearchTier",
        "pt_defaultSearchTier", "pt_gameStartTimerLength", "pt_maxSearchTier", "pt_memberTimeout", "pt_migrationBandwidthBonusPing",
        "pt_migrationBandwidthBonusThreshold", "pt_migrationNotInstalledWeight", "pt_migrationPingBad", "pt_migrationPingWeight", "pt_migrationQuitsBad",
        "pt_migrationQuitsWeight", "pt_migrationRAMWeight", "pt_migrationUploadBad", "pt_migrationUploadWeight", "pt_migrationWifiPenalty",
        "pt_msPerTier", "pt_percentUnacceptableQoS", "pt_pregameStartTimerLength", "pt_reservedAnonymousSlotTime", "pt_reservedCommittedSlotTime",
        "pt_reservedJoiningSlotTime", "pt_searchConnectAttempts", "pt_searchPauseTime", "pt_searchRandomDelay", "pt_searchResultsLifetime",
        "pt_searchResultsMin", "pt_startAllowingUnacceptableQos", "pt_stillConnectingWaitTime", "r_adaptiveSubdivBaseFactor", "r_adaptiveSubdivPatchFactor",
        "r_amdGPUVideoMemoryScale", "r_apexTurbulence_LOD_MaxDist", "r_apexTurbulence_LOD_MinDist", "r_apexTurbulence_LOD_MinPercent", "r_aspectRatioCustom",
        "r_atlasAnimFPS", "r_cc_lerp2", "r_diffuseColorScale", "r_displacementPatchCount", "r_displayMaxHeight",
        "r_displayMaxWidth", "r_dlightLimit", "r_dof_bias", "r_dof_farBlur", "r_dof_farEnd",
        "r_dof_farStart", "r_dof_nearBlur", "r_dof_nearEnd", "r_dof_nearStart", "r_dof_viewModelEnd",
        "r_dof_viewModelStart", "r_envMapExponent", "r_envMapMaxIntensity", "r_envMapMinIntensity", "r_envMapSunIntensity",
        "r_filmTweakContrast", "r_filmTweakDesaturation", "r_filmTweakDesaturationDark", "r_fog_depthhack_scale", "r_fxaaSubpixel",
        "r_FXAverageColorFunc", "r_glare_amountMin", "r_glare_mirrorEnd", "r_glare_mirrorStart", "r_glare_normalEnd",
        "r_glare_normalStart", "r_hbaoBias", "r_hbaoBlurSharpness", "r_hbaoDetailAO", "r_hbaoPowerExponent",
        "r_hbaoRadius", "r_hbaoSceneScale", "r_highLodDist", "r_hudOutlineAlpha0", "r_hudOutlineAlpha1",
        "r_hudOutlineCurvyBlurRadius", "r_hudOutlineCurvyDepth", "r_hudOutlineCurvyWidth", "r_imageQuality", "r_lateAllocParamCacheDefault",
        "r_lateAllocParamCacheDisplacement", "r_lateAllocParamCacheSubdiv", "r_lightCacheLessFrequentMaxDistance", "r_lightCacheLessFrequentPeriod", "r_lightGridIntensity",
        "r_lod4Dist", "r_lod5Dist", "r_lowestLodDist", "r_lowLodDist", "r_materialBloomHQGamma",
        "r_materialBloomHQHaziness", "r_materialBloomHQRadius", "r_materialBloomLuminanceCutoff", "r_materialBloomRadius", "r_mbPostfxMaxNumSamples",
        "r_mediumLodDist", "r_offchipTessellationTfThreshold", "r_outdoorFeather", "r_polygonOffsetBias", "r_polygonOffsetScale",
        "r_portalBevels", "r_portalMinClipArea", "r_portalMinRecurseDepth", "r_predatorAllyBrightness", "r_predatorAllyContrast",
        "r_predatorAllyHueRot", "r_predatorAllyOutputColorBias", "r_predatorAllyPosterHardness", "r_predatorAllySaturation", "r_predatorColdCycleMax",
        "r_predatorColdCyclePhase", "r_predatorColdPostBrightness", "r_predatorColdPostContrast", "r_predatorColdPosterColorCount", "r_predatorColdPosterHardness",
        "r_predatorEnemyBrightness", "r_predatorEnemyContrast", "r_predatorEnemyPosterHardness", "r_predatorEnemySaturation", "r_predatorHotPosterBiasSpeed",
        "r_predatorHotPosterColorCount", "r_reactiveMotionActorRadius", "r_reactiveMotionActorVelocityMax", "r_reactiveMotionEffectorStrengthScale", "r_reactiveMotionHelicopterRadius",
        "r_reactiveMotionHelicopterStrength", "r_reactiveMotionPlayerRadius", "r_reactiveMotionVelocityTailScale", "r_reactiveMotionWindAmplitudeScale", "r_reactiveMotionWindFrequencyScale",
        "r_reactiveTurbulenceVelocityClamp", "r_rimLight0Heading", "r_rimLight0Pitch", "r_SkinnedCacheSize", "r_SkinnedCacheThreshold",
        "r_sky_fog_max_angle", "r_smaaThreshold", "r_smodelInstancedThreshold", "r_specularColorScale", "r_ssaoBlurSharpness",
        "r_ssaoDepthScale", "r_ssaoDepthScaleViewModel", "r_ssaoFadeDepth", "r_ssaoGapFalloff", "r_ssaoGradientFalloff",
        "r_ssaoRejectDepth", "r_ssaoStrength", "r_ssaoWidth", "r_ssrFadeInDuration", "r_ssrPositionCorrection",
        "r_subdivLimit", "r_subdivPatchCount", "r_subdomainLimit", "r_sunblind_fadein", "r_sunblind_fadeout",
        "r_sunblind_max_angle", "r_sunblind_max_darken", "r_sunblind_min_angle", "r_sunflare_max_angle", "r_sunflare_max_size",
        "r_sunflare_min_angle", "r_sunglare_fadein", "r_sunglare_fadeout", "r_sunglare_max_angle", "r_sunglare_max_lighten",
        "r_sunglare_min_angle", "r_sunsprite_size", "r_tessellationCutoffDistance", "r_tessellationCutoffDistanceBase", "r_tessellationCutoffFalloff",
        "r_tessellationCutoffFalloffBase", "r_tessellationEyeScale", "r_tessellationFactor", "r_texFilterAnisoMax", "r_thermalColorScale",
        "r_thermalFadeMax", "r_thermalFadeMin", "r_txaaDepthRange", "r_txaaLimitPixels2", "r_umbraAccurateOcclusionThreshold",
        "r_umbraQueryParts", "r_volumeLightScatterAngularAtten", "r_volumeLightScatterBackgroundDistance", "r_warningRepeatDelay", "r_znear",
        "radarjamDistMax", "radarjamDistMin", "ragdoll_baselerp_time", "ragdoll_bullet_force", "ragdoll_bullet_upbias",
        "ragdoll_debug_axisid", "ragdoll_debug_bodyid", "ragdoll_debug_boneid", "ragdoll_debug_jointid", "ragdoll_explode_force",
        "ragdoll_explode_upbias", "ragdoll_exploding_bullet_force", "ragdoll_exploding_bullet_upbias", "ragdoll_fps", "ragdoll_idle_min_velsq",
        "ragdoll_jointlerp_time", "ragdoll_max_life", "ragdoll_max_simulating", "ragdoll_max_stretch_pct", "ragdoll_mp_limit",
        "ragdoll_mp_resume_share_after_killcam", "ragdoll_self_collision_scale", "ragdoll_stretch_iters", "rate", "relay_backoffTime",
        "relay_handshakeWindow", "relay_sendRetryAttempts", "relay_sendThrottle", "relay_timeout", "RemoteCameraSounds_DryLevel",
        "RemoteCameraSounds_WetLevel", "rendezvousServerPort", "safeArea_horizontal", "safeArea_vertical", "scr_aliens_maxagents",
        "scr_aliens_scorelimit", "scr_blitz_roundlimit", "scr_blitz_scoredelay", "scr_blitz_scorelimit", "scr_blitz_timelimit",
        "scr_conf_scorelimit", "scr_conf_timelimit", "scr_cranked_scorelimit", "scr_cranked_scorelimit_ffa", "scr_cranked_timelimit",
        "scr_default_maxagents", "scr_dm_scorelimit", "scr_dm_timelimit", "scr_dom_scorelimit", "scr_game_graceperiod",
        "scr_game_killstreakdelay", "scr_grind_scorelimit", "scr_grind_timelimit", "scr_grnd_dropTime", "scr_grnd_scorelimit",
        "scr_grnd_timelimit", "scr_grnd_zoneSwitchTime", "scr_gun_scorelimit", "scr_horde_difficulty", "scr_horde_maxagents",
        "scr_infect_timelimit", "scr_maxPerPlayerExplosives", "scr_mugger_scorelimit", "scr_mugger_timelimit", "scr_nukeTimer",
        "scr_player_healthregentime", "scr_player_maxhealth", "scr_player_sprinttime", "scr_restxp_cap", "scr_restxp_levelsPerDay",
        "scr_restxp_minRestTime", "scr_restxp_restedAwardScale", "scr_riotShieldXPBullets", "scr_sd_bombtimer", "scr_sd_defusetime",
        "scr_sd_planttime", "scr_sd_roundswitch", "scr_sd_timelimit", "scr_sd_winlimit", "scr_siege_caprate",
        "scr_siege_roundswitch", "scr_siege_rushtimeramount", "scr_siege_timelimit", "scr_siege_winlimit", "scr_sotf_crategunamount",
        "scr_sotf_cratetimer", "scr_sotf_ffa_crateamount", "scr_sotf_ffa_cratetimer", "scr_sotf_ffa_scorelimit", "scr_sotf_ffa_timelimit",
        "scr_sotf_scorelimit", "scr_sotf_timelimit", "scr_sr_bombtimer", "scr_sr_defusetime", "scr_sr_planttime",
        "scr_sr_roundswitch", "scr_sr_timelimit", "scr_sr_winlimit", "scr_team_teamkillspawndelay", "scr_war_scorelimit",
        "scr_war_timelimit", "search_weight_asn", "search_weight_country_code", "search_weight_lat_long", "sensitivity",
        "sentry_placement_feet_trace_dist_z", "sentry_placement_trace_dist", "sentry_placement_trace_min_normal", "sentry_placement_trace_pitch", "sentry_placement_trace_radius",
        "sentry_placement_trace_radius_canon_safety", "shieldBlastDamageProtection_120", "shieldBlastDamageProtection_180", "shieldBlastDamageProtection_30", "shieldBlastDamageProtection_60",
        "shieldImpactBulletShakeDuration", "shieldImpactBulletShakeScale", "shieldImpactExplosionHighShakeDuration", "shieldImpactExplosionHighShakeScale", "shieldImpactExplosionLowShakeDuration",
        "shieldImpactExplosionLowShakeScale", "shieldImpactExplosionThreshold", "shieldImpactMissileShakeDuration", "shieldImpactMissileShakeScale", "shortversion",
        "sm_lightScore_eyeProjectDist", "sm_lightScore_spotProjectFrac", "sm_maxLightsWithShadows", "sm_minSpotLightScore", "sm_polygonOffsetBias",
        "sm_polygonOffsetScale", "sm_spotLimit", "sm_sunSampleSizeNear", "snd_cinematicVolumeScale", "snd_dopplerBaseSpeedOfSound",
        "snd_dopplerPitchMax", "snd_dopplerPitchMin", "snd_dopplerPlayerVelocityScale", "snd_dopplerSmoothing", "snd_levelFadeTime",
        "snd_loadFadeTime", "snd_occlusionDelay", "snd_occlusionLerpTime", "snd_omnidirectionalPercentage", "snd_slaveFadeTime",
        "sys_configSum", "sys_configureGHz", "sys_cpuGHz", "sys_quitMigrateTime", "sys_sysMB",
        "thermalBlurFactorNoScope", "thermalBlurFactorScope", "tracer_explosiveWidth", "tracer_firstPersonMaxWidth", "tracer_stoppingPowerWidth",
        "tracer_thermalWidthMult", "ui_ac130usetime", "ui_bigFont", "ui_borderLowLightScale", "ui_browserFriendlyfire",
        "ui_browserKillcam", "ui_browserMod", "ui_browserShowPassword", "ui_browserShowPure", "ui_buildSize",
        "ui_currentFeederMapIndex", "ui_extraBigFont", "ui_killstreak_show_selections_icon_1", "ui_killstreak_show_selections_icon_2", "ui_killstreak_show_selections_icon_3",
        "ui_maxclients", "ui_playlistPopulationRefreshTime", "ui_reaper_targetdistance", "ui_remoteTankUseTime", "ui_scorelimit",
        "ui_serverStatusTimeOut", "ui_sliderSteps", "ui_smallFont", "ui_textScrollFadeTime", "ui_textScrollPauseEnd",
        "ui_textScrollSpeed", "ui_timelimit", "veh_boneControllerLodDist", "vehAudio_inAirPitchDownLerp", "vehAudio_inAirPitchUpLerp",
        "vehAudio_spawnVolumeTime", "vehHelicopterBoundsRadius", "vehHelicopterDecelerationFwd", "vehHelicopterDecelerationUp", "vehHelicopterHoverSpeedThreshold",
        "vehHelicopterJitterJerkyness", "vehHelicopterMaxAccel", "vehHelicopterMaxAccelVertical", "vehHelicopterMaxPitch", "vehHelicopterMaxRoll",
        "vehHelicopterMaxSpeed", "vehHelicopterMaxSpeedVertical", "vehHelicopterMaxYawAccel", "vehHelicopterMaxYawRate", "vehHelicopterRightStickDeadzone",
        "vehHelicopterStrafeDeadzone", "vehHelicopterTiltFromAcceleration", "vehHelicopterTiltFromDeceleration", "vehHelicopterTiltMomentum", "vehHelicopterTiltSpeed",
        "vehHelicopterYawOnLeftStick", "vehUGVPitchTrack", "vehUGVRollTrack", "vehUGVWheelInfluence", "waypointDistScaleRangeMax",
        "waypointDistScaleRangeMin", "waypointDistScaleSmallest", "waypointIconHeight", "waypointIconWidth", "waypointOffscreenCornerRadius",
        "waypointOffscreenDistanceThresholdAlpha", "waypointOffscreenPadBottom", "waypointOffscreenPadLeft", "waypointOffscreenPointerDistance", "waypointOffscreenPointerHeight",
        "waypointOffscreenPointerWidth", "waypointOffscreenScaleLength", "waypointPlayerOffsetCrouch", "waypointPlayerOffsetProne", "waypointPlayerOffsetStand",
        "waypointScreenCenterFadeHipMin", "waypointScreenCenterFadeRadius", "waypointSplitscreenScale", "waypointTweakY", "weap_thermoDebuffMod",
        "winvoice_mic_outTime", "winvoice_mic_reclevel", "winvoice_mic_threshold"
    ];
}

maxix_build_dvar_detail_items()
{
    dvar_type = self maxix_get_dvar_edit_type(self.maxix_selected_dvar);
    if (dvar_type == "boolean")
        return ["READ CURRENT VALUE", "TOGGLE BOOLEAN DVAR", "RESTORE CAPTURED VALUE", "BACK"];
    if (dvar_type == "numeric")
        return ["READ CURRENT VALUE", "INCREASE VALUE BY STEP", "DECREASE VALUE BY STEP", "RESTORE CAPTURED VALUE", "BACK"];
    if (dvar_type == "locked")
        return ["READ CURRENT VALUE", "MAXIX LOCKED: ALWAYS ON", "BACK"];
    return ["READ CURRENT VALUE", "READ-ONLY / NON-SCALAR", "BACK"];
}

maxix_get_dvar_edit_type(dvar_name)
{
    if (dvar_name == "sv_cheats") return "locked";
    if (!isDefined(level.maxix_dvar_type_map))
        level maxix_initialize_dvar_type_map();
    dvar_type = level.maxix_dvar_type_map[dvar_name];
    if (!isDefined(dvar_type)) return "readonly";
    return dvar_type;
}

maxix_initialize_dvar_type_map()
{
    if (isDefined(self.maxix_dvar_type_map)) return;
    self.maxix_dvar_type_map = [];
    bool_names = self maxix_get_editable_boolean_dvars();
    for (i = 0; i < bool_names.size; i++)
        self.maxix_dvar_type_map[bool_names[i]] = "boolean";
    numeric_names = self maxix_get_editable_numeric_dvars();
    for (i = 0; i < numeric_names.size; i++)
        self.maxix_dvar_type_map[numeric_names[i]] = "numeric";
}

maxix_adjust_explorer_dvar(direction)
{
    dvar_name = self.maxix_selected_dvar;
    if (self maxix_get_dvar_edit_type(dvar_name) != "numeric") return;
    if (!self maxix_capture_tracked_dvar(dvar_name)) return;

    current_text = GetDvar(dvar_name);
    if (!isDefined(current_text) || current_text == "")
    {
        self iPrintLn("^3[MAXIX DVAR]^7 Dvar is not available in this map / gametype.");
        return;
    }

    current_value = GetDvarFloat(dvar_name);
    magnitude = current_value;
    if (magnitude < 0) magnitude = 0 - magnitude;
    step_value = 1.0;
    if (isSubStr(current_text, "."))
    {
        if (magnitude >= 1.0) step_value = 0.1;
        else if (magnitude >= 0.1) step_value = 0.01;
        else step_value = 0.001;
    }

    new_value = current_value + (step_value * direction);
    SetDvar(dvar_name, new_value);
    self iPrintLn("^5[MAXIX DVAR]^7 " + dvar_name + " -> " + new_value + " (step " + step_value + ").");
}

maxix_is_safe_toggle_dvar(dvar_name)
{
    safe = ["bg_bunnyHopAuto", "bg_climbAnything", "g_allowvote", "cg_drawGun", "cg_drawCrosshair", "cg_drawFriendlyNames", "cg_drawDamageDirection", "compass", "bg_compassShowEnemies", "r_filmTweakInvert"];
    for (i = 0; i < safe.size; i++) if (safe[i] == dvar_name) return true;
    return false;
}

maxix_toggle_bot_flag(target, flag_name)
{
    if (!isDefined(target) || !isDefined(target.pers) || !isDefined(target.pers["isBot"]) || !target.pers["isBot"]) return;
    if (!isDefined(target.maxix_bot_flags)) target.maxix_bot_flags = [];
    active = false;
    if (isDefined(target.maxix_bot_flags[flag_name])) active = target.maxix_bot_flags[flag_name];
    active = !active;
    target BotSetFlag(flag_name, active);
    target.maxix_bot_flags[flag_name] = active;
    self iPrintLn("^5[MAXIX BOT]^7 " + flag_name + " = " + active);
}

maxix_restore_bot_controls(target)
{
    if (!isDefined(target) || !isDefined(target.pers) || !isDefined(target.pers["isBot"]) || !target.pers["isBot"]) return;
    flags = ["force_sprint", "disable_movement", "disable_rotation", "cautious", "prefer_melee", "no_enemy_search", "path_traverse_wait", "grenade_objectives"];
    for (i = 0; i < flags.size; i++)
    {
        target BotSetFlag(flags[i], false);
        if (isDefined(target.maxix_bot_flags)) target.maxix_bot_flags[flags[i]] = false;
    }
    target BotSetStance("none");
    target BotSetScriptMove(0, 0);
    target BotClearScriptGoal();
    self iPrintLn("^5[MAXIX BOT]^7 Bot controls reset for " + target.name);
}

maxix_print_weapon_intelligence(field_index)
{
    weapon = self GetCurrentWeapon();
    if (!isDefined(weapon) || weapon == "none")
    {
        self iPrintLn("^3[MAXIX]^7 No equipped weapon to inspect.");
        return;
    }
    if (field_index == 0) self iPrintLn("^5[MAXIX WEAPON]^7 Fire time: " + WeaponFireTime(weapon));
    else if (field_index == 1) self iPrintLn("^5[MAXIX WEAPON]^7 Clip size: " + WeaponClipSize(weapon));
    else if (field_index == 2) self iPrintLn("^5[MAXIX WEAPON]^7 Maximum ammo: " + WeaponMaxAmmo(weapon));
    else if (field_index == 3) self iPrintLn("^5[MAXIX WEAPON]^7 Type: " + WeaponType(weapon));
    else if (field_index == 4) self iPrintLn("^5[MAXIX WEAPON]^7 Class: " + WeaponClass(weapon));
    else if (field_index == 5) self iPrintLn("^5[MAXIX WEAPON]^7 Automatic: " + WeaponIsAuto(weapon));
    else if (field_index == 6) self iPrintLn("^5[MAXIX WEAPON]^7 Semi-auto: " + WeaponIsSemiAuto(weapon));
    else if (field_index == 7) self iPrintLn("^5[MAXIX WEAPON]^7 Bolt action: " + WeaponIsBoltAction(weapon));
    else if (field_index == 8) self iPrintLn("^5[MAXIX WEAPON]^7 Burst count: " + WeaponBurstCount(weapon));
    else if (field_index == 9) self iPrintLn("^5[MAXIX WEAPON]^7 Model: " + GetWeaponModel(weapon));
    else if (field_index == 10)
    {
        self iPrintLn("^5[MAXIX WEAPON]^7 " + weapon + " | class=" + WeaponClass(weapon) + " | type=" + WeaponType(weapon));
        self iPrintLn("^5[MAXIX WEAPON]^7 clip=" + WeaponClipSize(weapon) + " | max=" + WeaponMaxAmmo(weapon) + " | fire=" + WeaponFireTime(weapon));
        self iPrintLn("^5[MAXIX WEAPON]^7 auto=" + WeaponIsAuto(weapon) + " | semi=" + WeaponIsSemiAuto(weapon) + " | bolt=" + WeaponIsBoltAction(weapon) + " | burst=" + WeaponBurstCount(weapon));
    }
}

/* ------------------------ CORE PLAYER ABILITIES ------------------------ */

// IW6-Mod registers the server commands god/noclip/ufo and gates them on sv_cheats.
// User preference: MAXIX keeps sv_cheats enabled for the entire server-script session.
maxix_begin_cheat_mode()
{
    SetDvar("sv_cheats", 1);
    wait 0.05;
}

maxix_restore_cheats_if_idle()
{
    // Intentionally persistent: disabling God/Noclip/UFO never disables sv_cheats.
    SetDvar("sv_cheats", 1);
}

maxix_print_sv_cheats_status()
{
    SetDvar("sv_cheats", 1);
    self iPrintLn("^5[MAXIX SERVER]^7 sv_cheats is forced ON for this session.");
}

maxix_execute_cheat_toggle(command_name)
{
    self maxix_begin_cheat_mode();
    executecommand(command_name);
    // executecommand queues the command through the AlterWare command buffer.
    // Keep sv_cheats enabled long enough for the server-side handler to process it.
    wait 0.10;
}

maxix_toggle_godmode()
{
    if (!isDefined(self.maxix_godmode_active)) self.maxix_godmode_active = false;

    self maxix_execute_cheat_toggle("god");
    self.maxix_godmode_active = !self.maxix_godmode_active;

    if (self.maxix_godmode_active)
        self iPrintLn("^5[MAXIX]^7 God Mode enabled.");
    else
    {
        self iPrintLn("^5[MAXIX]^7 God Mode disabled.");
        self maxix_restore_cheats_if_idle();
    }
}

maxix_toggle_autoheal()
{
    if (!isDefined(self.maxix_autoheal_active)) self.maxix_autoheal_active = false;
    if (self.maxix_autoheal_active)
    {
        self.maxix_autoheal_active = false;
        self notify("maxix_stop_autoheal");
        self iPrintLn("^5[MAXIX]^7 Auto Heal disabled.");
        return;
    }

    self.maxix_autoheal_active = true;
    self thread maxix_autoheal_loop();
    self iPrintLn("^5[MAXIX]^7 Auto Heal enabled.");
}

maxix_autoheal_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_autoheal");
    level endon("game_ended");
    for (;;)
    {
        if (isAlive(self) && isDefined(self.maxhealth) && self.maxhealth > 0)
        {
            if (!isDefined(self.health) || self.health < self.maxhealth)
                self.health = self.maxhealth;
        }
        wait 0.10;
    }
}

maxix_toggle_no_fall_damage()
{
    // jump_enableFallDamage is present in the user's MP Dvar snapshot.
    self maxix_toggle_tracked_dvar("jump_enableFallDamage");
}

maxix_restore_protection()
{
    if (isDefined(self.maxix_godmode_active) && self.maxix_godmode_active)
        self maxix_toggle_godmode();

    if (isDefined(self.maxix_autoheal_active) && self.maxix_autoheal_active)
    {
        self.maxix_autoheal_active = false;
        self notify("maxix_stop_autoheal");
    }
    self maxix_restore_tracked_dvar_names(["jump_enableFallDamage"]);
    self iPrintLn("^5[MAXIX]^7 Protection settings restored.");
}

maxix_toggle_noclip()
{
    if (!isDefined(self.maxix_noclip_active)) self.maxix_noclip_active = false;

    // Noclip and UFO are mutually exclusive movement modes.
    if (!self.maxix_noclip_active && self.maxix_ufo_active)
        self maxix_disable_ufo();

    self maxix_execute_cheat_toggle("noclip");
    self.maxix_noclip_active = !self.maxix_noclip_active;

    if (self.maxix_noclip_active)
        self iPrintLn("^5[MAXIX]^7 Noclip enabled.");
    else
    {
        self iPrintLn("^5[MAXIX]^7 Noclip disabled.");
        self maxix_restore_cheats_if_idle();
    }
}

maxix_toggle_ufo()
{
    if (!isDefined(self.maxix_ufo_active)) self.maxix_ufo_active = false;

    // UFO and Noclip are mutually exclusive movement modes.
    if (!self.maxix_ufo_active && self.maxix_noclip_active)
        self maxix_disable_noclip();

    self maxix_execute_cheat_toggle("ufo");
    self.maxix_ufo_active = !self.maxix_ufo_active;

    if (self.maxix_ufo_active)
        self iPrintLn("^5[MAXIX]^7 UFO flight enabled.");
    else
    {
        self iPrintLn("^5[MAXIX]^7 UFO flight disabled.");
        self maxix_restore_cheats_if_idle();
    }
}

maxix_disable_noclip()
{
    if (isDefined(self.maxix_noclip_active) && self.maxix_noclip_active)
    {
        self maxix_execute_cheat_toggle("noclip");
        self.maxix_noclip_active = false;
        self iPrintLn("^5[MAXIX]^7 Noclip disabled.");
        self maxix_restore_cheats_if_idle();
    }
    else self iPrintLn("^3[MAXIX]^7 Noclip is already inactive.");
}

maxix_disable_ufo()
{
    if (isDefined(self.maxix_ufo_active) && self.maxix_ufo_active)
    {
        self maxix_execute_cheat_toggle("ufo");
        self.maxix_ufo_active = false;
        self iPrintLn("^5[MAXIX]^7 UFO flight disabled.");
        self maxix_restore_cheats_if_idle();
    }
    else self iPrintLn("^3[MAXIX]^7 UFO flight is already inactive.");
}

maxix_disable_air_modes()
{
    self maxix_disable_noclip();
    self maxix_disable_ufo();
    self maxix_restore_cheats_if_idle();
}

maxix_jump_impulse(vertical_speed)
{
    velocity = self GetVelocity();
    if (!isDefined(velocity)) velocity = (0, 0, 0);
    if (vertical_speed < 0) vertical_speed = 0;
    self SetVelocity((velocity[0], velocity[1], vertical_speed));
    self iPrintLn("^5[MAXIX]^7 Vertical jump impulse: " + vertical_speed + ".");
}

maxix_set_jump_height(height_value)
{
    if (height_value < 39) height_value = 39;
    if (height_value > 9999) height_value = 9999;
    self maxix_set_tracked_dvar("jump_height", height_value);
    self.maxix_jump_height_active = true;
    self.maxix_custom_jump_value = height_value;
    self iPrintLn("^5[MAXIX]^7 Jump height requested: " + height_value + ". Very high values are engine / map dependent.");
}

maxix_restore_jump_height()
{
    self maxix_restore_tracked_dvar_names(["jump_height"]);
    self.maxix_jump_height_active = false;
    self iPrintLn("^5[MAXIX]^7 Original jump height restored where writable.");
}

/* --------------------------- EXPANSION FEATURES ------------------------- */

maxix_toggle_infinite_ammo()
{
    if (self.maxix_infinite_ammo_active)
    {
        self.maxix_infinite_ammo_active = false;
        self notify("maxix_stop_infinite_ammo");
        self iPrintLn("^5[MAXIX]^7 Infinite Ammo disabled.");
        return;
    }

    self.maxix_infinite_ammo_active = true;
    self thread maxix_infinite_ammo_loop();
    self iPrintLn("^5[MAXIX]^7 Infinite Ammo enabled.");
}

maxix_infinite_ammo_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_infinite_ammo");
    level endon("game_ended");

    for (;;)
    {
        if (isAlive(self)) self maxix_refill_all_ammo_silent();
        wait 0.25;
    }
}

maxix_refill_all_ammo_silent()
{
    weapons = self GetWeaponsListAll();
    if (!isDefined(weapons) || weapons.size == 0) return;

    for (i = 0; i < weapons.size; i++)
    {
        weapon_name = weapons[i];
        if (!isDefined(weapon_name) || weapon_name == "none") continue;

        clip_max = WeaponClipSize(weapon_name);
        stock_max = WeaponMaxAmmo(weapon_name);
        if (isDefined(clip_max) && clip_max > 0)
        {
            if (isSubStr(weapon_name, "akimbo"))
            {
                self SetWeaponAmmoClip(weapon_name, clip_max, "left");
                self SetWeaponAmmoClip(weapon_name, clip_max, "right");
            }
            else self SetWeaponAmmoClip(weapon_name, clip_max);
        }
        if (isDefined(stock_max) && stock_max >= 0)
            self SetWeaponAmmoStock(weapon_name, stock_max);
    }
}

maxix_set_fov_preset(fov_value)
{
    setDvar("cg_fov", fov_value);
    self iPrintLn("^5[MAXIX]^7 FOV set to " + fov_value + ".");
}

maxix_restore_movement()
{
    self.maxix_jump_allowed = true;
    self.maxix_sprint_allowed = true;
    self.maxix_ads_allowed = true;
    self allowJump(true);
    self allowsprint(true);
    self allowads(true);
    self maxix_restore_speed_scale();
    self iPrintLn("^5[MAXIX]^7 Jump, Sprint, Aim and movement speed restored.");
}

/* --------------------------- SELF / MOVEMENT EXPANSION ------------------ */

maxix_heal_to_max()
{
    if (!isDefined(self.maxhealth) || self.maxhealth <= 0)
    {
        self iPrintLn("^3[MAXIX]^7 Health maximum is not available in this gametype.");
        return;
    }
    self.health = self.maxhealth;
    self iPrintLn("^3[MAXIX]^7 Health restored to maximum: " + self.maxhealth);
}

maxix_health_overdrive()
{
    if (!isDefined(self.maxhealth) || self.maxhealth <= 0)
    {
        self iPrintLn("^3[MAXIX]^7 Health maximum is not available in this gametype.");
        return;
    }
    if (!isDefined(self.maxix_original_maxhealth)) self.maxix_original_maxhealth = self.maxhealth;
    self.maxhealth = 250;
    self.health = 250;
    self.maxix_health_overdrive = true;
    self iPrintLn("^3[MAXIX]^7 Health overdrive set to 250.");
}

maxix_restore_health_cap()
{
    if (isDefined(self.maxix_original_maxhealth))
    {
        self.maxhealth = self.maxix_original_maxhealth;
        if (isDefined(self.health) && self.health > self.maxhealth) self.health = self.maxhealth;
        self.maxix_health_overdrive = false;
        self iPrintLn("^3[MAXIX]^7 Original health cap restored.");
    }
    else self iPrintLn("^3[MAXIX]^7 No saved health cap.");
}

maxix_stop_momentum()
{
    velocity = self GetVelocity();
    if (!isDefined(velocity)) velocity = (0, 0, 0);
    self SetVelocity((0, 0, velocity[2]));
    self iPrintLn("^3[MAXIX]^7 Horizontal momentum stopped.");
}

maxix_set_speed_scale(scale_value)
{
    if (!isDefined(scale_value)) return;
    if (!isDefined(self.maxix_original_speed_scale)) self.maxix_original_speed_scale = 1.0;
    self.moveSpeedScaler = scale_value;
    self maps\mp\gametypes\_weapons::updateMoveSpeedScale();
    self.maxix_speed_scale_active = (scale_value != self.maxix_original_speed_scale);
    self iPrintLn("^3[MAXIX]^7 Movement speed scale set to " + scale_value + ".");
}

maxix_restore_speed_scale()
{
    if (!isDefined(self.maxix_original_speed_scale)) self.maxix_original_speed_scale = 1.0;
    self.moveSpeedScaler = self.maxix_original_speed_scale;
    self maps\mp\gametypes\_weapons::updateMoveSpeedScale();
    self.maxix_speed_scale_active = false;
    self iPrintLn("^3[MAXIX]^7 Original movement speed restored.");
}

maxix_set_gravity(gravity_value)
{
    if (!isDefined(self.maxix_original_gravity) || self.maxix_original_gravity == "")
        self.maxix_original_gravity = getDvar("g_gravity");
    setDvar("g_gravity", gravity_value);
    self.maxix_gravity_active = (gravity_value != int(self.maxix_original_gravity));
    self iPrintLn("^3[MAXIX]^7 Server gravity set to " + gravity_value + " (host Dvar).");
}

maxix_restore_gravity()
{
    if (isDefined(self.maxix_original_gravity) && self.maxix_original_gravity != "")
    {
        setDvar("g_gravity", self.maxix_original_gravity);
        self.maxix_gravity_active = false;
        self iPrintLn("^3[MAXIX]^7 Original server gravity restored.");
    }
    else self iPrintLn("^3[MAXIX]^7 No original gravity value was captured.");
}

maxix_clear_added_perks()
{
    foreach(perk_name, added in self.maxix_perk_flags)
    {
        if (added)
        {
            self _unsetPerk(perk_name);
            self.maxix_perk_flags[perk_name] = false;
        }
    }
    self iPrintLn("^3[MAXIX]^7 All MAXIX-added perks removed.");
}

/* ------------------------- ADVANCED MODULES ----------------------------- */

maxix_jump_boost()
{
    velocity = self GetVelocity();
    if (!isDefined(velocity)) velocity = (0, 0, 0);
    if (velocity[2] < 300) velocity = (velocity[0], velocity[1], 300);
    self SetVelocity(velocity);
    self iPrintLn("^3[MAXIX]^7 Jump impulse applied.");
}

maxix_forward_burst()
{
    angles = self GetPlayerAngles();
    forward = AnglesToForward(angles);
    velocity = self GetVelocity();
    if (!isDefined(velocity)) velocity = (0, 0, 0);
    self SetVelocity(velocity + (forward * 350));
    self iPrintLn("^3[MAXIX]^7 Forward impulse applied.");
}

maxix_capture_match_limits()
{
    if (self.maxix_match_limits_captured) return;

    game_type = getDvar("g_gametype");
    if (isDefined(level.gametype)) game_type = level.gametype;
    if (!isDefined(game_type) || game_type == "") return;

    score_dvar = "scr_" + game_type + "_scorelimit";
    time_dvar = "scr_" + game_type + "_timelimit";
    self.maxix_original_score_limit = getDvar(score_dvar);
    self.maxix_original_time_limit = getDvar(time_dvar);
    if ((isDefined(self.maxix_original_score_limit) && self.maxix_original_score_limit != "") || (isDefined(self.maxix_original_time_limit) && self.maxix_original_time_limit != ""))
        self.maxix_match_limits_captured = true;
}

maxix_adjust_match_limit(limit_type, delta)
{
    game_type = getDvar("g_gametype");
    if (isDefined(level.gametype)) game_type = level.gametype;
    if (!isDefined(game_type) || game_type == "")
    {
        self iPrintLn("^3[MAXIX]^7 Gametype is not available.");
        return;
    }

    dvar_name = "scr_" + game_type + "_scorelimit";
    if (limit_type == "time") dvar_name = "scr_" + game_type + "_timelimit";
    current_value = getDvar(dvar_name);
    if (!isDefined(current_value) || current_value == "")
    {
        self iPrintLn("^3[MAXIX]^7 This gametype does not expose " + limit_type + " limit.");
        return;
    }

    self maxix_capture_match_limits();
    new_value = getDvarInt(dvar_name) + delta;
    if (new_value < 0) new_value = 0;
    if (limit_type == "score" && new_value < 1) new_value = 1;
    setDvar(dvar_name, new_value);
    self iPrintLn("^3[MAXIX]^7 " + limit_type + " limit set to " + new_value + ".");
}

maxix_restore_match_limits()
{
    game_type = getDvar("g_gametype");
    if (isDefined(level.gametype)) game_type = level.gametype;
    if (!isDefined(game_type) || game_type == "") return;

    if (self.maxix_match_limits_captured)
    {
        if (isDefined(self.maxix_original_score_limit) && self.maxix_original_score_limit != "")
            setDvar("scr_" + game_type + "_scorelimit", self.maxix_original_score_limit);
        if (isDefined(self.maxix_original_time_limit) && self.maxix_original_time_limit != "")
            setDvar("scr_" + game_type + "_timelimit", self.maxix_original_time_limit);
        self iPrintLn("^3[MAXIX]^7 Saved match limits restored.");
    }
    else
    {
        self iPrintLn("^3[MAXIX]^7 No saved match limits to restore.");
    }
}

maxix_adjust_team_score(team_name, amount)
{
    if (!isDefined(level.teamBased) || !level.teamBased)
    {
        self iPrintLn("^3[MAXIX]^7 Team score control requires a team-based gametype.");
        return;
    }
    current_score = GetTeamScore(team_name);
    maps\mp\gametypes\_gamescore::_setTeamScore(team_name, current_score + amount);
    self iPrintLn("^3[MAXIX]^7 " + team_name + " score: " + (current_score + amount));
}

maxix_reset_team_scores()
{
    if (!isDefined(level.teamBased) || !level.teamBased)
    {
        self iPrintLn("^3[MAXIX]^7 Team score reset requires a team-based gametype.");
        return;
    }
    maps\mp\gametypes\_gamescore::_setTeamScore("allies", 0);
    maps\mp\gametypes\_gamescore::_setTeamScore("axis", 0);
    self iPrintLn("^3[MAXIX]^7 Team scores reset to zero.");
}

maxix_toggle_combat_dvar(mod_name)
{
    if (mod_name == "bullet_damage")
    {
        if (!self.maxix_combat_bullet_damage)
        {
            original_value = getDvarFloat("bg_bulletExplDmgFactor");
            setDvar("bg_bulletExplDmgFactor", original_value * 2);
            self.maxix_combat_bullet_damage = true;
        }
        else
        {
            if (self.maxix_original_bullet_expl_damage != "") setDvar("bg_bulletExplDmgFactor", self.maxix_original_bullet_expl_damage);
            self.maxix_combat_bullet_damage = false;
        }
    }
    else if (mod_name == "explosion_radius")
    {
        if (!self.maxix_combat_explosion_radius)
        {
            original_value = getDvarFloat("bg_bulletExplRadius");
            setDvar("bg_bulletExplRadius", original_value * 2);
            self.maxix_combat_explosion_radius = true;
        }
        else
        {
            if (self.maxix_original_bullet_expl_radius != "") setDvar("bg_bulletExplRadius", self.maxix_original_bullet_expl_radius);
            self.maxix_combat_explosion_radius = false;
        }
    }
    else if (mod_name == "penetration")
    {
        if (!self.maxix_combat_penetration)
        {
            setDvar("bg_surfacePenetration", 1);
            self.maxix_combat_penetration = true;
        }
        else
        {
            if (self.maxix_original_surface_penetration != "") setDvar("bg_surfacePenetration", self.maxix_original_surface_penetration);
            self.maxix_combat_penetration = false;
        }
    }
    else if (mod_name == "knockback")
    {
        if (!self.maxix_combat_knockback)
        {
            original_value = getDvarFloat("g_knockback");
            setDvar("g_knockback", original_value * 2);
            self.maxix_combat_knockback = true;
        }
        else
        {
            if (self.maxix_original_knockback != "") setDvar("g_knockback", self.maxix_original_knockback);
            self.maxix_combat_knockback = false;
        }
    }
    self iPrintLn("^3[MAXIX]^7 Combat tuning updated. Private match only; server acceptance varies.");
}

maxix_restore_combat_settings()
{
    if (isDefined(self.maxix_original_bullet_expl_damage) && self.maxix_original_bullet_expl_damage != "") setDvar("bg_bulletExplDmgFactor", self.maxix_original_bullet_expl_damage);
    if (isDefined(self.maxix_original_bullet_expl_radius) && self.maxix_original_bullet_expl_radius != "") setDvar("bg_bulletExplRadius", self.maxix_original_bullet_expl_radius);
    if (isDefined(self.maxix_original_surface_penetration) && self.maxix_original_surface_penetration != "") setDvar("bg_surfacePenetration", self.maxix_original_surface_penetration);
    if (isDefined(self.maxix_original_knockback) && self.maxix_original_knockback != "") setDvar("g_knockback", self.maxix_original_knockback);
    combat_names = ["bg_bulletExplDmgFactor", "bg_bulletExplRadius", "bg_surfacePenetration", "g_knockback"];
    self maxix_restore_tracked_dvar_names(combat_names);
    self.maxix_combat_bullet_damage = false;
    self.maxix_combat_explosion_radius = false;
    self.maxix_combat_penetration = false;
    self.maxix_combat_knockback = false;
    self iPrintLn("^3[MAXIX]^7 Original combat Dvar values restored.");
}

maxix_restore_all_changes()
{
    self maxix_restore_visuals();
    self maxix_restore_protection();
    self maxix_disable_air_modes();
    self maxix_restore_jump_height();
    self maxix_restore_movement();
    self maxix_restore_gravity();
    self maxix_restore_health_cap();
    self maxix_restore_combat_settings();
    self maxix_restore_match_limits();
    self maxix_restore_tracked_dvars();
    self restoreBaseVisionSet(0.5);
    self.maxix_vision_mode = "base";
    if (self.maxix_thermal_active) self ThermalVisionOff();
    self.maxix_thermal_active = false;
    if (isDefined(self.maxix_return_origin))
    {
        self SetOrigin(self.maxix_return_origin);
        self.maxix_return_origin = undefined;
    }

    if (self.maxix_infinite_ammo_active)
    {
        self.maxix_infinite_ammo_active = false;
        self notify("maxix_stop_infinite_ammo");
    }
    if (self.maxix_weapon_switch_disabled)
    {
        self EnableWeaponSwitch();
        self.maxix_weapon_switch_disabled = false;
    }
    self maxix_clear_added_perks();
    self maxix_restore_aim_settings();
    self maxix_restore_self_powers();
    self maxix_disable_all_weapon_mods();
    self maxix_disable_esp_and_cheats();
    self maxix_restore_pro_visuals();
    self maxix_set_timescale(1.0);
    // Restore All never turns off the server cheat flag.
    SetDvar("sv_cheats", 1);
    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            target = level.players[i];
            if (!isDefined(target) || !isDefined(target.name) || target == self) continue;
            self maxix_restore_target_modifications(target);
            if (isDefined(target.maxix_saved_origin))
            {
                target SetOrigin(target.maxix_saved_origin);
                target.maxix_saved_origin = undefined;
            }
            if (isDefined(target.maxix_frozen_by_maxix) && target.maxix_frozen_by_maxix)
            {
                target FreezeControls(0);
                target.maxix_frozen_by_maxix = false;
            }
            if (isDefined(target.maxix_weapons_disabled_by_maxix) && target.maxix_weapons_disabled_by_maxix)
            {
                target EnableWeapons();
                target.maxix_weapons_disabled_by_maxix = false;
            }
            if (isDefined(target.maxix_perks_added_by_menu))
            {
                foreach (perk_name, added in target.maxix_perks_added_by_menu)
                {
                    if (added)
                    {
                        target _unsetPerk(perk_name);
                        target.maxix_perks_added_by_menu[perk_name] = false;
                    }
                }
            }
        }
    }
    self.maxix_enemies_frozen = false;
    self.maxix_match_rule_dvars = [];
    self maxix_clear_world_markers();
    self iPrintLn("^5[MAXIX]^7 All MAXIX-managed changes restored where supported.");
}

maxix_print_velocity_info()
{
    velocity = self GetVelocity();
    self iPrintLn("^3[MAXIX]^7 Velocity X: " + velocity[0]);
    self iPrintLn("^3[MAXIX]^7 Velocity Y: " + velocity[1]);
    self iPrintLn("^3[MAXIX]^7 Velocity Z: " + velocity[2]);
}

maxix_print_weapon_debug_info()
{
    weapon_name = self GetCurrentWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX]^7 No active weapon.");
        return;
    }
    self iPrintLn("^3[MAXIX]^7 Weapon: " + weapon_name);
    self iPrintLn("^3[MAXIX]^7 Clip: " + self GetWeaponAmmoClip(weapon_name));
    self iPrintLn("^3[MAXIX]^7 Stock: " + self GetWeaponAmmoStock(weapon_name));
    self iPrintLn("^3[MAXIX]^7 Clip Size: " + WeaponClipSize(weapon_name));
    self iPrintLn("^3[MAXIX]^7 Fire Time: " + WeaponFireTime(weapon_name));
}

maxix_print_match_debug_info()
{
    game_type = getDvar("g_gametype");
    map_name = getDvar("mapname");
    self iPrintLn("^3[MAXIX]^7 Map: " + map_name + " | Mode: " + game_type);
    if (isDefined(level.teamBased) && level.teamBased)
    {
        self iPrintLn("^3[MAXIX]^7 Allies: " + GetTeamScore("allies") + " | Axis: " + GetTeamScore("axis"));
    }
    if (isDefined(level.gametype))
    {
        score_dvar = "scr_" + level.gametype + "_scorelimit";
        time_dvar = "scr_" + level.gametype + "_timelimit";
        self iPrintLn("^3[MAXIX]^7 Score limit: " + getDvar(score_dvar) + " | Time limit: " + getDvar(time_dvar));
    }
}

/* ----------------------------- INFORMATION ----------------------------- */

maxix_print_player_name()
{
    self iPrintLn("^5[MAXIX]^7 Player name: " + self.name);
}

maxix_print_player_team()
{
    team_name = "unknown";
    if (isDefined(self.pers["team"])) team_name = self.pers["team"];
    self iPrintLn("^5[MAXIX]^7 Team: " + team_name);
}

maxix_print_player_status()
{
    current_weapon = self getCurrentWeapon();
    team_name = "unknown";
    if (isDefined(self.pers["team"])) team_name = self.pers["team"];
    self iPrintLn("^5[MAXIX]^7 Player: " + self.name);
    self iPrintLn("^5[MAXIX]^7 Team: " + team_name + " | Weapon: " + current_weapon);
}

maxix_print_health_info()
{
    health_value = "UNKNOWN";
    if (isDefined(self.health)) health_value = self.health;
    self iPrintLn("^5[MAXIX]^7 Current health: " + health_value);
}

maxix_print_position_info()
{
    origin = self getOrigin();
    self iPrintLn("^5[MAXIX]^7 Position X: " + origin[0]);
    self iPrintLn("^5[MAXIX]^7 Position Y: " + origin[1]);
    self iPrintLn("^5[MAXIX]^7 Position Z: " + origin[2]);
}

maxix_print_connected_player_count()
{
    count = 0;
    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            if (isDefined(level.players[i]) && isDefined(level.players[i].name)) count++;
        }
    }
    self iPrintLn("^5[MAXIX]^7 Connected players: " + count);
}

maxix_print_connected_players()
{
    count = 0;
    self iPrintLn("^5[MAXIX]^7 Connected players:");
    for (i = 0; i < level.players.size; i++)
    {
        player = level.players[i];
        if (isDefined(player) && isDefined(player.name))
        {
            count++;
            self iPrintLn("^7" + count + ". " + player.name);
        }
    }
    self iPrintLn("^5[MAXIX]^7 Total: " + count);
}

maxix_print_current_weapon()
{
    weapon_name = self getCurrentWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^5[MAXIX]^7 Current weapon: none");
        return;
    }
    clip_ammo = self GetWeaponAmmoClip(weapon_name);
    stock_ammo = self GetWeaponAmmoStock(weapon_name);
    self iPrintLn("^5[MAXIX]^7 Current weapon: " + weapon_name);
    self iPrintLn("^5[MAXIX]^7 Ammo: " + clip_ammo + " / " + stock_ammo);
}

maxix_print_map_gametype()
{
    map_name = getDvar("mapname");
    game_type = getDvar("g_gametype");
    self iPrintLn("^5[MAXIX]^7 Map: " + map_name + " | Gametype: " + game_type);
}

maxix_toggle_hud_dvar(dvar_name, label)
{
    current_value = getDvarInt(dvar_name);
    setDvar(dvar_name, !current_value);
    if (current_value)
        self iPrintLn("^3[MAXIX]^7 " + label + " disabled.");
    else
        self iPrintLn("^3[MAXIX]^7 " + label + " enabled.");
}

maxix_restore_hud_options()
{
    if (isDefined(self.maxix_original_compass) && self.maxix_original_compass != "") setDvar("compass", self.maxix_original_compass);
    if (isDefined(self.maxix_original_crosshair) && self.maxix_original_crosshair != "") setDvar("cg_drawCrosshair", self.maxix_original_crosshair);
    if (isDefined(self.maxix_original_friendly_names) && self.maxix_original_friendly_names != "") setDvar("cg_drawFriendlyNames", self.maxix_original_friendly_names);
    if (isDefined(self.maxix_original_damage_direction) && self.maxix_original_damage_direction != "") setDvar("cg_drawDamageDirection", self.maxix_original_damage_direction);
    if (isDefined(self.maxix_original_enemy_compass) && self.maxix_original_enemy_compass != "") setDvar("bg_compassShowEnemies", self.maxix_original_enemy_compass);
    self iPrintLn("^3[MAXIX]^7 Original HUD and compass settings restored.");
}

maxix_restore_visuals()
{
    if (isDefined(self.maxix_original_thirdperson))
        setDvar("camera_thirdPerson", self.maxix_original_thirdperson);
    if (isDefined(self.maxix_original_drawgun))
        setDvar("cg_drawGun", self.maxix_original_drawgun);
    if (isDefined(self.maxix_original_fov))
        setDvar("cg_fov", self.maxix_original_fov);
    self maxix_restore_hud_options();
    self iPrintLn("^5[MAXIX]^7 Visual Dvars restored to their initial values.");
}

/* ========================= MAXIX COMPLETE EXPANSION ========================
   Source-grounded additions: weapon, player, spawn, bot, vehicle and perk APIs
   are present in IW6 PC MP scripts/native tables. Some operations remain
   gametype/map/developer-feature dependent and are guarded at runtime.
   This script preserves the user's compact 13-element HUD and overflow cache.
*/

maxix_save_loadout()
{
    weapons = self GetWeaponsListAll();
    self.maxix_loadout_weapons = [];
    self.maxix_loadout_clip = [];
    self.maxix_loadout_stock = [];
    self.maxix_loadout_current = self GetCurrentWeapon();
    if (!isDefined(weapons) || weapons.size == 0)
    {
        self.maxix_loadout_saved = false;
        self iPrintLn("^3[MAXIX]^7 No weapons available to save.");
        return;
    }
    for (i = 0; i < weapons.size; i++)
    {
        weapon_name = weapons[i];
        if (!isDefined(weapon_name) || weapon_name == "none") continue;
        slot = self.maxix_loadout_weapons.size;
        self.maxix_loadout_weapons[slot] = weapon_name;
        self.maxix_loadout_clip[slot] = self GetWeaponAmmoClip(weapon_name);
        self.maxix_loadout_stock[slot] = self GetWeaponAmmoStock(weapon_name);
    }
    self.maxix_loadout_saved = (self.maxix_loadout_weapons.size > 0);
    self iPrintLn("^5[MAXIX]^7 Loadout saved: " + self.maxix_loadout_weapons.size + " weapons.");
}

maxix_restore_saved_loadout()
{
    if (!self.maxix_loadout_saved || self.maxix_loadout_weapons.size == 0)
    {
        self iPrintLn("^3[MAXIX]^7 No saved loadout. Save one first.");
        return;
    }
    self TakeAllWeapons();
    wait 0.05;
    for (i = 0; i < self.maxix_loadout_weapons.size; i++)
    {
        weapon_name = self.maxix_loadout_weapons[i];
        if (!isDefined(weapon_name) || weapon_name == "none") continue;
        self GiveWeapon(weapon_name);
        if (isDefined(self.maxix_loadout_clip[i])) self SetWeaponAmmoClip(weapon_name, self.maxix_loadout_clip[i]);
        if (isDefined(self.maxix_loadout_stock[i])) self SetWeaponAmmoStock(weapon_name, self.maxix_loadout_stock[i]);
    }
    if (isDefined(self.maxix_loadout_current) && self.maxix_loadout_current != "none") self SwitchToWeapon(self.maxix_loadout_current);
    self iPrintLn("^5[MAXIX]^7 Saved loadout restored.");
}

maxix_copy_selected_player_loadout()
{
    target = self.maxix_selected_player;
    if (!isDefined(target) || !isDefined(target.name))
    {
        self iPrintLn("^3[MAXIX]^7 Select a player in Player Manager first.");
        return;
    }
    if (target == self)
    {
        self iPrintLn("^3[MAXIX]^7 Select another player first.");
        return;
    }
    weapons = target GetWeaponsListAll();
    if (!isDefined(weapons) || weapons.size == 0)
    {
        self iPrintLn("^3[MAXIX]^7 Target has no available weapons.");
        return;
    }
    copied = 0;
    for (i = 0; i < weapons.size; i++)
    {
        weapon_name = weapons[i];
        if (!isDefined(weapon_name) || weapon_name == "none") continue;
        self GiveWeapon(weapon_name);
        copied++;
    }
    self iPrintLn("^5[MAXIX]^7 Copied " + copied + " weapons from " + target.name + ".");
}

maxix_clear_saved_loadout()
{
    self.maxix_loadout_saved = false;
    self.maxix_loadout_weapons = [];
    self.maxix_loadout_clip = [];
    self.maxix_loadout_stock = [];
    self.maxix_loadout_current = "none";
    self iPrintLn("^5[MAXIX]^7 Saved loadout cleared.");
}

maxix_give_start_ammo_all()
{
    weapons = self GetWeaponsListAll();
    if (!isDefined(weapons) || weapons.size == 0)
    {
        self iPrintLn("^3[MAXIX]^7 No weapons in inventory.");
        return;
    }
    for (i = 0; i < weapons.size; i++)
    {
        weapon_name = weapons[i];
        if (isDefined(weapon_name) && weapon_name != "none") self GiveStartAmmo(weapon_name);
    }
    self iPrintLn("^5[MAXIX]^7 Start ammo granted to inventory.");
}

maxix_print_primary_weapon()
{
    weapon_name = self GetCurrentPrimaryWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none") self iPrintLn("^3[MAXIX]^7 No primary weapon equipped.");
    else self iPrintLn("^5[MAXIX]^7 Primary: " + weapon_name + " | Clip " + self GetWeaponAmmoClip(weapon_name) + " | Stock " + self GetWeaponAmmoStock(weapon_name));
}

maxix_print_offhand_weapon()
{
    weapon_name = self GetCurrentOffhand();
    if (!isDefined(weapon_name) || weapon_name == "none") self iPrintLn("^3[MAXIX]^7 No offhand weapon equipped.");
    else self iPrintLn("^5[MAXIX]^7 Offhand: " + weapon_name);
}

maxix_switch_primary_weapon()
{
    weapon_name = self GetCurrentPrimaryWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX]^7 No primary weapon available.");
        return;
    }
    self SwitchToWeaponImmediate(weapon_name);
    self iPrintLn("^5[MAXIX]^7 Switched to primary: " + weapon_name);
}

maxix_cycle_primary_weapon(direction)
{
    weapons = self GetWeaponsListPrimaries();
    if (!isDefined(weapons) || weapons.size < 2)
    {
        self iPrintLn("^3[MAXIX]^7 At least two primary weapons are required.");
        return;
    }
    current = self GetCurrentWeapon();
    current_index = -1;
    for (i = 0; i < weapons.size; i++) if (weapons[i] == current) current_index = i;
    if (current_index < 0) current_index = 0;
    next_index = current_index + direction;
    if (next_index < 0) next_index = weapons.size - 1;
    if (next_index >= weapons.size) next_index = 0;
    self SwitchToWeaponImmediate(weapons[next_index]);
    self iPrintLn("^5[MAXIX]^7 Primary switched: " + weapons[next_index]);
}

maxix_save_position()
{
    self.maxix_saved_origin = self GetOrigin();
    self.maxix_position_saved = true;
    self iPrintLn("^5[MAXIX]^7 Position saved.");
}

maxix_return_saved_position()
{
    if (!self.maxix_position_saved || !isDefined(self.maxix_saved_origin))
    {
        self iPrintLn("^3[MAXIX]^7 No saved position.");
        return;
    }
    self SetOrigin(self.maxix_saved_origin);
    self iPrintLn("^5[MAXIX]^7 Returned to saved position.");
}

maxix_teleport_forward(distance)
{
    angles = self GetPlayerAngles();
    forward = AnglesToForward(angles);
    destination = self GetOrigin() + (forward * distance);
    self SetOrigin(destination);
    self iPrintLn("^5[MAXIX]^7 Teleported forward " + distance + " units.");
}

maxix_teleport_vertical(distance)
{
    self SetOrigin(self GetOrigin() + (0, 0, distance));
    self iPrintLn("^5[MAXIX]^7 Vertical teleport: " + distance + " units.");
}

maxix_teleport_to_team_spawn(team_name)
{
    spawn_class = "mp_tdm_spawn_allies_start";
    if (team_name == "axis") spawn_class = "mp_tdm_spawn_axis_start";
    spawns = GetSpawnArray(spawn_class);
    if (!isDefined(spawns) || spawns.size == 0)
    {
        self iPrintLn("^3[MAXIX]^7 No " + team_name + " TDM start spawns on this map.");
        return;
    }
    selected_spawn = spawns[0];
    self SetOrigin(selected_spawn.origin + (0, 0, 32));
    self iPrintLn("^5[MAXIX]^7 Teleported to " + team_name + " start spawn.");
}

maxix_teleport_random_team_spawn()
{
    if (isDefined(level.teamBased) && level.teamBased && isDefined(self.team))
    {
        self maxix_teleport_to_team_spawn(self.team);
        return;
    }
    if (RandomInt(2) == 0) self maxix_teleport_to_team_spawn("allies");
    else self maxix_teleport_to_team_spawn("axis");
}

maxix_capture_tracked_dvar(dvar_name)
{
    if (!isDefined(dvar_name) || dvar_name == "") return false;
    if (!isDefined(self.maxix_dvar_originals)) self.maxix_dvar_originals = [];
    if (!isDefined(self.maxix_dvar_originals[dvar_name]))
    {
        current_value = GetDvar(dvar_name);
        if (!isDefined(current_value) || current_value == "")
        {
            self iPrintLn("^3[MAXIX]^7 Dvar not found or unavailable: " + dvar_name);
            return false;
        }
        self.maxix_dvar_originals[dvar_name] = current_value;
        self.maxix_dvar_touched[self.maxix_dvar_touched.size] = dvar_name;
    }
    return true;
}

maxix_set_tracked_dvar(dvar_name, value)
{
    if (!self maxix_capture_tracked_dvar(dvar_name)) return;
    SetDvar(dvar_name, value);
    self iPrintLn("^5[MAXIX]^7 " + dvar_name + " -> " + value + " (host/local acceptance may vary).");
}

maxix_toggle_tracked_dvar(dvar_name)
{
    if (!self maxix_capture_tracked_dvar(dvar_name)) return;
    current_value = GetDvarInt(dvar_name);
    new_value = !current_value;
    SetDvar(dvar_name, new_value);
    self iPrintLn("^5[MAXIX]^7 " + dvar_name + " -> " + new_value + ".");
}

maxix_restore_tracked_dvar_names(names)
{
    if (!isDefined(names) || !isDefined(self.maxix_dvar_originals)) return;
    foreach (dvar_name in names)
    {
        original_value = self.maxix_dvar_originals[dvar_name];
        if (isDefined(original_value) && original_value != "")
        {
            SetDvar(dvar_name, original_value);
            self.maxix_dvar_originals[dvar_name] = undefined;
        }
    }
}

maxix_restore_match_rule_dvars()
{
    if (!isDefined(self.maxix_match_rule_dvars)) return;
    self maxix_restore_tracked_dvar_names(self.maxix_match_rule_dvars);
    self.maxix_match_rule_dvars = [];
    self iPrintLn("^5[MAXIX]^7 Original Match Rule Dvars restored.");
}

maxix_restore_dvar_lab()
{
    names = ["bg_bunnyHopAuto", "bg_climbAnything", "g_allowvote", "g_inactivity", "g_maxDroppedWeapons"];
    self maxix_restore_tracked_dvar_names(names);
    self iPrintLn("^5[MAXIX]^7 Original Dvar Lab settings restored.");
}

maxix_restore_tracked_dvars()
{
    if (isDefined(self.maxix_dvar_originals))
    {
        foreach (dvar_name, original_value in self.maxix_dvar_originals)
        {
            if (isDefined(original_value) && original_value != "") SetDvar(dvar_name, original_value);
        }
    }
    self.maxix_dvar_originals = [];
    self.maxix_dvar_touched = [];
    self iPrintLn("^5[MAXIX]^7 MAXIX-tracked Dvars restored.");
}

maxix_toggle_film_tweaks()
{
    if (!self maxix_capture_tracked_dvar("r_filmTweakEnable")) return;
    if (!self maxix_capture_tracked_dvar("r_filmUseTweaks")) return;
    new_state = !GetDvarInt("r_filmTweakEnable");
    SetDvar("r_filmTweakEnable", new_state);
    SetDvar("r_filmUseTweaks", new_state);
    self iPrintLn("^5[MAXIX]^7 Film tweaks master -> " + new_state + ".");
}

maxix_restore_filter_dvars()
{
    names = ["r_filmTweakEnable", "r_filmUseTweaks", "r_filmTweakDesaturation", "r_filmTweakContrast", "r_filmTweakInvert"];
    self maxix_restore_tracked_dvar_names(names);
    self iPrintLn("^5[MAXIX]^7 Original color filter values restored.");
}

maxix_adjust_mode_dvar(suffix, delta, minimum)
{
    game_type = GetDvar("g_gametype");
    if (isDefined(level.gametype)) game_type = level.gametype;
    if (!isDefined(game_type) || game_type == "") return;
    dvar_name = "scr_" + game_type + "_" + suffix;
    current_value = GetDvar(dvar_name);
    if (!isDefined(current_value) || current_value == "")
    {
        self iPrintLn("^3[MAXIX]^7 This gametype does not expose " + suffix + ".");
        return;
    }
    if (!self maxix_capture_tracked_dvar(dvar_name)) return;
    already_tracked = false;
    for (i = 0; i < self.maxix_match_rule_dvars.size; i++)
    {
        if (self.maxix_match_rule_dvars[i] == dvar_name) already_tracked = true;
    }
    if (!already_tracked) self.maxix_match_rule_dvars[self.maxix_match_rule_dvars.size] = dvar_name;
    new_value = GetDvarInt(dvar_name) + delta;
    if (new_value < minimum) new_value = minimum;
    SetDvar(dvar_name, new_value);
    self iPrintLn("^5[MAXIX]^7 " + suffix + " -> " + new_value + ".");
}

maxix_adjust_combat_dvar(dvar_name, delta, minimum)
{
    if (!self maxix_capture_tracked_dvar(dvar_name)) return;
    current_value = GetDvarFloat(dvar_name);
    new_value = current_value + delta;
    if (new_value < minimum) new_value = minimum;
    SetDvar(dvar_name, new_value);
    self iPrintLn("^5[MAXIX]^7 " + dvar_name + " -> " + new_value + ".");
}

maxix_change_player_team(target, team_name)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    if ((team_name == "allies" || team_name == "axis") && (!isDefined(level.teamBased) || !level.teamBased))
    {
        self iPrintLn("^3[MAXIX]^7 This gametype does not use teams.");
        return;
    }
    if (target == self && team_name == "spectator") self iPrintLn("^5[MAXIX]^7 Moving host to spectators.");
    target maps\mp\gametypes\_menus::addToTeam(team_name, undefined, true);
    self iPrintLn("^5[MAXIX]^7 " + target.name + " assigned to " + team_name + ".");
}

maxix_toggle_target_perk(target, perk_name)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    if (!isDefined(target.maxix_perks_added_by_menu)) target.maxix_perks_added_by_menu = [];
    perk_added_by_menu = false;
    if (isDefined(target.maxix_perks_added_by_menu[perk_name]) && target.maxix_perks_added_by_menu[perk_name]) perk_added_by_menu = true;
    if (target _hasPerk(perk_name))
    {
        if (perk_added_by_menu)
        {
            target _unsetPerk(perk_name);
            target.maxix_perks_added_by_menu[perk_name] = false;
            self iPrintLn("^5[MAXIX]^7 MAXIX target perk removed: " + perk_name);
        }
        else self iPrintLn("^3[MAXIX]^7 Target already has this perk in its loadout.");
    }
    else
    {
        target givePerk(perk_name, false);
        target.maxix_perks_added_by_menu[perk_name] = true;
        self iPrintLn("^5[MAXIX]^7 Target perk granted: " + perk_name + " (mode dependent).");
    }
}

maxix_clear_target_perks(target)
{
    if (!isDefined(target) || !isDefined(target.maxix_perks_added_by_menu)) return;
    foreach (perk_name, added in target.maxix_perks_added_by_menu)
    {
        if (added)
        {
            target _unsetPerk(perk_name);
            target.maxix_perks_added_by_menu[perk_name] = false;
        }
    }
    self iPrintLn("^5[MAXIX]^7 MAXIX-managed perks cleared from target.");
}

maxix_restore_target_controls(target)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    if (isDefined(target.maxix_frozen_by_maxix) && target.maxix_frozen_by_maxix)
    {
        target FreezeControls(0);
        target.maxix_frozen_by_maxix = false;
    }
    if (isDefined(target.maxix_weapons_disabled_by_maxix) && target.maxix_weapons_disabled_by_maxix)
    {
        target EnableWeapons();
        target.maxix_weapons_disabled_by_maxix = false;
    }
    self iPrintLn("^5[MAXIX]^7 MAXIX control restrictions restored for " + target.name + ".");
}

/* ----------------------- ALL PLAYERS CONTROL HUB ----------------------- */

maxix_count_other_players()
{
    count = 0;
    if (!isDefined(level.players)) return count;
    for (i = 0; i < level.players.size; i++)
    {
        target = level.players[i];
        if (isDefined(target) && isDefined(target.name) && target != self) count++;
    }
    return count;
}

maxix_count_all_player_flags(flag_name)
{
    count = 0;
    if (!isDefined(level.players)) return count;
    for (i = 0; i < level.players.size; i++)
    {
        target = level.players[i];
        if (!isDefined(target) || !isDefined(target.name) || target == self) continue;
        if (flag_name == "godmode" && isDefined(target.maxix_target_godmode_active) && target.maxix_target_godmode_active) count++;
        if (flag_name == "autoheal" && isDefined(target.maxix_target_autoheal_active) && target.maxix_target_autoheal_active) count++;
    }
    return count;
}

maxix_player_group_matches(target, group_name)
{
    if (!isDefined(target) || !isDefined(target.name) || target == self || !isDefined(target.team)) return false;
    if (target.team == "spectator" || (isDefined(target.sessionstate) && target.sessionstate == "spectator")) return false;

    target_is_bot = IsAI(target);
    same_team = false;
    if (isDefined(target.team) && isDefined(self.team)) same_team = (target.team == self.team);

    if (group_name == "players_all") return !target_is_bot;
    if (group_name == "players_team") return (!target_is_bot && same_team);
    if (group_name == "players_enemy") return (!target_is_bot && !same_team);
    if (group_name == "bots_all") return target_is_bot;
    if (group_name == "bots_team") return (target_is_bot && same_team);
    if (group_name == "bots_enemy") return (target_is_bot && !same_team);
    return false;
}

maxix_count_player_group(group_name)
{
    count = 0;
    if (!isDefined(level.players)) return count;
    for (i = 0; i < level.players.size; i++)
    {
        if (self maxix_player_group_matches(level.players[i], group_name)) count++;
    }
    return count;
}

maxix_count_group_flag(group_name, flag_name)
{
    count = 0;
    if (!isDefined(level.players)) return count;
    for (i = 0; i < level.players.size; i++)
    {
        target = level.players[i];
        if (!self maxix_player_group_matches(target, group_name)) continue;
        if (flag_name == "godmode" && isDefined(target.maxix_target_godmode_active) && target.maxix_target_godmode_active) count++;
        if (flag_name == "autoheal" && isDefined(target.maxix_target_autoheal_active) && target.maxix_target_autoheal_active) count++;
    }
    return count;
}

maxix_apply_player_group_action(group_name, action_name)
{
    changed = 0;
    teleport_index = 0;
    host_origin = self GetOrigin();
    host_angles = self GetPlayerAngles();

    if (!isDefined(level.players)) return;

    for (i = 0; i < level.players.size; i++)
    {
        target = level.players[i];
        if (!self maxix_player_group_matches(target, group_name)) continue;

        if (action_name == "teleport_to_host")
        {
            if (isAlive(target))
            {
                lane = teleport_index % 3;
                row = int(teleport_index / 3);
                offset_x = (lane * 64) - 64;
                offset_y = 72 + (row * 64);
                target SetOrigin(host_origin + (offset_x, offset_y, 0));
                target SetPlayerAngles(host_angles);
                teleport_index++;
                changed++;
            }
        }
        else if (action_name == "god_on") { self maxix_set_target_godmode(target, true); changed++; }
        else if (action_name == "god_off") { self maxix_set_target_godmode(target, false); changed++; }
        else if (action_name == "autoheal_on") { self maxix_set_target_autoheal(target, true); changed++; }
        else if (action_name == "autoheal_off") { self maxix_set_target_autoheal(target, false); changed++; }
        else if (action_name == "heal")
        {
            if (isDefined(target.maxhealth) && isAlive(target)) { target.health = target.maxhealth; changed++; }
        }
        else if (action_name == "freeze") { target FreezeControls(1); target.maxix_frozen_by_maxix = true; changed++; }
        else if (action_name == "unfreeze") { target FreezeControls(0); target.maxix_frozen_by_maxix = false; changed++; }
        else if (action_name == "restore") { self maxix_restore_target_modifications(target); changed++; }
    }

    self iPrintLn("^5[MAXIX GROUP]^7 " + group_name + " | " + action_name + " | " + changed + " targets.");
}

maxix_apply_all_players_action(action_name)
{
    self maxix_apply_player_group_action("players_all", action_name);
}

/* -------------------- PLAYER / BOT EXPANSION HELPERS ------------------- */

maxix_toggle_target_godmode(target)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    enabled = false;
    if (!isDefined(target.maxix_target_godmode_active) || !target.maxix_target_godmode_active) enabled = true;
    self maxix_set_target_godmode(target, enabled);
}

maxix_install_target_damage_filter()
{
    if (isDefined(level.maxix_damage_filter_installed) && level.maxix_damage_filter_installed) return;

    level.maxix_original_modify_player_damage = undefined;
    if (isDefined(level.modifyPlayerDamage))
        level.maxix_original_modify_player_damage = level.modifyPlayerDamage;

    level.modifyPlayerDamage = ::maxix_target_modify_player_damage;
    level.maxix_damage_filter_installed = true;
    if (!isDefined(level.maxix_damage_filter_watch_active) || !level.maxix_damage_filter_watch_active)
    {
        level.maxix_damage_filter_watch_active = true;
        level thread maxix_target_damage_filter_watch();
    }
}

maxix_target_modify_player_damage(victim, attacker, damage, means_of_death, weapon_name, point, direction, hit_location)
{
    if (isDefined(victim) && isDefined(victim.maxix_target_godmode_active) && victim.maxix_target_godmode_active)
        return 0;

    if (isDefined(attacker) && isDefined(attacker.maxix_oneshot_active) && attacker.maxix_oneshot_active && isDefined(victim) && victim != attacker)
        return 9999;

    if (isDefined(level.maxix_original_modify_player_damage))
        return [[level.maxix_original_modify_player_damage]](victim, attacker, damage, means_of_death, weapon_name, point, direction, hit_location);

    return damage;
}

maxix_restore_target_damage_filter_if_unused()
{
    if (!isDefined(level.maxix_damage_filter_installed) || !level.maxix_damage_filter_installed) return;

    if (isDefined(level.players))
    {
        foreach (candidate in level.players)
        {
            if (isDefined(candidate) && ((isDefined(candidate.maxix_target_godmode_active) && candidate.maxix_target_godmode_active) || (isDefined(candidate.maxix_oneshot_active) && candidate.maxix_oneshot_active)))
                return;
        }
    }

    if (isDefined(level.maxix_original_modify_player_damage))
        level.modifyPlayerDamage = level.maxix_original_modify_player_damage;
    else
        level.modifyPlayerDamage = undefined;

    level.maxix_original_modify_player_damage = undefined;
    level.maxix_damage_filter_installed = false;
}

maxix_target_damage_filter_watch()
{
    level endon("game_ended");
    for (;;)
    {
        wait 1.0;
        if (!isDefined(level.maxix_damage_filter_installed) || !level.maxix_damage_filter_installed) continue;
        active_target_found = false;
        if (isDefined(level.players))
        {
            foreach (candidate in level.players)
            {
                if (isDefined(candidate) && ((isDefined(candidate.maxix_target_godmode_active) && candidate.maxix_target_godmode_active) || (isDefined(candidate.maxix_oneshot_active) && candidate.maxix_oneshot_active)))
                {
                    active_target_found = true;
                    break;
                }
            }
        }
        if (!active_target_found)
        {
            if (isDefined(level.maxix_original_modify_player_damage))
                level.modifyPlayerDamage = level.maxix_original_modify_player_damage;
            else
                level.modifyPlayerDamage = undefined;
            level.maxix_original_modify_player_damage = undefined;
            level.maxix_damage_filter_installed = false;
        }
    }
}

maxix_set_target_godmode(target, enabled)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    if (enabled)
    {
        self maxix_install_target_damage_filter();
        if (!isDefined(target.maxix_target_godmode_active) || !target.maxix_target_godmode_active)
        {
            target.maxix_target_godmode_active = true;
            if (!isDefined(target.maxix_target_godmode_original_maxhealth))
            {
                if (isDefined(target.maxhealth)) target.maxix_target_godmode_original_maxhealth = target.maxhealth;
                else target.maxix_target_godmode_original_maxhealth = 100;
            }
            // High reserve health is required because the IW6 melee/knife path can bypass
            // the normal CanDamage flag on some gametypes. Original maxhealth is restored on OFF.
            target.maxix_target_godmode_health_cap = 999999;
            target.maxhealth = target.maxix_target_godmode_health_cap;
            target.health = target.maxix_target_godmode_health_cap;
            target SetCanDamage(0);
            target thread maxix_target_godmode_loop();
            target thread maxix_target_godmode_damage_guard();
        }
        self iPrintLn("^5[MAXIX]^7 Target God Mode enabled: " + target.name);
    }
    else
    {
        if (isDefined(target.maxix_target_godmode_active) && target.maxix_target_godmode_active)
        {
            target.maxix_target_godmode_active = false;
            target notify("maxix_stop_target_godmode");
            if (isDefined(target.maxhealth) && isDefined(target.maxix_target_godmode_original_maxhealth))
            {
                target.maxhealth = target.maxix_target_godmode_original_maxhealth;
                if (isDefined(target.health) && target.health > target.maxhealth) target.health = target.maxhealth;
            }
            target.maxix_target_godmode_health_cap = undefined;
            target.maxix_target_godmode_original_maxhealth = undefined;
            target SetCanDamage(1);
            self maxix_restore_target_damage_filter_if_unused();
        }
        self iPrintLn("^5[MAXIX]^7 Target God Mode disabled: " + target.name);
    }
}

maxix_target_godmode_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_target_godmode");
    level endon("game_ended");

    for (;;)
    {
        if (!isDefined(self.maxix_target_godmode_active) || !self.maxix_target_godmode_active) return;
        self SetCanDamage(0);
        if (isDefined(self.maxix_target_godmode_health_cap))
        {
            self.maxhealth = self.maxix_target_godmode_health_cap;
            if (isDefined(self.health) && self.health < self.maxix_target_godmode_health_cap)
                self.health = self.maxix_target_godmode_health_cap;
        }
        wait 0.025;
    }
}

maxix_target_godmode_damage_guard()
{
    self endon("disconnect");
    self endon("maxix_stop_target_godmode");
    level endon("game_ended");

    for (;;)
    {
        self waittill("damage", damage, attacker, direction_vec, point, means_of_death, model_name, tag_name, part_name, damage_flags, weapon_name);
        if (!isDefined(self.maxix_target_godmode_active) || !self.maxix_target_godmode_active) return;
        if (isDefined(self.maxix_target_godmode_health_cap))
        {
            self.maxhealth = self.maxix_target_godmode_health_cap;
            self.health = self.maxix_target_godmode_health_cap;
        }
        self SetCanDamage(0);
    }
}

maxix_toggle_target_autoheal(target)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    enabled = false;
    if (!isDefined(target.maxix_target_autoheal_active) || !target.maxix_target_autoheal_active) enabled = true;
    self maxix_set_target_autoheal(target, enabled);
}

maxix_set_target_autoheal(target, enabled)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    if (enabled)
    {
        if (!isDefined(target.maxix_target_autoheal_active) || !target.maxix_target_autoheal_active)
        {
            target.maxix_target_autoheal_active = true;
            target thread maxix_target_autoheal_loop();
        }
        self iPrintLn("^5[MAXIX]^7 Target Auto Heal enabled: " + target.name);
    }
    else
    {
        if (isDefined(target.maxix_target_autoheal_active) && target.maxix_target_autoheal_active)
        {
            target.maxix_target_autoheal_active = false;
            target notify("maxix_stop_target_autoheal");
        }
        self iPrintLn("^5[MAXIX]^7 Target Auto Heal disabled: " + target.name);
    }
}

maxix_target_autoheal_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_target_autoheal");
    level endon("game_ended");
    for (;;)
    {
        if (isAlive(self) && isDefined(self.maxhealth) && self.maxhealth > 0)
        {
            if (!isDefined(self.health) || self.health < self.maxhealth)
                self.health = self.maxhealth;
        }
        wait 0.10;
    }
}

maxix_set_target_health(target, health_value)
{
    if (!isDefined(target) || !isDefined(target.name) || !isDefined(target.maxhealth))
    {
        self iPrintLn("^3[MAXIX]^7 Target health data is unavailable.");
        return;
    }

    if (!isDefined(target.maxix_original_maxhealth_saved) || !target.maxix_original_maxhealth_saved)
    {
        target.maxix_original_maxhealth = target.maxhealth;
        target.maxix_original_maxhealth_saved = true;
    }

    target.maxhealth = health_value;
    target.health = health_value;
    self iPrintLn("^5[MAXIX]^7 Target health set to " + health_value + ": " + target.name);
}

maxix_give_target_catalog_weapon(target, weapon_name)
{
    if (!isDefined(target) || !isDefined(target.name) || !isDefined(weapon_name) || weapon_name == "none") return;
    if (!isDefined(level.weaponList))
    {
        self iPrintLn("^3[MAXIX]^7 Weapon catalogue unavailable in this gametype.");
        return;
    }

    found = false;
    for (i = 0; i < level.weaponList.size; i++)
    {
        if (level.weaponList[i] == weapon_name) { found = true; break; }
    }
    if (!found)
    {
        self iPrintLn("^3[MAXIX]^7 Weapon is not available in the active MP weapon table.");
        return;
    }

    target GiveWeapon(weapon_name);
    target GiveMaxAmmo(weapon_name);
    target SwitchToWeapon(weapon_name);
    self iPrintLn("^5[MAXIX]^7 " + weapon_name + " given to " + target.name + ".");
}

maxix_print_extended_target_report(target)
{
    if (!isDefined(target) || !isDefined(target.name)) return;
    weapons = target GetWeaponsListAll();
    weapon_count = 0;
    if (isDefined(weapons)) weapon_count = weapons.size;
    team_name = "unknown";
    if (isDefined(target.team)) team_name = target.team;
    else if (isDefined(target.pers) && isDefined(target.pers["team"])) team_name = target.pers["team"];
    bot_state = "HUMAN";
    if (isDefined(target.pers) && isDefined(target.pers["isBot"]) && target.pers["isBot"]) bot_state = "BOT";
    current_weapon = target GetCurrentWeapon();
    if (!isDefined(current_weapon)) current_weapon = "unknown";
    score_value = 0;
    if (isDefined(target.score)) score_value = target.score;
    health_value = "N/A";
    if (isDefined(target.health)) health_value = target.health;
    maxhealth_value = "N/A";
    if (isDefined(target.maxhealth)) maxhealth_value = target.maxhealth;
    origin_value = "N/A";
    if (isDefined(target.origin)) origin_value = target.origin;

    self iPrintLn("^5[MAXIX PLAYER]^7 " + target.name + " | " + bot_state + " | team=" + team_name);
    self iPrintLn("^5[MAXIX PLAYER]^7 score=" + score_value + " | health=" + health_value + "/" + maxhealth_value + " | weapons=" + weapon_count);
    self iPrintLn("^5[MAXIX PLAYER]^7 weapon=" + current_weapon + " | origin=" + origin_value);
    if (bot_state == "BOT")
    {
        self iPrintLn("^5[MAXIX BOT]^7 difficulty=" + target BotGetDifficulty() + " | personality=" + target BotGetPersonality());
        self iPrintLn("^5[MAXIX BOT]^7 strategy=" + target BotGetDifficultySetting("strategyLevel") + " | grenades=" + target BotGetDifficultySetting("allowGrenades"));
    }
}

maxix_restore_target_modifications(target)
{
    if (!isDefined(target) || !isDefined(target.name)) return;

    if (isDefined(target.maxix_target_godmode_active) && target.maxix_target_godmode_active)
    {
        self maxix_set_target_godmode(target, false);
    }
    if (isDefined(target.maxix_target_autoheal_active) && target.maxix_target_autoheal_active)
    {
        target.maxix_target_autoheal_active = false;
        target notify("maxix_stop_target_autoheal");
    }
    if (isDefined(target.maxix_original_maxhealth_saved) && target.maxix_original_maxhealth_saved)
    {
        target.maxhealth = target.maxix_original_maxhealth;
        if (isDefined(target.health) && target.health > target.maxhealth) target.health = target.maxhealth;
        target.maxix_original_maxhealth_saved = false;
    }
    self maxix_restore_target_controls(target);
    self maxix_clear_target_perks(target);
    if (isDefined(target.pers) && isDefined(target.pers["isBot"]) && target.pers["isBot"])
        self maxix_restore_bot_ai_snapshot(target);
    self iPrintLn("^5[MAXIX]^7 MAXIX target changes restored for " + target.name + ".");
}

maxix_is_bot_target(target)
{
    if (!isDefined(target)) return false;
    if (IsAI(target)) return true;
    if (!isDefined(target.pers) || !isDefined(target.pers["isBot"])) return false;
    return target.pers["isBot"];
}

maxix_capture_bot_snapshot(target)
{
    if (!self maxix_is_bot_target(target)) return;
    if (isDefined(target.maxix_bot_snapshot_captured) && target.maxix_bot_snapshot_captured) return;

    target.maxix_bot_snapshot_captured = true;
    target.maxix_bot_original_difficulty = target BotGetDifficulty();
    target.maxix_bot_original_personality = target BotGetPersonality();
    target.maxix_bot_original_settings = [];
    target.maxix_bot_original_settings["strategyLevel"] = target BotGetDifficultySetting("strategyLevel");
    target.maxix_bot_original_settings["allowGrenades"] = target BotGetDifficultySetting("allowGrenades");
    target.maxix_bot_original_settings["throwKnifeChance"] = target BotGetDifficultySetting("throwKnifeChance");
}

maxix_set_bot_difficulty(target, difficulty)
{
    if (!self maxix_is_bot_target(target)) return;
    self maxix_capture_bot_snapshot(target);
    target maps\mp\bots\_bots_util::bot_set_difficulty(difficulty);
    self iPrintLn("^5[MAXIX BOT]^7 " + target.name + " difficulty -> " + difficulty);
}

maxix_set_bot_personality(target, personality)
{
    if (!self maxix_is_bot_target(target)) return;
    self maxix_capture_bot_snapshot(target);
    target maps\mp\bots\_bots_util::bot_set_personality(personality);
    self iPrintLn("^5[MAXIX BOT]^7 " + target.name + " personality -> " + personality);
}

maxix_clear_bot_script_goal(target)
{
    if (!self maxix_is_bot_target(target)) return;
    target BotClearScriptGoal();
    target BotSetScriptMove(0, 0);
    target BotSetStance("none");
    self iPrintLn("^5[MAXIX BOT]^7 Script goal cleared for " + target.name + ".");
}

maxix_restore_bot_ai_snapshot(target)
{
    if (!self maxix_is_bot_target(target)) return;
    self maxix_restore_bot_controls(target);

    if (isDefined(target.maxix_bot_snapshot_captured) && target.maxix_bot_snapshot_captured)
    {
        if (isDefined(target.maxix_bot_original_difficulty))
            target maps\mp\bots\_bots_util::bot_set_difficulty(target.maxix_bot_original_difficulty);
        if (isDefined(target.maxix_bot_original_personality))
            target maps\mp\bots\_bots_util::bot_set_personality(target.maxix_bot_original_personality);

        if (isDefined(target.maxix_bot_original_settings))
        {
            if (isDefined(target.maxix_bot_original_settings["strategyLevel"])) target BotSetDifficultySetting("strategyLevel", target.maxix_bot_original_settings["strategyLevel"]);
            if (isDefined(target.maxix_bot_original_settings["allowGrenades"])) target BotSetDifficultySetting("allowGrenades", target.maxix_bot_original_settings["allowGrenades"]);
            if (isDefined(target.maxix_bot_original_settings["throwKnifeChance"])) target BotSetDifficultySetting("throwKnifeChance", target.maxix_bot_original_settings["throwKnifeChance"]);
        }
        target.maxix_bot_snapshot_captured = false;
        self iPrintLn("^5[MAXIX BOT]^7 Original AI snapshot restored for " + target.name + ".");
    }
    else
    {
        self iPrintLn("^3[MAXIX BOT]^7 No MAXIX AI snapshot was captured; basic bot flags reset only.");
    }
}

maxix_cycle_bot_spawn_team()
{
    if (!isDefined(self.maxix_bot_spawn_team)) self.maxix_bot_spawn_team = "auto";
    if (self.maxix_bot_spawn_team == "auto") self.maxix_bot_spawn_team = "ally";
    else if (self.maxix_bot_spawn_team == "ally") self.maxix_bot_spawn_team = "enemy";
    else self.maxix_bot_spawn_team = "auto";

    if (self.maxix_bot_spawn_team == "ally") self iPrintLn("^5[MAXIX BOT]^7 Spawn team: MY TEAM");
    else if (self.maxix_bot_spawn_team == "enemy") self iPrintLn("^5[MAXIX BOT]^7 Spawn team: ENEMIES");
    else self iPrintLn("^5[MAXIX BOT]^7 Spawn team: AUTO");
}

maxix_assign_spawned_bots_team(existing_bots, target_team, requested_count)
{
    self endon("disconnect");
    level endon("game_ended");

    if (!isDefined(existing_bots)) existing_bots = [];
    if (!isDefined(target_team) || target_team == "auto") return;
    if (!isDefined(level.teamBased) || !level.teamBased) return;

    assigned_bots = [];
    elapsed = 0;
    while (elapsed < 4.0)
    {
        if (isDefined(level.players))
        {
            foreach (bot in level.players)
            {
                if (!self maxix_is_bot_target(bot) || !isDefined(bot.name) || !isDefined(bot.team)) continue;
                if (bot.team == "spectator" || (isDefined(bot.sessionstate) && bot.sessionstate == "spectator")) continue;

                already_present = false;
                for (i = 0; i < existing_bots.size; i++)
                {
                    if (existing_bots[i] == bot) { already_present = true; break; }
                }
                if (already_present) continue;

                already_assigned = false;
                for (i = 0; i < assigned_bots.size; i++)
                {
                    if (assigned_bots[i] == bot) { already_assigned = true; break; }
                }
                if (already_assigned) continue;

                team_name = target_team;
                if (target_team == "ally") team_name = self.team;
                else if (target_team == "enemy")
                {
                    if (self.team == "axis") team_name = "allies";
                    else team_name = "axis";
                }

                if (isDefined(team_name) && team_name != "" && bot.team != team_name)
                    bot maps\mp\gametypes\_menus::addToTeam(team_name, undefined, true);

                assigned_bots[assigned_bots.size] = bot;
            }
        }
        if (isDefined(requested_count) && requested_count > 0 && assigned_bots.size >= requested_count) break;
        wait 0.10;
        elapsed += 0.10;
    }

    self iPrintLn("^5[MAXIX BOT]^7 Team assignment finished: " + assigned_bots.size + " new bots handled.");
}

maxix_spawn_test_clients(count)
{
    if (!self isHost()) return;
    if (!isDefined(count) || count < 1) count = 1;
    if (count > 8) count = 8;

    existing_bots = [];
    if (isDefined(level.players))
    {
        foreach (candidate in level.players)
        {
            if (self maxix_is_bot_target(candidate)) existing_bots[existing_bots.size] = candidate;
        }
    }

    if (self.maxix_bot_spawn_team != "auto" && isDefined(level.teamBased) && level.teamBased)
        self thread maxix_assign_spawned_bots_team(existing_bots, self.maxix_bot_spawn_team, count);

    executecommand("spawnBot " + count);
    self iPrintLn("^5[MAXIX BOT]^7 AlterWare spawnBot request: " + count + " | Team: " + self.maxix_bot_spawn_team + ". Server capacity is enforced by AlterWare.");
}

maxix_apply_bot_difficulty_all(difficulty)
{
    count = 0;
    if (!isDefined(level.players)) return;
    foreach(target in level.players)
    {
        if (self maxix_is_bot_target(target))
        {
            target maps\mp\bots\_bots_util::bot_set_difficulty(difficulty);
            count++;
        }
    }
    self iPrintLn("^5[MAXIX BOT]^7 Difficulty " + difficulty + " applied to " + count + " bots.");
}

maxix_apply_bot_personality_all(personality)
{
    count = 0;
    if (!isDefined(level.players)) return;
    foreach(target in level.players)
    {
        if (self maxix_is_bot_target(target))
        {
            target maps\mp\bots\_bots_util::bot_set_personality(personality);
            count++;
        }
    }
    self iPrintLn("^5[MAXIX BOT]^7 Personality " + personality + " applied to " + count + " bots.");
}

maxix_toggle_global_bot_flag(flag_name)
{
    if (!isDefined(self.maxix_global_bot_flags)) self.maxix_global_bot_flags = [];
    active = false;
    if (isDefined(self.maxix_global_bot_flags[flag_name])) active = self.maxix_global_bot_flags[flag_name];
    active = !active;

    count = 0;
    if (isDefined(level.players))
    {
        foreach(target in level.players)
        {
            if (self maxix_is_bot_target(target))
            {
                target BotSetFlag(flag_name, active);
                count++;
            }
        }
    }
    self.maxix_global_bot_flags[flag_name] = active;
    self iPrintLn("^5[MAXIX BOT]^7 Global " + flag_name + " = " + active + " on " + count + " bots.");
}

maxix_restore_global_bot_flags()
{
    if (!isDefined(self.maxix_global_bot_flags)) self.maxix_global_bot_flags = [];
    flags = ["force_sprint", "cautious", "prefer_melee", "no_enemy_search", "path_traverse_wait", "grenade_objectives", "disable_movement", "disable_rotation"];
    count = 0;
    if (isDefined(level.players))
    {
        foreach(target in level.players)
        {
            if (self maxix_is_bot_target(target))
            {
                for (i = 0; i < flags.size; i++)
                {
                    if (isDefined(self.maxix_global_bot_flags[flags[i]]) && self.maxix_global_bot_flags[flags[i]])
                        target BotSetFlag(flags[i], false);
                }
                count++;
            }
        }
    }
    for (i = 0; i < flags.size; i++) self.maxix_global_bot_flags[flags[i]] = false;
    self iPrintLn("^5[MAXIX BOT]^7 MAXIX global bot flags cleared for " + count + " bots.");
}

/* ----------------------- ENTITY / VEHICLE BROWSERS --------------------- */

maxix_refresh_entity_targets()
{
    self.maxix_entity_targets = [];
    models = GetEntArray("script_model", "classname");
    if (!isDefined(models)) return;

    // Keep a bounded snapshot: the menu is a browser, not a bulk entity dumper.
    for (i = 0; i < models.size; i++)
    {
        ent = models[i];
        if (!isDefined(ent) || !isDefined(ent.origin)) continue;
        if (isDefined(ent.maxix_world_marker) && ent.maxix_world_marker) continue;
        self.maxix_entity_targets[self.maxix_entity_targets.size] = ent;
        if (self.maxix_entity_targets.size >= 96) break;
    }
    if (self.maxix_entity_page < 0) self.maxix_entity_page = 0;
}

maxix_build_entity_list_items()
{
    items = [];
    self.maxix_entity_menu_map = [];
    page_size = 5;
    total = self.maxix_entity_targets.size;
    start_index = self.maxix_entity_page * page_size;
    if (start_index >= total && self.maxix_entity_page > 0)
    {
        self.maxix_entity_page = 0;
        start_index = 0;
    }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;

    if (total == 0)
    {
        items[items.size] = "NO MAP MODELS FOUND";
        self.maxix_entity_menu_map[self.maxix_entity_menu_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = "MAP MODEL " + (i + 1);
            self.maxix_entity_menu_map[self.maxix_entity_menu_map.size] = i;
        }
    }
    if (self.maxix_entity_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_entity_menu_map[self.maxix_entity_menu_map.size] = -1;
    }
    if (end_index < total)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_entity_menu_map[self.maxix_entity_menu_map.size] = -2;
    }
    items[items.size] = "REFRESH SCAN";
    self.maxix_entity_menu_map[self.maxix_entity_menu_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_entity_menu_map[self.maxix_entity_menu_map.size] = -4;
    return items;
}

maxix_refresh_vehicle_targets()
{
    self.maxix_vehicle_targets = [];
    vehicles = GetEntArray("script_vehicle", "classname");
    if (!isDefined(vehicles)) return;

    for (i = 0; i < vehicles.size; i++)
    {
        vehicle = vehicles[i];
        if (!isDefined(vehicle) || !isDefined(vehicle.origin)) continue;
        self.maxix_vehicle_targets[self.maxix_vehicle_targets.size] = vehicle;
        if (self.maxix_vehicle_targets.size >= 48) break;
    }
    if (self.maxix_vehicle_page < 0) self.maxix_vehicle_page = 0;
}

maxix_build_vehicle_list_items()
{
    items = [];
    self.maxix_vehicle_menu_map = [];
    page_size = 5;
    total = self.maxix_vehicle_targets.size;
    start_index = self.maxix_vehicle_page * page_size;
    if (start_index >= total && self.maxix_vehicle_page > 0)
    {
        self.maxix_vehicle_page = 0;
        start_index = 0;
    }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;

    if (total == 0)
    {
        items[items.size] = "NO ACTIVE VEHICLES";
        self.maxix_vehicle_menu_map[self.maxix_vehicle_menu_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = "ACTIVE VEHICLE " + (i + 1);
            self.maxix_vehicle_menu_map[self.maxix_vehicle_menu_map.size] = i;
        }
    }
    if (self.maxix_vehicle_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_vehicle_menu_map[self.maxix_vehicle_menu_map.size] = -1;
    }
    if (end_index < total)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_vehicle_menu_map[self.maxix_vehicle_menu_map.size] = -2;
    }
    items[items.size] = "REFRESH LIST";
    self.maxix_vehicle_menu_map[self.maxix_vehicle_menu_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_vehicle_menu_map[self.maxix_vehicle_menu_map.size] = -4;
    return items;
}

maxix_refresh_vehicle_spawner_targets()
{
    self.maxix_vehicle_spawner_targets = [];
    spawners = Vehicle_GetSpawnerArray();
    if (!isDefined(spawners)) return;

    for (i = 0; i < spawners.size; i++)
    {
        spawner = spawners[i];
        if (!isDefined(spawner) || !isDefined(spawner.origin)) continue;
        self.maxix_vehicle_spawner_targets[self.maxix_vehicle_spawner_targets.size] = spawner;
        if (self.maxix_vehicle_spawner_targets.size >= 48) break;
    }
    if (self.maxix_vehicle_spawner_page < 0) self.maxix_vehicle_spawner_page = 0;
}

maxix_build_vehicle_spawner_items()
{
    items = [];
    self.maxix_vehicle_spawner_menu_map = [];
    page_size = 5;
    total = self.maxix_vehicle_spawner_targets.size;
    start_index = self.maxix_vehicle_spawner_page * page_size;
    if (start_index >= total && self.maxix_vehicle_spawner_page > 0)
    {
        self.maxix_vehicle_spawner_page = 0;
        start_index = 0;
    }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;

    if (total == 0)
    {
        items[items.size] = "NO VEHICLE SPAWNERS";
        self.maxix_vehicle_spawner_menu_map[self.maxix_vehicle_spawner_menu_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = "VEHICLE SPAWNER " + (i + 1);
            self.maxix_vehicle_spawner_menu_map[self.maxix_vehicle_spawner_menu_map.size] = i;
        }
    }
    if (self.maxix_vehicle_spawner_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_vehicle_spawner_menu_map[self.maxix_vehicle_spawner_menu_map.size] = -1;
    }
    if (end_index < total)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_vehicle_spawner_menu_map[self.maxix_vehicle_spawner_menu_map.size] = -2;
    }
    items[items.size] = "REFRESH LIST";
    self.maxix_vehicle_spawner_menu_map[self.maxix_vehicle_spawner_menu_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_vehicle_spawner_menu_map[self.maxix_vehicle_spawner_menu_map.size] = -4;
    return items;
}

maxix_refresh_vehicle_node_targets()
{
    self.maxix_vehicle_node_targets = [];
    nodes = GetVehicleNodeArray("info_vehicle_node", "classname");
    if (!isDefined(nodes)) return;

    for (i = 0; i < nodes.size; i++)
    {
        node = nodes[i];
        if (!isDefined(node) || !isDefined(node.origin)) continue;
        self.maxix_vehicle_node_targets[self.maxix_vehicle_node_targets.size] = node;
        if (self.maxix_vehicle_node_targets.size >= 64) break;
    }
    if (self.maxix_vehicle_node_page < 0) self.maxix_vehicle_node_page = 0;
}

maxix_build_vehicle_node_items()
{
    items = [];
    self.maxix_vehicle_node_menu_map = [];
    page_size = 5;
    total = self.maxix_vehicle_node_targets.size;
    start_index = self.maxix_vehicle_node_page * page_size;
    if (start_index >= total && self.maxix_vehicle_node_page > 0)
    {
        self.maxix_vehicle_node_page = 0;
        start_index = 0;
    }
    end_index = start_index + page_size;
    if (end_index > total) end_index = total;

    if (total == 0)
    {
        items[items.size] = "NO VEHICLE PATH NODES";
        self.maxix_vehicle_node_menu_map[self.maxix_vehicle_node_menu_map.size] = -5;
    }
    else
    {
        for (i = start_index; i < end_index; i++)
        {
            items[items.size] = "PATH NODE " + (i + 1);
            self.maxix_vehicle_node_menu_map[self.maxix_vehicle_node_menu_map.size] = i;
        }
    }
    if (self.maxix_vehicle_node_page > 0)
    {
        items[items.size] = "< PREVIOUS PAGE";
        self.maxix_vehicle_node_menu_map[self.maxix_vehicle_node_menu_map.size] = -1;
    }
    if (end_index < total)
    {
        items[items.size] = "NEXT PAGE >";
        self.maxix_vehicle_node_menu_map[self.maxix_vehicle_node_menu_map.size] = -2;
    }
    items[items.size] = "REFRESH LIST";
    self.maxix_vehicle_node_menu_map[self.maxix_vehicle_node_menu_map.size] = -3;
    items[items.size] = "BACK";
    self.maxix_vehicle_node_menu_map[self.maxix_vehicle_node_menu_map.size] = -4;
    return items;
}

maxix_print_entity_details(entity)
{
    if (!isDefined(entity) || !isDefined(entity.origin))
    {
        self iPrintLn("^3[MAXIX]^7 Entity reference is no longer valid.");
        return;
    }
    self iPrintLn("^5[MAXIX]^7 Entity origin: " + entity.origin);
    if (isDefined(entity.classname)) self iPrintLn("^5[MAXIX]^7 Class: " + entity.classname);
    if (isDefined(entity.targetname)) self iPrintLn("^5[MAXIX]^7 Target: " + entity.targetname);
    if (isDefined(entity.angles)) self iPrintLn("^5[MAXIX]^7 Angles: " + entity.angles);
}

maxix_print_vehicle_details(vehicle)
{
    if (!isDefined(vehicle) || !isDefined(vehicle.origin))
    {
        self iPrintLn("^3[MAXIX]^7 Vehicle reference is no longer valid.");
        return;
    }
    self iPrintLn("^5[MAXIX]^7 Vehicle origin: " + vehicle.origin);
    if (isDefined(vehicle.vehicletype)) self iPrintLn("^5[MAXIX]^7 Type: " + vehicle.vehicletype);
    if (isDefined(vehicle.classname)) self iPrintLn("^5[MAXIX]^7 Class: " + vehicle.classname);
    if (isDefined(vehicle.health)) self iPrintLn("^5[MAXIX]^7 Health: " + vehicle.health);
    if (isDefined(vehicle.riders)) self iPrintLn("^5[MAXIX]^7 Riders tracked: " + vehicle.riders.size);
}

maxix_teleport_near_entity(entity)
{
    if (!isDefined(entity) || !isDefined(entity.origin))
    {
        self iPrintLn("^3[MAXIX]^7 Entity is no longer available.");
        return;
    }
    self SetOrigin(entity.origin + (0, 0, 64));
    self iPrintLn("^5[MAXIX]^7 Teleported near selected map object.");
}

maxix_spawn_world_marker_at(model_name, marker_origin, marker_angles)
{
    if (!isDefined(model_name) || (model_name != "test_sphere_silver" && model_name != "test_sphere_redchrome"))
    {
        self iPrintLn("^3[MAXIX]^7 Unsupported marker model.");
        return;
    }
    if (!isDefined(marker_origin)) return;
    marker = Spawn("script_model", marker_origin);
    if (!isDefined(marker))
    {
        self iPrintLn("^3[MAXIX]^7 Marker spawn failed.");
        return;
    }
    marker SetModel(model_name);
    marker NotSolid();
    if (isDefined(marker_angles)) marker.angles = marker_angles;
    marker.maxix_world_marker = true;
    self.maxix_world_entities[self.maxix_world_entities.size] = marker;
    self iPrintLn("^5[MAXIX]^7 Marker created at selected world position.");
}

maxix_spawn_world_marker(model_name)
{
    if (!isDefined(model_name) || (model_name != "test_sphere_silver" && model_name != "test_sphere_redchrome"))
    {
        self iPrintLn("^3[MAXIX]^7 Unsupported marker model.");
        return;
    }
    angles = self GetPlayerAngles();
    forward = AnglesToForward(angles);
    marker_origin = self GetOrigin() + (forward * 100) + (0, 0, 16);
    marker = Spawn("script_model", marker_origin);
    if (!isDefined(marker))
    {
        self iPrintLn("^3[MAXIX]^7 Marker spawn failed.");
        return;
    }
    marker SetModel(model_name);
    marker NotSolid();
    marker.angles = angles;
    marker.maxix_world_marker = true;
    self.maxix_world_entities[self.maxix_world_entities.size] = marker;
    self iPrintLn("^5[MAXIX]^7 World marker created: " + model_name + ".");
}

maxix_delete_last_world_marker()
{
    if (!isDefined(self.maxix_world_entities) || self.maxix_world_entities.size == 0)
    {
        self iPrintLn("^3[MAXIX]^7 No MAXIX world marker to delete.");
        return;
    }
    for (i = self.maxix_world_entities.size - 1; i >= 0; i--)
    {
        marker = self.maxix_world_entities[i];
        if (isDefined(marker))
        {
            marker Delete();
            self.maxix_world_entities[i] = undefined;
            self iPrintLn("^5[MAXIX]^7 Last marker deleted.");
            return;
        }
    }
    self iPrintLn("^3[MAXIX]^7 No active MAXIX world marker remains.");
}

maxix_clear_world_markers()
{
    removed = 0;
    if (isDefined(self.maxix_world_entities))
    {
        for (i = 0; i < self.maxix_world_entities.size; i++)
        {
            marker = self.maxix_world_entities[i];
            if (isDefined(marker)) { marker Delete(); removed++; }
        }
    }
    self.maxix_world_entities = [];
    self iPrintLn("^5[MAXIX]^7 Cleared " + removed + " MAXIX world markers.");
}

maxix_print_vehicle_spawner_count()
{
    spawners = Vehicle_GetSpawnerArray();
    if (!isDefined(spawners)) { self iPrintLn("^3[MAXIX]^7 Vehicle spawner array unavailable."); return; }
    self iPrintLn("^5[MAXIX]^7 Vehicle spawners on this map: " + spawners.size);
}

maxix_print_vehicle_node_count()
{
    nodes = GetVehicleNodeArray("info_vehicle_node", "classname");
    if (!isDefined(nodes)) { self iPrintLn("^3[MAXIX]^7 Vehicle node array unavailable."); return; }
    self iPrintLn("^5[MAXIX]^7 Vehicle path nodes on this map: " + nodes.size);
}

maxix_try_team_tank()
{
    spawners = Vehicle_GetSpawnerArray();
    if (!isDefined(spawners) || spawners.size == 0)
    {
        self iPrintLn("^3[MAXIX]^7 No vehicle spawners on this map.");
        return;
    }
    if (!isDefined(level.tankSpawner) || !isDefined(level.tankSpawner["allies"]) || !isDefined(level.tankSpawner["axis"]))
    {
        self iPrintLn("^3[MAXIX]^7 Team tank system is not initialized on this map.");
        return;
    }
    if (!isDefined(getVehicleNode("startnode", "targetname")))
    {
        self iPrintLn("^3[MAXIX]^7 Tank requires a map startnode; unsupported here.");
        return;
    }
    if (isDefined(level.tankInUse) && level.tankInUse)
    {
        self iPrintLn("^3[MAXIX]^7 A team tank is already active.");
        return;
    }
    if (self.team == "allies")
    {
        tank = level.tankSpawner["allies"] maps\mp\killstreaks\_tank::spawnArmor(self, "vehicle_bradley");
    }
    else if (self.team == "axis")
    {
        tank = level.tankSpawner["axis"] maps\mp\killstreaks\_tank::spawnArmor(self, "vehicle_bmp");
    }
    else
    {
        self iPrintLn("^3[MAXIX]^7 Join Allies or Axis before requesting a team tank.");
        return;
    }
    if (isDefined(tank))
    {
        tank maps\mp\killstreaks\_tank::startTank();
        self iPrintLn("^5[MAXIX]^7 Team tank requested. Control is map-dependent.");
    }
}

maxix_spawn_test_client()
{
    // AlterWare registers spawnBot in its bots component and exposes executecommand to GSC.
    // Avoid linking the stock _dev.gsc script: it is not guaranteed to be loaded in MP.
    if (!self isHost())
    {
        self iPrintLn("^3[MAXIX]^7 Spawn Bot is host-only.");
        return;
    }

    executecommand("spawnBot 1");
    self iPrintLn("^5[MAXIX]^7 AlterWare spawnBot request sent. Refresh PLAYERS to see the result.");
}

maxix_print_bot_count()
{
    count = 0;
    if (isDefined(level.players))
    {
        foreach (player in level.players)
        {
            if (isDefined(player) && isDefined(player.pers) && isDefined(player.pers["isBot"]) && player.pers["isBot"]) count++;
        }
    }
    self iPrintLn("^5[MAXIX]^7 Connected test bots: " + count);
}

maxix_print_bots()
{
    count = 0;
    self iPrintLn("^5[MAXIX]^7 Connected test bots:");
    if (isDefined(level.players))
    {
        foreach (player in level.players)
        {
            if (isDefined(player) && isDefined(player.name) && isDefined(player.pers) && isDefined(player.pers["isBot"]) && player.pers["isBot"])
            {
                count++;
                self iPrintLn("^7" + count + ". " + player.name);
            }
        }
    }
    self iPrintLn("^5[MAXIX]^7 Total bots: " + count);
}

maxix_print_loadout_debug_info()
{
    weapons = self GetWeaponsListAll();
    total = 0;
    if (isDefined(weapons)) total = weapons.size;
    self iPrintLn("^5[MAXIX]^7 Inventory weapon entries: " + total);
    self iPrintLn("^5[MAXIX]^7 Saved loadout: " + self.maxix_loadout_saved);
    if (isDefined(self.maxix_loadout_current)) self iPrintLn("^5[MAXIX]^7 Saved active weapon: " + self.maxix_loadout_current);
}

maxix_print_world_debug_info()
{
    marker_count = 0;
    if (isDefined(self.maxix_world_entities))
    {
        foreach (marker in self.maxix_world_entities) if (isDefined(marker)) marker_count++;
    }
    self iPrintLn("^5[MAXIX]^7 Markers tracked: " + marker_count);
    if (isDefined(self.maxix_entity_targets)) self iPrintLn("^5[MAXIX]^7 Map models in last scan: " + self.maxix_entity_targets.size);
    if (isDefined(self.maxix_vehicle_targets)) self iPrintLn("^5[MAXIX]^7 Active vehicles in last scan: " + self.maxix_vehicle_targets.size);
    self maxix_print_vehicle_spawner_count();
    self maxix_print_vehicle_node_count();
}


/* -------------------------- MENU THEMES ENGINE -------------------------- */

maxix_safe_restart_match(restart_cmd)
{
    if (!isDefined(restart_cmd) || restart_cmd == "")
        restart_cmd = "fast_restart";

    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            player = level.players[i];
            if (!isDefined(player)) continue;
            player.maxix_menu_open = false;
            player maxix_destroy_welcome_banner();
            player maxix_destroy_hud();
        }
    }

    if (isDefined(level.maxix_overflow_anchor))
    {
        level.maxix_overflow_anchor clearAllTextAfterHudElem();
        level.maxix_overflow_anchor destroyElem();
        level.maxix_overflow_anchor = undefined;
    }
    level.maxix_string_table = [];
    level.maxix_overflow_flushing = false;

    self iPrintLn("^5[MAXIX MATCH]^7 Clean HUD flush complete. Executing " + restart_cmd + "...");
    wait 0.10;
    executecommand(restart_cmd);
}

maxix_apply_menu_theme(theme_name, silent)
{
    if (!isDefined(silent)) silent = false;
    self.maxix_theme_rainbow_active = false;
    self.maxix_theme_rainbow_loop_active = false;
    self notify("maxix_rainbow_theme_stop");
    self.maxix_menu_theme = theme_name;

    if (theme_name == "crimson") color = (0.95, 0.12, 0.20);
    else if (theme_name == "cyan") color = (0.05, 0.78, 1.00);
    else if (theme_name == "green") color = (0.18, 0.95, 0.24);
    else if (theme_name == "purple") color = (0.62, 0.25, 0.98);
    else if (theme_name == "gold") color = (1.00, 0.72, 0.12);
    else if (theme_name == "ice") color = (0.84, 0.94, 1.00);
    else color = (1.00, 0.55, 0.08);

    if (isDefined(self.maxix_topline)) self.maxix_topline.color = color;
    if (isDefined(self.maxix_column_divider)) self.maxix_column_divider.color = color;
    if (isDefined(self.maxix_footer_line)) self.maxix_footer_line.color = color;
    if (isDefined(self.maxix_highlight)) self.maxix_highlight.color = color;
    if (isDefined(self.maxix_nav_title)) self.maxix_nav_title.color = color;
    if (isDefined(self.maxix_option_title)) self.maxix_option_title.color = color;
    if (!silent)
    {
        self maxix_save_persistent_prefs();
        self iPrintLn("^5[MAXIX THEME]^7 Theme permanently saved: " + theme_name);
    }
}

maxix_toggle_rainbow_theme(enabled, silent)
{
    if (!isDefined(silent)) silent = false;
    if (!isDefined(enabled)) enabled = !self.maxix_theme_rainbow_active;
    if (enabled)
    {
        self.maxix_theme_rainbow_active = true;
        if (!self.maxix_theme_rainbow_loop_active)
        {
            self.maxix_theme_rainbow_loop_active = true;
            self thread maxix_rainbow_theme_loop();
        }
        if (!silent)
        {
            self maxix_save_persistent_prefs();
            self iPrintLn("^5[MAXIX THEME]^7 Rainbow theme permanently saved.");
        }
    }
    else
    {
        self.maxix_theme_rainbow_active = false;
        self.maxix_theme_rainbow_loop_active = false;
        self notify("maxix_rainbow_theme_stop");
        self maxix_apply_menu_theme(self.maxix_menu_theme, true);
        if (!silent)
        {
            self maxix_save_persistent_prefs();
            self iPrintLn("^5[MAXIX THEME]^7 Rainbow theme disabled & saved.");
        }
    }
}

maxix_rainbow_theme_loop()
{
    self endon("disconnect");
    self endon("maxix_rainbow_theme_stop");
    level endon("game_ended");
    colors = [(1, 0.10, 0.12), (1, 0.45, 0.08), (1, 0.90, 0.12), (0.20, 0.95, 0.30), (0.10, 0.75, 1), (0.38, 0.35, 1), (0.85, 0.25, 1)];
    color_index = 0;
    for (;;)
    {
        if (!self.maxix_theme_rainbow_active)
        {
            self.maxix_theme_rainbow_loop_active = false;
            return;
        }
        color = colors[color_index];
        if (isDefined(self.maxix_topline)) self.maxix_topline.color = color;
        if (isDefined(self.maxix_column_divider)) self.maxix_column_divider.color = color;
        if (isDefined(self.maxix_footer_line)) self.maxix_footer_line.color = color;
        if (isDefined(self.maxix_highlight)) self.maxix_highlight.color = color;
        if (isDefined(self.maxix_nav_title)) self.maxix_nav_title.color = color;
        if (isDefined(self.maxix_option_title)) self.maxix_option_title.color = color;
        color_index++;
        if (color_index >= colors.size) color_index = 0;
        wait 0.12;
    }
}

/* ---------------------- COLORED CLASS NAMES ENGINE --------------------- */

maxix_flush_profile_storage()
{
    // Déclenche LiveStorage_StatsWriteNeeded(0) dans stats.cpp d'AlterWare sans modifier aucune stat
    ranked_sq = self GetRankedPlayerData("activeSquadMember");
    if (!isDefined(ranked_sq) || ranked_sq < 0 || ranked_sq > 9)
        ranked_sq = 0;

    executecommand("setPlayerDataInt activeSquadMember " + ranked_sq);
    executecommand("uploadStats");
}

maxix_unlock_all_class_slots()
{
    // Débloque les 6 slots de classes personnalisées (inUse = 2) sur tous les 10 soldats Ranked (schéma vérifié dans stats.cpp)
    for (sq = 0; sq < 10; sq++)
    {
        if (self GetRankedPlayerData("squadMembers", sq, "inUse") == 0)
        {
            self SetRankedPlayerData("squadMembers", sq, "inUse", 1);
            executecommand("setPlayerDataInt squadMembers " + sq + " inUse 1");
        }
        if (self GetRankedPlayerData("squadMembers", sq, "defaultSet") == 0)
        {
            self SetRankedPlayerData("squadMembers", sq, "defaultSet", 1);
            executecommand("setPlayerDataInt squadMembers " + sq + " defaultSet 1");
        }
        for (slot = 0; slot < 6; slot++)
        {
            if (self GetRankedPlayerData("squadMembers", sq, "loadouts", slot, "inUse") != 2)
            {
                self SetRankedPlayerData("squadMembers", sq, "loadouts", slot, "inUse", 2);
                executecommand("setPlayerDataInt squadMembers " + sq + " loadouts " + slot + " inUse 2");
            }
        }
    }

    self maxix_flush_profile_storage();
    self iPrintLn("^5[MAXIX CLASS]^7 All 6 custom class slots unlocked on all 10 squad members.");
}

maxix_apply_colored_class_names(mode)
{
    ranked_sq = self GetRankedPlayerData("activeSquadMember");
    if (!isDefined(ranked_sq) || ranked_sq < 0 || ranked_sq > 9) ranked_sq = 0;

    private_sq = self GetPrivatePlayerData("privateMatchActiveSquadMember");
    if (!isDefined(private_sq) || private_sq < 0 || private_sq > 5) private_sq = 0;

    color_codes = ["^1", "^2", "^3", "^5", "^6", "^4"];
    gold_red_codes = ["^3", "^1", "^3", "^1", "^3", "^1"];
    cyber_codes = ["^5", "^6", "^5", "^6", "^5", "^6"];
    prefix = "";
    if (mode == "red") prefix = "^1";
    else if (mode == "green") prefix = "^2";
    else if (mode == "yellow") prefix = "^3";
    else if (mode == "cyan") prefix = "^5";
    else if (mode == "purple") prefix = "^6";

    for (slot = 0; slot < 6; slot++)
    {
        // Noms garantis <= 14 caractères (safe pour buffer char[16] de mp/playerdata.def)
        if (mode == "rainbow") new_name = color_codes[slot] + "MaXix Ult " + (slot + 1);
        else if (mode == "gold_red") new_name = gold_red_codes[slot] + "MaXix Ult " + (slot + 1);
        else if (mode == "cyber") new_name = cyber_codes[slot] + "MaXix Ult " + (slot + 1);
        else if (mode == "default") new_name = "Loadout " + (slot + 1);
        else new_name = prefix + "MaXix Ult " + (slot + 1);

        // 1) Ranked / Squads : tous les 10 squadMembers (0..9)
        for (sq = 0; sq < 10; sq++)
        {
            self SetRankedPlayerData("squadMembers", sq, "loadouts", slot, "name", new_name);
        }

        // 2) Private Match (xblive_privatematch = 1) : tous les 6 privateMatchSquadMembers (0..5)
        for (psq = 0; psq < 6; psq++)
        {
            self setPrivatePlayerData("privateMatchSquadMembers", psq, "loadouts", slot, "name", new_name);
        }
        if (private_sq > 5)
        {
            self setPrivatePlayerData("privateMatchSquadMembers", private_sq, "loadouts", slot, "name", new_name);
        }
    }

    // 3) Synchronisation LUI immédiate (toutes les 10 classes y compris Equip. sup. 1..4) + persistance disque
    self.maxix_saved_class_mode = mode;
    SetDvar("maxix_class_mode", mode);
    next_seq = getDvarInt("maxix_class_seq") + 1;
    SetDvar("maxix_class_seq", next_seq);
    executecommand("set maxix_class_seq " + next_seq);

    self maxix_save_persistent_prefs();
    self maxix_flush_profile_storage();

    if (mode == "default")
        self iPrintLn("^5[MAXIX CLASS]^7 All 10 class names restored to default (Private + Ranked + LUI).");
    else
        self iPrintLn("^5[MAXIX CLASS]^7 All 10 classes colored (" + mode + ") including Equip. sup. 1..4! Press ESC -> Choose Class.");
}

/* ---------------------- AIMBOT / AIM ASSIST ENGINE --------------------- */

maxix_toggle_aimbot()
{
    if (!isDefined(self.maxix_aimbot_active)) self.maxix_aimbot_active = false;
    self.maxix_aimbot_active = !self.maxix_aimbot_active;

    if (self.maxix_aimbot_active)
    {
        self thread maxix_aimbot_loop();
        self thread maxix_aimbot_unfair_loop();
        self iPrintLn("^5[MAXIX AIM]^7 Aimbot enabled. Private match / host use only.");
    }
    else
    {
        self notify("maxix_aimbot_stop");
        self iPrintLn("^5[MAXIX AIM]^7 Aimbot disabled.");
    }
}

maxix_aimbot_loop()
{
    self endon("disconnect");
    self endon("maxix_aimbot_stop");
    level endon("game_ended");

    for (;;)
    {
        if (self.maxix_aimbot_active && self.maxix_aimbot_style != "unfair" && isAlive(self) && !self.maxix_menu_open)
        {
            should_aim = true;
            if (self.maxix_aimbot_activation == "ads" && !self adsButtonPressed()) should_aim = false;

            if (should_aim)
            {
                target = self maxix_find_best_aim_target();
                if (isDefined(target) && isDefined(target.origin))
                {
                    aim_point = self maxix_get_aim_point(target);
                    if (self.maxix_aimbot_style == "predictive")
                    {
                        target_velocity = target GetVelocity();
                        if (isDefined(target_velocity)) aim_point += target_velocity * 0.12;
                    }
                    eye_position = self getEye();
                    if (!isDefined(eye_position)) eye_position = self.origin + (0, 0, 56);
                    desired_angles = VectorToAngles(aim_point - eye_position);
                    current_angles = self GetPlayerAngles();
                    pitch_delta = AngleClamp180(desired_angles[0] - current_angles[0]);
                    yaw_delta = AngleClamp180(desired_angles[1] - current_angles[1]);
                    angle_error = abs(pitch_delta) + abs(yaw_delta);
                    smoothing = self.maxix_aimbot_smoothing;
                    if (self.maxix_aimbot_style == "snap" || self.maxix_aimbot_style == "rage") smoothing = 1.0;
                    else if (self.maxix_aimbot_style == "flick") smoothing = 0.72;
                    else if (self.maxix_aimbot_style == "dynamic")
                    {
                        smoothing = 0.16;
                        if (angle_error > 18) smoothing = 0.34;
                        if (angle_error > 45) smoothing = 0.58;
                    }
                    else if (self.maxix_aimbot_style == "tracking") smoothing = 0.24;
                    else if (self.maxix_aimbot_style == "predictive") smoothing = 0.38;
                    if (smoothing < 0.05) smoothing = 0.05;
                    if (smoothing > 1.0) smoothing = 1.0;
                    self.maxix_aimbot_locked_target = target;
                    new_angles = (current_angles[0] + (pitch_delta * smoothing), current_angles[1] + (yaw_delta * smoothing), desired_angles[2]);
                    self SetPlayerAngles(new_angles);
                }
                else
                {
                    self.maxix_aimbot_locked_target = undefined;
                }
            }
        }
        wait 0.05;
    }
}

maxix_aimbot_unfair_loop()
{
    self endon("disconnect");
    self endon("maxix_aimbot_stop");
    level endon("game_ended");

    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_aimbot_active || self.maxix_aimbot_style != "unfair" || !isAlive(self) || self.maxix_menu_open)
            continue;

        if (self.maxix_aimbot_activation == "ads" && !self adsButtonPressed())
            continue;

        target = self maxix_find_unfair_aim_target();
        if (!isDefined(target))
            continue;
        if (!isDefined(level.callbackPlayerDamage))
            continue;

        aim_point = self maxix_get_aim_point(target);
        hit_loc = "head";
        if (self.maxix_aimbot_target_mode == "chest") hit_loc = "torso_upper";
        else if (self.maxix_aimbot_target_mode == "body") hit_loc = "torso_lower";

        weapon_name = self GetCurrentWeapon();
        if (!isDefined(weapon_name) || weapon_name == "none")
            continue;
        dir = VectorNormalize(aim_point - self.origin);

        // The unfair/silent mode deliberately applies the shot result without moving the camera.
        target thread [[level.callbackPlayerDamage]](self, self, 9999, 0, "MOD_RIFLE_BULLET", weapon_name, aim_point, dir, hit_loc, 0);
        self.maxix_aimbot_locked_target = target;
    }
}

maxix_find_unfair_aim_target()
{
    if (!isDefined(level.players)) return undefined;

    best_target = undefined;
    best_score = 999999999;
    current_angles = self GetPlayerAngles();
    eye_position = self getEye();
    if (!isDefined(eye_position)) eye_position = self.origin + (0, 0, 56);

    foreach (target in level.players)
    {
        if (!isDefined(target) || target == self || !isPlayer(target) || !isAlive(target)) continue;
        if (!isDefined(target.origin)) continue;
        if ((isDefined(target.team) && target.team == "spectator") || (isDefined(target.sessionstate) && target.sessionstate == "spectator")) continue;
        if (isDefined(level.teamBased) && level.teamBased)
        {
            if (!isDefined(target.team) || !isDefined(self.team)) continue;
            if (target.team == self.team) continue;
        }

        target_is_bot = IsAI(target);
        if (self.maxix_aimbot_target_filter == "players" && target_is_bot) continue;
        if (self.maxix_aimbot_target_filter == "bots" && !target_is_bot) continue;

        aim_point = self maxix_get_aim_point(target);
        target_angles = VectorToAngles(aim_point - eye_position);
        yaw_delta = abs(AngleClamp180(target_angles[1] - current_angles[1]));
        pitch_delta = abs(AngleClamp180(target_angles[0] - current_angles[0]));
        range = Distance(self.origin, target.origin);

        if (self.maxix_aimbot_priority == "distance") score = range;
        else if (self.maxix_aimbot_priority == "weakest")
        {
            health_score = 100;
            if (isDefined(target.health)) health_score = target.health;
            score = health_score + (range * 0.0001);
        }
        else score = yaw_delta + pitch_delta;

        if (score < best_score)
        {
            best_score = score;
            best_target = target;
        }
    }
    return best_target;
}

maxix_get_aim_point(target)
{
    aim_point = target.origin + (0, 0, 40);
    if (self.maxix_aimbot_target_mode == "head")
    {
        tag_point = target getTagOrigin("j_head");
        if (isDefined(tag_point)) aim_point = tag_point;
        else aim_point = target.origin + (0, 0, 56);
    }
    else if (self.maxix_aimbot_target_mode == "chest")
    {
        tag_point = target getTagOrigin("j_spineupper");
        if (isDefined(tag_point)) aim_point = tag_point;
        else aim_point = target.origin + (0, 0, 42);
    }
    else
        aim_point = target.origin + (0, 0, 28);
    return aim_point;
}

maxix_find_best_aim_target()
{
    if (!isDefined(level.players)) return undefined;

    current_angles = self GetPlayerAngles();
    best_target = undefined;
    best_score = 999999999;
    eye_position = self getEye();
    if (!isDefined(eye_position)) eye_position = self.origin + (0, 0, 56);

    foreach (target in level.players)
    {
        if (!isDefined(target) || target == self || !isPlayer(target) || !isAlive(target)) continue;
        if (!isDefined(target.origin)) continue;
        if ((isDefined(target.team) && target.team == "spectator") || (isDefined(target.sessionstate) && target.sessionstate == "spectator")) continue;
        if (isDefined(level.teamBased) && level.teamBased)
        {
            if (!isDefined(target.team) || !isDefined(self.team)) continue;
            if (target.team == self.team) continue;
        }

        target_is_bot = IsAI(target);
        if (self.maxix_aimbot_target_filter == "players" && target_is_bot) continue;
        if (self.maxix_aimbot_target_filter == "bots" && !target_is_bot) continue;

        aim_point = self maxix_get_aim_point(target);
        target_eye = target getEye();
        if (!isDefined(target_eye)) target_eye = target.origin + (0, 0, 56);
        if (!SightTracePassed(eye_position, target_eye, false, self)) continue;

        target_angles = VectorToAngles(aim_point - eye_position);
        yaw_delta = abs(AngleClamp180(target_angles[1] - current_angles[1]));
        pitch_delta = abs(AngleClamp180(target_angles[0] - current_angles[0]));
        if (yaw_delta > self.maxix_aimbot_fov || pitch_delta > self.maxix_aimbot_fov) continue;

        range = Distance(self.origin, target.origin);
        if (self.maxix_aimbot_priority == "distance") score = range + ((yaw_delta + pitch_delta) * 0.01);
        else if (self.maxix_aimbot_priority == "weakest")
        {
            health_score = 100;
            if (isDefined(target.health)) health_score = target.health;
            score = health_score + ((yaw_delta + pitch_delta) * 0.05) + (range * 0.001);
        }
        else score = yaw_delta + pitch_delta + (range * 0.001);

        if (self.maxix_aimbot_style == "tracking" && isDefined(self.maxix_aimbot_locked_target) && target == self.maxix_aimbot_locked_target)
            score -= 100000;

        if (score < best_score)
        {
            best_score = score;
            best_target = target;
        }
    }
    return best_target;
}

maxix_set_aimbot_fov(value)
{
    if (!isDefined(value)) return;
    if (value < 5) value = 5;
    if (value > 180) value = 180;
    self.maxix_aimbot_fov = value;
    self iPrintLn("^5[MAXIX AIM]^7 Target FOV set to " + value + " degrees.");
}

maxix_toggle_aimassist()
{
    self.maxix_aimassist_enabled = !self.maxix_aimassist_enabled;
    value = 0;
    if (self.maxix_aimassist_enabled) value = 1;
    executecommand("set aimassist_enabled " + value);
    self iPrintLn("^5[MAXIX AIM]^7 AlterWare controller aim assist: " + value);
}

maxix_restore_aim_settings()
{
    self.maxix_aimbot_active = false;
    self notify("maxix_aimbot_stop");
    self.maxix_aimbot_ads_only = true;
    self.maxix_aimbot_target_mode = "head";
    self.maxix_aimbot_fov = 30;
    self.maxix_aimbot_style = "legit";
    self.maxix_aimbot_target_filter = "all";
    self.maxix_aimbot_priority = "crosshair";
    self.maxix_aimbot_activation = "ads";
    self.maxix_aimbot_smoothing = 0.14;

    if (isDefined(self.maxix_original_aimassist_enabled))
    {
        self.maxix_aimassist_enabled = self.maxix_original_aimassist_enabled;
        executecommand("set aimassist_enabled " + self.maxix_original_aimassist_enabled);
    }
    self iPrintLn("^5[MAXIX AIM]^7 Aimbot stopped; controller aim assist restored to captured value.");
}

/* --------------------- PROFILE / PROGRESSION ENGINE ------------------- */

maxix_restore_session_rank_on_spawn()
{
    saved_rank = getDvarInt("maxix_custom_rank");
    saved_prestige = getDvarInt("maxix_custom_prestige");

    if (isDefined(self.maxix_visual_rank_value))
        target_rank = self.maxix_visual_rank_value;
    else if (saved_rank > 0)
        target_rank = saved_rank;
    else
        target_rank = undefined;

    if (isDefined(self.maxix_visual_prestige_value))
        target_prestige = self.maxix_visual_prestige_value;
    else if (saved_prestige > 0)
        target_prestige = saved_prestige;
    else
        target_prestige = undefined;

    if (!isDefined(target_rank) && !isDefined(target_prestige))
        return;

    if (!isDefined(self.pers)) self.pers = [];

    if (isDefined(target_rank))
    {
        engine_rank = target_rank;
        if (engine_rank < 1) engine_rank = 1;
        if (engine_rank > 60) engine_rank = 60;
        rank_id = engine_rank - 1;
        rank_xp = self maxix_get_xp_for_rank_id(rank_id);
        self.pers["rankxp"] = rank_xp;
        self.pers["rank"] = rank_id;
    }
    else
    {
        rank_id = 0;
        if (isDefined(self.pers["rank"])) rank_id = self.pers["rank"];
        if (rank_id < 0) rank_id = 0;
        if (rank_id > 59) rank_id = 59;
    }

    if (isDefined(target_prestige))
    {
        prestige_engine = target_prestige;
        if (prestige_engine < 0) prestige_engine = 0;
        if (prestige_engine > 10) prestige_engine = 10;
        self.pers["prestige"] = prestige_engine;
    }
    else
    {
        prestige_engine = self GetRankedPlayerDataReservedInt("prestigeLevel");
        if (!isDefined(prestige_engine) || prestige_engine < 0) prestige_engine = 0;
        if (prestige_engine > 10) prestige_engine = 10;
        self.pers["prestige"] = prestige_engine;
    }

    self SetRank(rank_id, prestige_engine);
}

maxix_apply_unlock_all_profile()
{
    // unlockstats is a client-side AlterWare command and writes this local player's profile.
    // Do not gate it on server-host status: non-host clients can edit their own local profile.
    // Registered by AlterWare's IW6 stats component. It writes the actual profile,
    // unlocking MP squad members, loadouts, challenge rewards, weapons, reticles,
    // killstreaks, challenge tiers, past title backgrounds and prestige 10.
    executecommand("unlockstats");

    self iPrintLn("^5[MAXIX PROFILE]^7 AlterWare unlockstats command sent.");
    self iPrintLn("^3[MAXIX PROFILE]^7 Profile save is processed by AlterWare; reopen the profile to verify.");
}

maxix_set_profile_prestige(value)
{
    if (!isDefined(value)) return;
    if (value < 0) value = 0;
    if (value > 9999) value = 9999;

    requested_value = value;
    engine_value = requested_value;
    if (engine_value > 10) engine_value = 10;

    self.maxix_visual_prestige_value = requested_value;
    self SetRankedPlayerDataReservedInt("prestigeLevel", engine_value);
    executecommand("setReservedPlayerDataInt prestigeLevel " + engine_value);

    SetDvar("maxix_custom_prestige", requested_value);
    self maxix_save_persistent_prefs();

    if (!isDefined(self.pers)) self.pers = [];
    self.pers["prestige"] = engine_value;
    actual_rank_id = 0;
    if (isDefined(self.pers["rank"])) actual_rank_id = self.pers["rank"];
    if (actual_rank_id < 0) actual_rank_id = 0;
    if (actual_rank_id > 59) actual_rank_id = 59;
    self SetRank(actual_rank_id, engine_value);
    self maxix_flush_profile_storage();

    if (requested_value > 10)
        self iPrintLn("^5[MAXIX PROFILE]^7 Engine prestige set to 10 (max badge); MAXIX custom prestige saved as " + requested_value + ".");
    else
        self iPrintLn("^5[MAXIX PROFILE]^7 Prestige set & saved to " + engine_value + ".");
}

maxix_get_engine_max_rank_id()
{
    if (isDefined(level.maxRank)) return int(level.maxRank);
    return 59;
}

maxix_get_engine_max_xp()
{
    max_id = self maxix_get_engine_max_rank_id();
    if (isDefined(level.rankTable) && isDefined(level.rankTable[max_id]) && isDefined(level.rankTable[max_id][7]))
    {
        max_xp = int(level.rankTable[max_id][7]);
        if (max_xp > 0) return max_xp;
    }

    // _rank::getRankInfoMaxXP lit lui aussi level.rankTable ; ne l'appeler que si la table existe.
    if (isDefined(level.rankTable))
    {
        max_xp = maps\mp\gametypes\_rank::getRankInfoMaxXP(max_id);
        if (isDefined(max_xp) && max_xp > 0) return int(max_xp);
    }
    return 1100000;
}

maxix_get_xp_for_rank_id(rank_id)
{
    max_id = self maxix_get_engine_max_rank_id();
    if (!isDefined(rank_id) || rank_id < 0) rank_id = 0;
    if (rank_id >= max_id) return self maxix_get_engine_max_xp();

    if (isDefined(level.rankTable) && isDefined(level.rankTable[rank_id]) && isDefined(level.rankTable[rank_id][2]))
        return int(level.rankTable[rank_id][2]);

    if (isDefined(level.rankTable))
    {
        min_xp = maps\mp\gametypes\_rank::getRankInfoMinXP(rank_id);
        if (isDefined(min_xp)) return int(min_xp);
    }

    if (max_id <= 0) return 0;
    return int((self maxix_get_engine_max_xp() * rank_id) / max_id);
}

maxix_set_profile_rank(rank_value)
{
    if (!isDefined(rank_value)) return;
    if (rank_value < 1) rank_value = 1;
    if (rank_value > 9999) rank_value = 9999;

    requested_rank = rank_value;
    engine_rank = requested_rank;
    if (engine_rank > 60) engine_rank = 60;
    rank_id = engine_rank - 1;
    if (rank_id < 0) rank_id = 0;
    if (rank_id > 59) rank_id = 59;

    rank_xp = self maxix_get_xp_for_rank_id(rank_id);
    self.maxix_visual_rank_value = requested_rank;

    // Persiste le rang personnalisé pour le module LUI (affiche 999 au lieu de 60) + survit aux relances
    if (requested_rank > 60)
        SetDvar("maxix_custom_rank", requested_rank);
    else
        SetDvar("maxix_custom_rank", 0);
    self maxix_save_persistent_prefs();

    self maxix_set_profile_xp(rank_xp);

    if (!isDefined(self.pers)) self.pers = [];
    self.pers["rank"] = rank_id;
    self.pers["rankxp"] = rank_xp;
    prestige_engine = self GetRankedPlayerDataReservedInt("prestigeLevel");
    if (!isDefined(prestige_engine)) prestige_engine = 0;
    if (prestige_engine > 10) prestige_engine = 10;
    self SetRank(rank_id, prestige_engine);

    if (requested_rank > 60)
        self iPrintLn("^5[MAXIX PROFILE]^7 Custom Rank ^3" + requested_rank + "^7 active & saved! (Engine base 60 + LUI display override -> " + requested_rank + ")");
    else
        self iPrintLn("^5[MAXIX PROFILE]^7 Rank set & saved to " + engine_rank + " (rank_id " + rank_id + "). XP: " + rank_xp + ".");
}

maxix_set_profile_xp(value)
{
    if (!isDefined(value)) return;
    if (!isDefined(self.maxix_profile_xp_original))
        self.maxix_profile_xp_original = self GetRankedPlayerData("experience");

    if (value < 0) value = 0;
    max_xp = self maxix_get_engine_max_xp();
    if (value > max_xp) value = max_xp;

    if (!isDefined(self.pers)) self.pers = [];
    squad_index = self GetRankedPlayerData("activeSquadMember");
    if (!isDefined(squad_index) || squad_index < 0 || squad_index > 9)
    {
        if (isDefined(self.pers["activeSquadMember"])) squad_index = self.pers["activeSquadMember"];
        else squad_index = 0;
    }

    self SetRankedPlayerData("experience", value);
    self SetRankedPlayerData("squadMembers", squad_index, "squadMemXP", value);

    // Persistance AlterWare garantie même en match privé (stats.cpp -> LiveStorage_StatsWriteNeeded)
    executecommand("setPlayerDataInt experience " + value);
    executecommand("setPlayerDataInt squadMembers " + squad_index + " squadMemXP " + value);
    executecommand("uploadStats");

    max_rank_id = self maxix_get_engine_max_rank_id();
    rank_id = 0;
    if (isDefined(level.rankTable))
    {
        rank_id = maps\mp\gametypes\_rank::getRankForXp(value);
        if (!isDefined(rank_id)) rank_id = int((value * max_rank_id) / max_xp);
    }
    else
        rank_id = int((value * max_rank_id) / max_xp);

    if (rank_id < 0) rank_id = 0;
    if (rank_id > max_rank_id) rank_id = max_rank_id;
    if (rank_id > 59) rank_id = 59;
    self.pers["rankxp"] = value;
    self.pers["rank"] = rank_id;

    prestige_value = self GetRankedPlayerDataReservedInt("prestigeLevel");
    if (!isDefined(prestige_value)) prestige_value = 0;
    if (prestige_value > 10) prestige_value = 10;
    self SetRankedPlayerDataReservedInt("prestigeLevel", prestige_value);
    self SetRank(rank_id, prestige_value);

    self iPrintLn("^5[MAXIX PROFILE]^7 Multiplayer XP set to " + value + " / " + max_xp + " | Rank ID " + rank_id + ".");
}

maxix_add_profile_xp(amount)
{
    if (!isDefined(amount)) return;
    current_xp = self GetRankedPlayerData("experience");
    self maxix_set_profile_xp(current_xp + amount);
}

maxix_write_profile_stat(stat_name, value)
{
    if (!isDefined(stat_name) || !isDefined(value)) return;
    self SetRankedPlayerData(stat_name, value);
    executecommand("setPlayerDataInt " + stat_name + " " + value);
    executecommand("uploadStats");
    self iPrintLn("^5[MAXIX PROFILE]^7 " + stat_name + " -> " + value);
}

maxix_write_best_weapon_stat(stat_name, value)
{
    if (!isDefined(stat_name) || !isDefined(value)) return;
    self SetRankedPlayerData("bestWeapon", stat_name, value);
    executecommand("setPlayerDataInt bestWeapon " + stat_name + " " + value);
    executecommand("uploadStats");
    self iPrintLn("^5[MAXIX PROFILE]^7 bestWeapon / " + stat_name + " -> " + value);
}

maxix_write_weapon_xp(weapon_name, value)
{
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX PROFILE]^7 Equip a valid weapon first.");
        return false;
    }
    if (!isDefined(value)) return false;
    if (value < 0) value = 0;

    self SetRankedPlayerData("weaponXP", weapon_name, value);
    executecommand("setPlayerDataInt weaponXP " + weapon_name + " " + value);
    executecommand("uploadStats");
    self iPrintLn("^5[MAXIX PROFILE]^7 Weapon XP updated: " + weapon_name + " -> " + value);
    return true;
}

maxix_write_current_weapon_xp(value)
{
    weapon_name = self GetCurrentWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX PROFILE]^7 No current weapon.");
        return;
    }
    self maxix_write_weapon_xp(weapon_name, value);
}

maxix_adjust_current_weapon_xp(amount, use_max)
{
    weapon_name = self GetCurrentWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX PROFILE]^7 Equip a weapon before editing its weapon XP.");
        return;
    }

    current_xp = self GetRankedPlayerData("weaponXP", weapon_name);
    max_xp = maps\mp\gametypes\_rank::getWeaponMaxRankXP(weapon_name);
    if (!isDefined(max_xp) || max_xp < 1) max_xp = 100000;

    if (use_max)
        new_xp = max_xp;
    else
        new_xp = current_xp + amount;

    if (new_xp < 0) new_xp = 0;
    if (new_xp > max_xp) new_xp = max_xp;
    self maxix_write_weapon_xp(weapon_name, new_xp);
}

maxix_print_current_weapon_xp()
{
    weapon_name = self GetCurrentWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX PROFILE]^7 No current weapon.");
        return;
    }

    current_xp = self GetRankedPlayerData("weaponXP", weapon_name);
    current_rank = maps\mp\gametypes\_rank::getWeaponRankForXp(current_xp, weapon_name);
    max_xp = maps\mp\gametypes\_rank::getWeaponMaxRankXP(weapon_name);
    self iPrintLn("^5[MAXIX WEAPON XP]^7 " + weapon_name + " | XP " + current_xp + " / " + max_xp + " | Rank " + current_rank);
}

maxix_print_profile_report()
{
    xp_value = self GetRankedPlayerData("experience");
    prestige_value = self GetRankedPlayerDataReservedInt("prestigeLevel");
    unlock_points = self GetRankedPlayerData("unlockPoints");
    best_kills = self GetRankedPlayerData("bestKills");
    most_xp = self GetRankedPlayerData("mostXp");
    most_deaths = self GetRankedPlayerData("mostDeaths");

    self iPrintLn("^5[MAXIX PROFILE]^7 -------- PROFILE REPORT --------");
    rank_value = "UNKNOWN";
    if (isDefined(self.pers) && isDefined(self.pers["rank"])) rank_value = self.pers["rank"] + 1;
    display_prestige = prestige_value;
    if (isDefined(self.maxix_visual_prestige_value)) display_prestige = self.maxix_visual_prestige_value;
    display_rank = rank_value;
    if (isDefined(self.maxix_visual_rank_value)) display_rank = self.maxix_visual_rank_value;
    self iPrintLn("^5[MAXIX PROFILE]^7 Display Prestige: " + display_prestige + " | Engine Prestige: " + prestige_value);
    self iPrintLn("^5[MAXIX PROFILE]^7 Display Rank: " + display_rank + " | Engine Rank: " + rank_value);
    self iPrintLn("^5[MAXIX PROFILE]^7 XP: " + xp_value + " / " + self maxix_get_engine_max_xp());
    self iPrintLn("^5[MAXIX PROFILE]^7 Unlock Points: " + unlock_points);
    self iPrintLn("^5[MAXIX PROFILE]^7 Best Kills: " + best_kills + " | Most XP: " + most_xp + " | Most Deaths: " + most_deaths);
    self maxix_print_current_weapon_xp();
}

maxix_capture_profile_snapshot()
{
    snapshot = spawnstruct();
    snapshot.experience = self GetRankedPlayerData("experience");
    snapshot.prestige = self GetRankedPlayerDataReservedInt("prestigeLevel");
    snapshot.unlockPoints = self GetRankedPlayerData("unlockPoints");
    snapshot.bestKills = self GetRankedPlayerData("bestKills");
    snapshot.mostXp = self GetRankedPlayerData("mostXp");
    snapshot.mostDeaths = self GetRankedPlayerData("mostDeaths");
    snapshot.bestWeaponKills = self GetRankedPlayerData("bestWeapon", "kills");
    snapshot.bestWeaponHeadShots = self GetRankedPlayerData("bestWeapon", "headShots");
    snapshot.bestWeaponHits = self GetRankedPlayerData("bestWeapon", "hits");
    snapshot.bestWeaponDeaths = self GetRankedPlayerData("bestWeapon", "deaths");

    snapshot.weaponName = self GetCurrentWeapon();
    snapshot.weaponXP = 0;
    if (isDefined(snapshot.weaponName) && snapshot.weaponName != "none")
        snapshot.weaponXP = self GetRankedPlayerData("weaponXP", snapshot.weaponName);

    self.maxix_profile_snapshot = snapshot;
    self.maxix_profile_snapshot_saved = true;
    self.maxix_profile_xp_original = snapshot.experience;
    self iPrintLn("^5[MAXIX PROFILE]^7 Session profile snapshot captured. It is held in memory until disconnect.");
}

maxix_restore_profile_snapshot()
{
    if (!self.maxix_profile_snapshot_saved || !isDefined(self.maxix_profile_snapshot))
    {
        self iPrintLn("^3[MAXIX PROFILE]^7 No profile snapshot. Capture one first.");
        return;
    }

    snapshot = self.maxix_profile_snapshot;
    self.maxix_visual_rank_value = undefined;
    self.maxix_visual_prestige_value = undefined;
    SetDvar("maxix_custom_rank", 0);
    executecommand("seta maxix_custom_rank 0");
    SetDvar("maxix_custom_prestige", 0);
    executecommand("seta maxix_custom_prestige 0");
    self maxix_set_profile_xp(snapshot.experience);
    self maxix_set_profile_prestige(snapshot.prestige);
    self maxix_write_profile_stat("unlockPoints", snapshot.unlockPoints);
    self maxix_write_profile_stat("bestKills", snapshot.bestKills);
    self maxix_write_profile_stat("mostXp", snapshot.mostXp);
    self maxix_write_profile_stat("mostDeaths", snapshot.mostDeaths);
    self maxix_write_best_weapon_stat("kills", snapshot.bestWeaponKills);
    self maxix_write_best_weapon_stat("headShots", snapshot.bestWeaponHeadShots);
    self maxix_write_best_weapon_stat("hits", snapshot.bestWeaponHits);
    self maxix_write_best_weapon_stat("deaths", snapshot.bestWeaponDeaths);

    if (isDefined(snapshot.weaponName) && snapshot.weaponName != "none")
        self maxix_write_weapon_xp(snapshot.weaponName, snapshot.weaponXP);

    self iPrintLn("^5[MAXIX PROFILE]^7 Snapshot restore submitted to AlterWare profile storage.");
}


/* ===================== MAXIX BETA EXPANSION ENGINE ===================== */

/* ------------------------ SELF: FUN & POWERS --------------------------- */

maxix_activate_super_soldier()
{
    if (!isDefined(self.maxix_godmode_active) || !self.maxix_godmode_active)
        self maxix_toggle_godmode();
    if (!isDefined(self.maxix_infinite_ammo_active) || !self.maxix_infinite_ammo_active)
        self maxix_toggle_infinite_ammo();
    self maxix_give_all_specialist_perks();
    self maxix_set_speed_scale(1.35);
    self maxix_set_tracked_dvar("jump_enableFallDamage", 0);
    self iPrintLn("^5[MAXIX POWERS]^7 SUPER SOLDIER MODE ACTIVE (God + Inf Ammo + Perks + Speed x1.35 + No Fall)!");
}

maxix_toggle_invisibility()
{
    if (!isDefined(self.maxix_invisible_active)) self.maxix_invisible_active = false;
    self.maxix_invisible_active = !self.maxix_invisible_active;

    if (self.maxix_invisible_active)
    {
        self Hide();
        self iPrintLn("^5[MAXIX POWERS]^7 Invisibility ON (hidden from players & bots).");
    }
    else
    {
        self Show();
        self iPrintLn("^5[MAXIX POWERS]^7 Invisibility OFF (visible again).");
    }
}

maxix_toggle_notarget()
{
    if (!isDefined(self.maxix_notarget_active)) self.maxix_notarget_active = false;
    self.maxix_notarget_active = !self.maxix_notarget_active;
    self.ignoreme = self.maxix_notarget_active;

    if (self.maxix_notarget_active)
        self iPrintLn("^5[MAXIX POWERS]^7 No Target ON (bots ignore you).");
    else
        self iPrintLn("^5[MAXIX POWERS]^7 No Target OFF.");
}

maxix_toggle_jetpack()
{
    if (!isDefined(self.maxix_jetpack_active)) self.maxix_jetpack_active = false;
    if (self.maxix_jetpack_active)
    {
        self.maxix_jetpack_active = false;
        self notify("maxix_stop_jetpack");
        self iPrintLn("^5[MAXIX POWERS]^7 Exo Jetpack disabled.");
        return;
    }

    self.maxix_jetpack_active = true;
    self maxix_set_tracked_dvar("jump_enableFallDamage", 0);
    self thread maxix_jetpack_loop();
    self iPrintLn("^5[MAXIX POWERS]^7 Exo Jetpack enabled! Hold JUMP in mid-air to fly.");
}

maxix_jetpack_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_jetpack");
    level endon("game_ended");

    for (;;)
    {
        if (self.maxix_jetpack_active && isAlive(self) && !self.maxix_menu_open)
        {
            if (self JumpButtonPressed() && !self IsOnGround())
            {
                vel = self GetVelocity();
                if (!isDefined(vel)) vel = (0, 0, 0);
                z_vel = vel[2] + 65;
                if (z_vel > 360) z_vel = 360;
                self SetVelocity((vel[0], vel[1], z_vel));
            }
        }
        wait 0.05;
    }
}

maxix_toggle_multijump()
{
    if (!isDefined(self.maxix_multijump_active)) self.maxix_multijump_active = false;
    if (self.maxix_multijump_active)
    {
        self.maxix_multijump_active = false;
        self notify("maxix_stop_multijump");
        self iPrintLn("^5[MAXIX POWERS]^7 Multi-Jump disabled.");
        return;
    }

    self.maxix_multijump_active = true;
    self maxix_set_tracked_dvar("jump_enableFallDamage", 0);
    self thread maxix_multijump_loop();
    self iPrintLn("^5[MAXIX POWERS]^7 Multi-Jump enabled! Tap JUMP in mid-air for extra jumps.");
}

maxix_multijump_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_multijump");
    level endon("game_ended");

    was_pressed = false;
    for (;;)
    {
        if (self.maxix_multijump_active && isAlive(self) && !self.maxix_menu_open)
        {
            pressed = self JumpButtonPressed();
            if (pressed && !was_pressed && !self IsOnGround())
            {
                vel = self GetVelocity();
                if (!isDefined(vel)) vel = (0, 0, 0);
                self SetVelocity((vel[0], vel[1], 310));
            }
            was_pressed = pressed;
        }
        else
        {
            was_pressed = false;
        }
        wait 0.05;
    }
}

maxix_spawn_player_clone()
{
    if (!isAlive(self))
    {
        self iPrintLn("^3[MAXIX POWERS]^7 You must be alive to spawn a clone.");
        return;
    }
    self ClonePlayer(999);
    self iPrintLn("^5[MAXIX POWERS]^7 Decoy player clone spawned!");
}

maxix_give_all_specialist_perks()
{
    perks = [
        "specialty_fastreload",
        "specialty_quickdraw",
        "specialty_lightweight",
        "specialty_marathon",
        "specialty_scavenger",
        "specialty_stalker",
        "specialty_fastsprintrecovery",
        "specialty_quickswap",
        "specialty_regenfaster",
        "specialty_blindeye",
        "specialty_gpsjammer",
        "specialty_coldblooded",
        "specialty_incog",
        "specialty_deadeye",
        "specialty_sharp_focus",
        "specialty_falldamage"
    ];

    for (i = 0; i < perks.size; i++)
    {
        p = perks[i];
        self givePerk(p, false);
        self.maxix_perk_flags[p] = true;
    }
    self iPrintLn("^5[MAXIX POWERS]^7 All 16 core Specialist perks granted!");
}

maxix_instant_respawn()
{
    if (isAlive(self))
    {
        self maxix_close_menu();
        self suicide();
    }
}

maxix_restore_self_powers()
{
    if (isDefined(self.maxix_invisible_active) && self.maxix_invisible_active)
    {
        self Show();
        self.maxix_invisible_active = false;
    }
    if (isDefined(self.maxix_notarget_active) && self.maxix_notarget_active)
    {
        self.ignoreme = false;
        self.maxix_notarget_active = false;
    }
    if (isDefined(self.maxix_jetpack_active) && self.maxix_jetpack_active)
    {
        self.maxix_jetpack_active = false;
        self notify("maxix_stop_jetpack");
    }
    if (isDefined(self.maxix_multijump_active) && self.maxix_multijump_active)
    {
        self.maxix_multijump_active = false;
        self notify("maxix_stop_multijump");
    }
    if (isDefined(self.maxix_moon_mode_active) && self.maxix_moon_mode_active)
    {
        self maxix_toggle_moon_mode();
    }
    self iPrintLn("^5[MAXIX POWERS]^7 Self powers restored.");
}

/* --------------------- WEAPONS: SPECIAL WEAPON MODS -------------------- */

maxix_toggle_explosive_bullets()
{
    if (!isDefined(self.maxix_explosive_bullets_active)) self.maxix_explosive_bullets_active = false;
    if (self.maxix_explosive_bullets_active)
    {
        self.maxix_explosive_bullets_active = false;
        self notify("maxix_stop_explosive_bullets");
        self iPrintLn("^5[MAXIX WEAPON]^7 Explosive Bullets disabled.");
        return;
    }

    self.maxix_explosive_bullets_active = true;
    self thread maxix_explosive_bullets_loop();
    self iPrintLn("^5[MAXIX WEAPON]^7 Explosive Bullets enabled! Every shot explodes on impact.");
}

maxix_explosive_bullets_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_explosive_bullets");
    level endon("game_ended");

    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_explosive_bullets_active || !isAlive(self) || self.maxix_menu_open)
            continue;

        start_pos = self getEye();
        if (!isDefined(start_pos)) start_pos = self.origin + (0, 0, 56);
        end_pos = start_pos + (AnglesToForward(self GetPlayerAngles()) * 8000);
        trace = BulletTrace(start_pos, end_pos, true, self);
        if (isDefined(trace) && isDefined(trace["position"]))
        {
            impact = trace["position"];
            if (isDefined(level.maxix_fx_impact))
                PlayFX(level.maxix_fx_impact, impact);
            RadiusDamage(impact, 160, 250, 45, self, "MOD_EXPLOSIVE");
        }
    }
}

maxix_toggle_teleport_gun()
{
    if (!isDefined(self.maxix_teleport_gun_active)) self.maxix_teleport_gun_active = false;
    if (self.maxix_teleport_gun_active)
    {
        self.maxix_teleport_gun_active = false;
        self notify("maxix_stop_teleport_gun");
        self iPrintLn("^5[MAXIX WEAPON]^7 Teleport Gun disabled.");
        return;
    }

    self.maxix_teleport_gun_active = true;
    self thread maxix_teleport_gun_loop();
    self iPrintLn("^5[MAXIX WEAPON]^7 Teleport Gun enabled! Shoot anywhere to teleport there.");
}

maxix_teleport_gun_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_teleport_gun");
    level endon("game_ended");

    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_teleport_gun_active || !isAlive(self) || self.maxix_menu_open)
            continue;

        start_pos = self getEye();
        if (!isDefined(start_pos)) start_pos = self.origin + (0, 0, 56);
        forward = AnglesToForward(self GetPlayerAngles());
        end_pos = start_pos + (forward * 8000);
        trace = BulletTrace(start_pos, end_pos, false, self);
        if (isDefined(trace) && isDefined(trace["position"]))
        {
            dest = trace["position"] - (forward * 28) + (0, 0, 12);
            self SetOrigin(dest);
            self SetVelocity((0, 0, 0));
        }
    }
}

maxix_toggle_bottomless_clip()
{
    if (!isDefined(self.maxix_bottomless_clip_active)) self.maxix_bottomless_clip_active = false;
    if (self.maxix_bottomless_clip_active)
    {
        self.maxix_bottomless_clip_active = false;
        self notify("maxix_stop_bottomless_clip");
        self iPrintLn("^5[MAXIX WEAPON]^7 Bottomless Clip disabled.");
        return;
    }

    self.maxix_bottomless_clip_active = true;
    self thread maxix_bottomless_clip_loop();
    self iPrintLn("^5[MAXIX WEAPON]^7 Bottomless Clip (Zero Reload) enabled!");
}

maxix_bottomless_clip_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_bottomless_clip");
    level endon("game_ended");

    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_bottomless_clip_active || !isAlive(self))
            continue;

        weapon_name = self GetCurrentWeapon();
        if (!isDefined(weapon_name) || weapon_name == "none")
            continue;

        clip_max = WeaponClipSize(weapon_name);
        if (isDefined(clip_max) && clip_max > 0)
        {
            if (isSubStr(weapon_name, "akimbo"))
            {
                self SetWeaponAmmoClip(weapon_name, clip_max, "left");
                self SetWeaponAmmoClip(weapon_name, clip_max, "right");
            }
            else
            {
                self SetWeaponAmmoClip(weapon_name, clip_max);
            }
        }
    }
}

maxix_drop_current_weapon()
{
    weapon_name = self GetCurrentWeapon();
    if (!isDefined(weapon_name) || weapon_name == "none")
    {
        self iPrintLn("^3[MAXIX WEAPON]^7 No weapon equipped to drop.");
        return;
    }
    self DropItem(weapon_name);
    self iPrintLn("^5[MAXIX WEAPON]^7 Dropped: " + weapon_name);
}

maxix_give_special_weapon(weapon_name, display_label)
{
    if (!isDefined(weapon_name) || weapon_name == "") return;
    self GiveWeapon(weapon_name);
    self GiveMaxAmmo(weapon_name);
    self SwitchToWeapon(weapon_name);
    self iPrintLn("^5[MAXIX WEAPON]^7 Equipped special weapon: " + display_label + " (" + weapon_name + ").");
}

maxix_disable_all_weapon_mods()
{
    if (isDefined(self.maxix_explosive_bullets_active) && self.maxix_explosive_bullets_active)
    {
        self.maxix_explosive_bullets_active = false;
        self notify("maxix_stop_explosive_bullets");
    }
    if (isDefined(self.maxix_teleport_gun_active) && self.maxix_teleport_gun_active)
    {
        self.maxix_teleport_gun_active = false;
        self notify("maxix_stop_teleport_gun");
    }
    if (isDefined(self.maxix_bottomless_clip_active) && self.maxix_bottomless_clip_active)
    {
        self.maxix_bottomless_clip_active = false;
        self notify("maxix_stop_bottomless_clip");
    }
    if (isDefined(self.maxix_norecoil_active) && self.maxix_norecoil_active)
        self maxix_toggle_norecoil();
    if (isDefined(self.maxix_rocket_gun_active) && self.maxix_rocket_gun_active)
        self maxix_toggle_rocket_gun();
    if (isDefined(self.maxix_grenade_gun_active) && self.maxix_grenade_gun_active)
        self maxix_toggle_grenade_gun();
    self iPrintLn("^5[MAXIX WEAPON]^7 All special weapon mods disabled.");
}

/* ------------------ COMBAT: ORACLE ESP / WALLHACK & CHEATS ------------- */

maxix_is_enemy_player(target)
{
    if (!isDefined(target) || target == self || !isPlayer(target)) return false;
    if ((isDefined(target.team) && target.team == "spectator") || (isDefined(target.sessionstate) && target.sessionstate == "spectator")) return false;
    if (isDefined(level.teamBased) && level.teamBased)
    {
        if (!isDefined(target.team) || !isDefined(self.team)) return false;
        return (target.team != self.team);
    }
    return true;
}

maxix_clear_oracle_esp()
{
    if (isDefined(level.players))
    {
        foreach (target in level.players)
        {
            if (isDefined(target) && target != self)
            {
                target HudOutlineDisableForClient(self);
            }
        }
    }
}

maxix_toggle_oracle_esp(mode)
{
    if (!isDefined(self.maxix_esp_mode)) self.maxix_esp_mode = "off";
    if (self.maxix_esp_mode == mode)
    {
        self.maxix_esp_mode = "off";
        self notify("maxix_stop_esp");
        self maxix_clear_oracle_esp();
        self iPrintLn("^5[MAXIX ESP]^7 Oracle Wallhack ESP disabled.");
        return;
    }

    self.maxix_esp_mode = mode;
    self notify("maxix_stop_esp");
    self maxix_clear_oracle_esp();
    self thread maxix_oracle_esp_loop();
    if (mode == "enemies")
        self iPrintLn("^5[MAXIX ESP]^7 Oracle Wallhack ESP ON (Enemies highlighted through walls).");
    else
        self iPrintLn("^5[MAXIX ESP]^7 Oracle Wallhack ESP ON (Enemies + Allies green through walls).");
}

maxix_cycle_esp_color()
{
    // IW6 _outline.gsc color indices: 1=red, 3=cyan, 4=orange, 5=yellow, 0=white
    if (!isDefined(self.maxix_esp_color)) self.maxix_esp_color = 1;
    if (self.maxix_esp_color == 1) { self.maxix_esp_color = 3; cname = "Cyan"; }
    else if (self.maxix_esp_color == 3) { self.maxix_esp_color = 4; cname = "Orange"; }
    else if (self.maxix_esp_color == 4) { self.maxix_esp_color = 5; cname = "Yellow"; }
    else if (self.maxix_esp_color == 5) { self.maxix_esp_color = 0; cname = "White"; }
    else { self.maxix_esp_color = 1; cname = "Red"; }
    self iPrintLn("^5[MAXIX ESP]^7 Enemy ESP outline color: " + cname);
}

maxix_oracle_esp_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_esp");
    level endon("game_ended");

    for (;;)
    {
        if (self.maxix_esp_mode == "off")
            return;

        enemy_color = 1;
        if (isDefined(self.maxix_esp_color)) enemy_color = self.maxix_esp_color;

        if (isDefined(level.players))
        {
            foreach (target in level.players)
            {
                if (!isDefined(target) || target == self) continue;
                if (!isAlive(target) || (isDefined(target.team) && target.team == "spectator"))
                {
                    target HudOutlineDisableForClient(self);
                    continue;
                }

                if (self maxix_is_enemy_player(target))
                {
                    target HudOutlineEnableForClient(self, enemy_color, false);
                }
                else if (self.maxix_esp_mode == "all")
                {
                    // Green outline (index 2) for teammates
                    target HudOutlineEnableForClient(self, 2, false);
                }
                else
                {
                    target HudOutlineDisableForClient(self);
                }
            }
        }
        wait 0.35;
    }
}

maxix_toggle_constant_uav()
{
    if (!isDefined(self.maxix_uav_active)) self.maxix_uav_active = false;
    self.maxix_uav_active = !self.maxix_uav_active;

    if (self.maxix_uav_active)
    {
        self.hasRadar = true;
        self maxix_set_tracked_dvar("bg_compassShowEnemies", 1);
        self maxix_set_tracked_dvar("g_compassShowEnemies", 1);
        self iPrintLn("^5[MAXIX ESP]^7 Constant UAV / VSAT Radar enabled.");
    }
    else
    {
        self.hasRadar = false;
        self maxix_restore_tracked_dvar_names(["bg_compassShowEnemies", "g_compassShowEnemies"]);
        self iPrintLn("^5[MAXIX ESP]^7 Constant UAV / VSAT Radar disabled.");
    }
}

maxix_toggle_oneshot_kill()
{
    if (!isDefined(self.maxix_oneshot_active)) self.maxix_oneshot_active = false;
    self.maxix_oneshot_active = !self.maxix_oneshot_active;

    if (self.maxix_oneshot_active)
    {
        maxix_install_target_damage_filter();
        self iPrintLn("^5[MAXIX COMBAT]^7 One-Shot Kill Bullets enabled!");
    }
    else
    {
        maxix_restore_target_damage_filter_if_unused();
        self iPrintLn("^5[MAXIX COMBAT]^7 One-Shot Kill Bullets disabled.");
    }
}

maxix_disable_esp_and_cheats()
{
    if (isDefined(self.maxix_esp_mode) && self.maxix_esp_mode != "off")
    {
        self.maxix_esp_mode = "off";
        self notify("maxix_stop_esp");
        self maxix_clear_oracle_esp();
    }
    if (isDefined(self.maxix_uav_active) && self.maxix_uav_active)
    {
        self.maxix_uav_active = false;
        self.hasRadar = false;
        self maxix_restore_tracked_dvar_names(["bg_compassShowEnemies", "g_compassShowEnemies"]);
    }
    if (isDefined(self.maxix_oneshot_active) && self.maxix_oneshot_active)
    {
        self.maxix_oneshot_active = false;
        maxix_restore_target_damage_filter_if_unused();
    }
    if (isDefined(self.maxix_super_melee_active) && self.maxix_super_melee_active)
    {
        self.maxix_super_melee_active = false;
        self maxix_restore_tracked_dvar_names(["player_meleeRange"]);
    }
    if (isDefined(self.maxix_killaura_active) && self.maxix_killaura_active)
        self maxix_toggle_killaura();
    self iPrintLn("^5[MAXIX ESP]^7 ESP, Radar & Combat cheats disabled.");
}

/* --------------------- MATCH: TIME & LOBBY FUN ------------------------- */

maxix_set_timescale(scale_val)
{
    if (!isDefined(scale_val) || scale_val < 0.1) scale_val = 1.0;
    if (scale_val > 3.0) scale_val = 3.0;
    SetSlowMotion(scale_val, scale_val, 0.25);
    setDvar("timescale", scale_val);
    self iPrintLn("^5[MAXIX MATCH]^7 Game speed (timescale) set to x" + scale_val + ".");
}

maxix_set_unlimited_match()
{
    game_type = getDvar("g_gametype");
    if (isDefined(level.gametype)) game_type = level.gametype;
    if (!isDefined(game_type) || game_type == "") return;

    self maxix_capture_match_limits();
    setDvar("scr_" + game_type + "_scorelimit", 0);
    setDvar("scr_" + game_type + "_timelimit", 0);
    self iPrintLn("^5[MAXIX MATCH]^7 Unlimited Time & Score enabled (scorelimit=0, timelimit=0).");
}

maxix_teleport_enemies_to_me()
{
    if (!isDefined(level.players)) return;
    forward = AnglesToForward(self GetPlayerAngles());
    base_dest = self.origin + (forward * 140) + (0, 0, 12);
    moved = 0;

    foreach (target in level.players)
    {
        if (!self maxix_is_enemy_player(target) || !isAlive(target)) continue;
        offset_x = (moved % 3) * 36;
        offset_y = int(moved / 3) * 36;
        target SetOrigin(base_dest + (offset_x, offset_y, 0));
        target SetVelocity((0, 0, 0));
        moved++;
    }
    self iPrintLn("^5[MAXIX MATCH]^7 Teleported " + moved + " enemies in front of you!");
}

maxix_kill_all_enemies()
{
    if (!isDefined(level.players)) return;
    killed = 0;
    foreach (target in level.players)
    {
        if (!self maxix_is_enemy_player(target) || !isAlive(target)) continue;
        target suicide();
        killed++;
    }
    self iPrintLn("^5[MAXIX MATCH]^7 Eliminated " + killed + " enemies!");
}

maxix_toggle_freeze_all_enemies()
{
    if (!isDefined(self.maxix_enemies_frozen)) self.maxix_enemies_frozen = false;
    self.maxix_enemies_frozen = !self.maxix_enemies_frozen;
    affected = 0;

    if (isDefined(level.players))
    {
        foreach (target in level.players)
        {
            if (!self maxix_is_enemy_player(target)) continue;
            target FreezeControls(self.maxix_enemies_frozen);
            target.maxix_frozen_by_maxix = self.maxix_enemies_frozen;
            affected++;
        }
    }

    if (self.maxix_enemies_frozen)
        self iPrintLn("^5[MAXIX MATCH]^7 Frozen " + affected + " enemies!");
    else
        self iPrintLn("^5[MAXIX MATCH]^7 Unfrozen " + affected + " enemies.");
}

maxix_give_quick_nuke()
{
    if (!isDefined(level.killstreakFuncs) || !isDefined(level.killstreakFuncs["nuke"]))
    {
        self iPrintLn("^3[MAXIX MATCH]^7 K.E.M. Strike (nuke) is not registered in this gametype.");
        return;
    }
    self thread maps\mp\killstreaks\_killstreaks::giveKillstreak("nuke", false, false, self);
    self iPrintLn("^5[MAXIX MATCH]^7 K.E.M. Strike (Nuke) granted!");
}

/* --------------------- VISUALS: PRO VISUALS ---------------------------- */

maxix_toggle_fullbright()
{
    cur = getDvarInt("r_fullbright");
    setDvar("r_fullbright", !cur);
    if (!cur)
        self iPrintLn("^5[MAXIX VISUAL]^7 Fullbright ON.");
    else
        self iPrintLn("^5[MAXIX VISUAL]^7 Fullbright OFF.");
}

maxix_restore_pro_visuals()
{
    if (isDefined(self.maxix_original_fullbright))
        setDvar("r_fullbright", self.maxix_original_fullbright);
    else
        setDvar("r_fullbright", 0);

    if (isDefined(self.maxix_original_gun_x) && self.maxix_original_gun_x != "")
        setDvar("cg_gun_x", self.maxix_original_gun_x);
    else
        setDvar("cg_gun_x", "0");

    if (isDefined(self.maxix_original_fov))
        setDvar("cg_fov", self.maxix_original_fov);

    setDvar("cg_laserForceOn", 0);
    self.maxix_laser_active = false;

    self iPrintLn("^5[MAXIX VISUAL]^7 Pro Visuals restored.");
}


/* ===================== LANGUAGE & EXTRA MP MODS ===================== */
maxix_toggle_moon_mode()
{
    if (!isDefined(self.maxix_moon_mode_active)) self.maxix_moon_mode_active = false;
    self.maxix_moon_mode_active = !self.maxix_moon_mode_active;

    if (self.maxix_moon_mode_active)
    {
        self maxix_set_gravity(200);
        self maxix_set_jump_height(160);
        self maxix_set_tracked_dvar("jump_enableFallDamage", 0);
        if (isDefined(self.maxix_lang) && self.maxix_lang == "fr")
            self iPrintLn("^5[MAXIX POUVOIRS]^7 Mode Gravite Lunaire ACTIF !");
        else
            self iPrintLn("^5[MAXIX POWERS]^7 Moon Gravity Mode ON!");
    }
    else
    {
        self maxix_restore_gravity();
        self maxix_restore_jump_height();
        self maxix_restore_tracked_dvar_names(["jump_enableFallDamage"]);
        if (isDefined(self.maxix_lang) && self.maxix_lang == "fr")
            self iPrintLn("^5[MAXIX POUVOIRS]^7 Mode Gravite Lunaire DESACTIVE.");
        else
            self iPrintLn("^5[MAXIX POWERS]^7 Moon Gravity Mode OFF.");
    }
}

maxix_toggle_laser_sight()
{
    cur = getDvarInt("cg_laserForceOn");
    setDvar("cg_laserForceOn", !cur);
    self.maxix_laser_active = !cur;
    if (!cur)
        self iPrintLn("^5[MAXIX VISUAL]^7 Laser Sight ON.");
    else
        self iPrintLn("^5[MAXIX VISUAL]^7 Laser Sight OFF.");
}

maxix_toggle_super_melee()
{
    if (!isDefined(self.maxix_super_melee_active)) self.maxix_super_melee_active = false;
    self.maxix_super_melee_active = !self.maxix_super_melee_active;
    if (self.maxix_super_melee_active)
    {
        self maxix_set_tracked_dvar("player_meleeRange", 250);
        self iPrintLn("^5[MAXIX COMBAT]^7 Super Melee Range (250) ON!");
    }
    else
    {
        self maxix_restore_tracked_dvar_names(["player_meleeRange"]);
        self iPrintLn("^5[MAXIX COMBAT]^7 Super Melee Range OFF.");
    }
}

maxix_set_language(lang)
{
    if (!isDefined(lang) || (lang != "fr" && lang != "en"))
        lang = "en";

    self.maxix_lang = lang;
    self maxix_save_persistent_prefs();

    if (lang == "fr")
        self maxix_ensure_fr_map();

    // Met a jour immediatement les textes statiques (titres + barre de controles) et redessine
    if (lang == "fr")
    {
        self.maxix_option_title_str = "^3FONCTIONS";
        self.maxix_controls_str = "^3VISER^7 HAUT  ^3|^7  ^3TIR^7 BAS  ^3|^7  ^3UTILISER^7 OK  ^3|^7  ^3MELEE^7 RETOUR";
    }
    else
    {
        self.maxix_option_title_str = "^3FUNCTIONS";
        self.maxix_controls_str = "^3ADS^7 UP  ^3|^7  ^3FIRE^7 DOWN  ^3|^7  ^3USE^7 OK  ^3|^7  ^3MELEE^7 BACK";
    }

    self.maxix_last_option_title = self.maxix_option_title_str;
    if (isDefined(self.maxix_option_title))
        self maxix_set_safe_text(self.maxix_option_title, self.maxix_option_title_str);
    if (isDefined(self.maxix_controls))
        self maxix_set_safe_text(self.maxix_controls, self.maxix_controls_str);

    self.maxix_last_nav_text = undefined;
    self.maxix_last_option_text = undefined;
    self.maxix_last_status_text = undefined;
    self maxix_draw_menu(false);

    if (lang == "fr")
        self iPrintLn("^5[MAXIX LANGUE]^7 Francais sauvegarde DEFINITIVEMENT (MP + Alien + Redemarrage) !");
    else
        self iPrintLn("^5[MAXIX LANGUAGE]^7 English permanently saved (MP + Alien + Full Restart)!");
}

maxix_tr(text)
{
    if (!isDefined(text) || text == "")
        return "";
    if (!isDefined(self.maxix_lang) || self.maxix_lang != "fr")
        return text;

    self maxix_ensure_fr_map();
    if (isDefined(level.maxix_fr_map[text]))
        return level.maxix_fr_map[text];
    return text;
}

maxix_ensure_fr_map()
{
    if (isDefined(level.maxix_fr_map))
        return;

    level.maxix_fr_map = [];
    maxix_init_fr_part_1();
    maxix_init_fr_part_2();
    maxix_init_fr_part_3();
    maxix_init_fr_part_4();
}

maxix_init_fr_part_1()
{
    level.maxix_fr_map["+ Increase"] = "+ Augmenter";
    level.maxix_fr_map["- Decrease"] = "- Diminuer";
    level.maxix_fr_map["< PREVIOUS PAGE"] = "< PAGE PRECEDENTE";
    level.maxix_fr_map["ACTIVATION MODE >"] = "MODE ACTIVATION >";
    level.maxix_fr_map["ADS ONLY"] = "EN VISANT SEULEMENT";
    level.maxix_fr_map["ADVANCED AI SETTINGS >"] = "REGLAGES IA AVANCES >";
    level.maxix_fr_map["ADVANCED AI TUNING >"] = "REGLAGES IA FINS >";
    level.maxix_fr_map["ADVANCED PRESETS >"] = "PRESETS AVANCES >";
    level.maxix_fr_map["ADVANCED TARGET TOOLS >"] = "OUTILS CIBLE AVANCES >";
    level.maxix_fr_map["AIM / AGENT"] = "VISEE / AGENTS";
    level.maxix_fr_map["AIM AT BODY"] = "VISER LE CORPS";
    level.maxix_fr_map["AIM AT CHEST"] = "VISER LE TORSE";
    level.maxix_fr_map["AIM AT HEAD"] = "VISER LA TETE";
    level.maxix_fr_map["AIM STYLE >"] = "STYLE AIMBOT >";
    level.maxix_fr_map["AIMBOT ENGINE >"] = "MOTEUR AIMBOT >";
    level.maxix_fr_map["ALL BOT ACTIONS >"] = "ACTIONS TOUS BOTS >";
    level.maxix_fr_map["ALL BOTS >"] = "TOUS LES BOTS >";
    level.maxix_fr_map["ALL HUMAN PLAYERS >"] = "TOUS JOUEURS HUMAINS >";
    level.maxix_fr_map["ALL PLAYER ACTIONS >"] = "ACTIONS TOUS JOUEURS >";
    level.maxix_fr_map["ALL TARGETS"] = "TOUTES CIBLES";
    level.maxix_fr_map["ALWAYS ACTIVE"] = "TOUJOURS ACTIF";
    level.maxix_fr_map["ARMORY UNAVAILABLE"] = "ARMURERIE INDISPONIBLE";
    level.maxix_fr_map["AUDIO"] = "AUDIO";
    level.maxix_fr_map["Active Vehicle Browser"] = "Vehicules Actifs";
    level.maxix_fr_map["Add XP +10000"] = "Ajouter XP +10000";
    level.maxix_fr_map["Add XP +2500"] = "Ajouter XP +2500";
    level.maxix_fr_map["Add XP +25000"] = "Ajouter XP +25000";
    level.maxix_fr_map["Add XP +500"] = "Ajouter XP +500";
    level.maxix_fr_map["Advanced Combat Tuning"] = "Reglages Combat Avances";
    level.maxix_fr_map["Advanced Match Rules"] = "Regles Partie Avancees";
    level.maxix_fr_map["Aim Permission"] = "Autoriser Visee";
    level.maxix_fr_map["All Bots: CQB"] = "Tous Bots: Rapproche";
    level.maxix_fr_map["All Bots: Camper"] = "Tous Bots: Campeur";
    level.maxix_fr_map["All Bots: Default"] = "Tous Bots: Defaut";
    level.maxix_fr_map["All Bots: Hardened"] = "Tous Bots: Commando";
    level.maxix_fr_map["All Bots: Recruit"] = "Tous Bots: Recrue";
    level.maxix_fr_map["All Bots: Regular"] = "Tous Bots: Seconde Cl.";
    level.maxix_fr_map["All Bots: Run & Gun"] = "Tous Bots: Rush";
    level.maxix_fr_map["All Bots: Veteran"] = "Tous Bots: Veteran";
    level.maxix_fr_map["Allies Score +10"] = "Score Allies +10";
    level.maxix_fr_map["Allies Score +50"] = "Score Allies +50";
    level.maxix_fr_map["Allies Start Spawn"] = "Spawn Depart Allies";
    level.maxix_fr_map["Apply Jump"] = "Appliquer Saut";
    level.maxix_fr_map["Apply Prestige"] = "Appliquer Prestige";
    level.maxix_fr_map["Apply Rank"] = "Appliquer Rang";
    level.maxix_fr_map["Apply XP"] = "Appliquer XP";
    level.maxix_fr_map["Armor Piercing"] = "Balles Perforantes";
    level.maxix_fr_map["Audio Asset Browser"] = "Navigateur Audio";
    level.maxix_fr_map["Auto Heal"] = "Soin Automatique";
    level.maxix_fr_map["Auto Heal ALL Players OFF"] = "Auto Soin TOUS OFF";
    level.maxix_fr_map["Auto Heal ALL Players ON"] = "Auto Soin TOUS ON";
    level.maxix_fr_map["Auto Heal Group OFF"] = "Auto Soin Groupe OFF";
    level.maxix_fr_map["Auto Heal Group ON"] = "Auto Soin Groupe ON";
    level.maxix_fr_map["Automatic Fire"] = "Tir Automatique";
    level.maxix_fr_map["Axis Score +10"] = "Score Axe +10";
    level.maxix_fr_map["Axis Score +50"] = "Score Axe +50";
    level.maxix_fr_map["Axis Start Spawn"] = "Spawn Depart Axe";
    level.maxix_fr_map["BACK"] = "RETOUR";
    level.maxix_fr_map["BG / PHYSICS"] = "PHYSIQUE / BG";
    level.maxix_fr_map["BOT"] = "BOTS";
    level.maxix_fr_map["BOT MANAGER >"] = "GESTIONNAIRE BOTS >";
    level.maxix_fr_map["BOTS ONLY"] = "BOTS UNIQUEMENT";
    level.maxix_fr_map["Barrel Fire FX"] = "FX Feu Baril";
    level.maxix_fr_map["Best Kills = 100"] = "Meilleurs Kills = 100";
    level.maxix_fr_map["Best Kills = 500"] = "Meilleurs Kills = 500";
    level.maxix_fr_map["Best Weapon Deaths = 0"] = "Morts Arme = 0";
    level.maxix_fr_map["Best Weapon Headshots = 1000"] = "Tirs Tete Arme 1000";
    level.maxix_fr_map["Best Weapon Hits = 1000"] = "Coups Arme 1000";
    level.maxix_fr_map["Best Weapon Kills = 1000"] = "Kills Meilleure Arme 1000";
    level.maxix_fr_map["Black & White"] = "Noir & Blanc";
    level.maxix_fr_map["Blind Eye"] = "Indetectable";
    level.maxix_fr_map["Bolt Action"] = "Verrou (Sniper)";
    level.maxix_fr_map["Bot Controls"] = "Controles Bot";
    level.maxix_fr_map["Bot Crouch"] = "Bot Accroupi";
    level.maxix_fr_map["Bot Difficulty Manager"] = "Difficulte des Bots";
    level.maxix_fr_map["Bot Laboratory"] = "Laboratoire Bots";
    level.maxix_fr_map["Bot Personality Manager"] = "Personnalite des Bots";
    level.maxix_fr_map["Bot Prone"] = "Bot Couche";
    level.maxix_fr_map["Bot Spawn Team (Cycle)"] = "Equipe Spawn Bots";
    level.maxix_fr_map["Bot Stance Reset"] = "Posture Bot Normale";
    level.maxix_fr_map["Bot Stand"] = "Bot Debout";
    level.maxix_fr_map["Bottomless Clip (No Reload)"] = "Chargeur Infini (0 Rech.)";
    level.maxix_fr_map["Build Version"] = "Version du Script";
    level.maxix_fr_map["Bullet Accuracy"] = "Precision Balles";
    level.maxix_fr_map["Bullet Damage"] = "Degats Balles";
    level.maxix_fr_map["Burst Count"] = "Rafales";
    level.maxix_fr_map["CANCEL"] = "ANNULER";
    level.maxix_fr_map["CG / HUD"] = "HUD / AFFICHAGE";
    level.maxix_fr_map["CLOSEST DISTANCE"] = "PLUS PROCHE DISTANCE";
    level.maxix_fr_map["COMBAT"] = "COMBAT";
    level.maxix_fr_map["CONFIRM UNLOCK ALL (PROFILE)"] = "CONFIRMER UNLOCK ALL";
    level.maxix_fr_map["CROSSHAIR PRIORITY"] = "PROCHE DU VISEUR";
    level.maxix_fr_map["CUSTOM PRESTIGE EDITOR >"] = "EDITEUR PRESTIGE PERSO >";
    level.maxix_fr_map["CUSTOM RANK EDITOR >"] = "EDITEUR RANG PERSO >";
    level.maxix_fr_map["CUSTOM SUPER JUMP EDITOR >"] = "EDITEUR SUPER SAUT >";
    level.maxix_fr_map["CUSTOM XP EDITOR >"] = "EDITEUR XP PERSO >";
    level.maxix_fr_map["Change Step (x1..x1000)"] = "Changer Pas (x1..x1000)";
    level.maxix_fr_map["Clear MAXIX Markers"] = "Effacer Balises MAXIX";
    level.maxix_fr_map["Clear MAXIX Perks"] = "Retirer Atouts MAXIX";
    level.maxix_fr_map["Clear MAXIX Player Perks"] = "Retirer Atouts Cible";
    level.maxix_fr_map["Clear Marker Entities"] = "Effacer Entites Balises";
    level.maxix_fr_map["Clear Saved Loadout"] = "Effacer Sauvegarde";
    level.maxix_fr_map["Clear Script Goal"] = "Effacer Ordre Bot";
    level.maxix_fr_map["Clip Size"] = "Taille Chargeur";
    level.maxix_fr_map["Cold Blooded"] = "Sang-Froid";
    level.maxix_fr_map["Color Filters"] = "Filtres Couleur";
    level.maxix_fr_map["Colored Class Names >"] = "Classes Colorees >";
    level.maxix_fr_map["Compass"] = "Boussole / Radar";
    level.maxix_fr_map["Connected Player Count"] = "Nombre de Joueurs";
    level.maxix_fr_map["Constant UAV / VSAT Radar"] = "Radar UAV / VSAT Infini";
    level.maxix_fr_map["Contrast 1.0"] = "Contraste 1.0";
    level.maxix_fr_map["Contrast 1.4"] = "Contraste 1.4";
    level.maxix_fr_map["Copy Selected Player Loadout"] = "Copier Equip. Cible";
    level.maxix_fr_map["Count Bots"] = "Compter Bots";
    level.maxix_fr_map["Crimson Red"] = "Rouge Carmin";
    level.maxix_fr_map["Crosshair"] = "Reticule Visee";
    level.maxix_fr_map["Current Offhand Info"] = "Info Equipement";
    level.maxix_fr_map["Current Primary Info"] = "Info Arme Principale";
    level.maxix_fr_map["Current Weapon"] = "Arme Actuelle";
    level.maxix_fr_map["Current Weapon Info"] = "Info Arme Actuelle";
    level.maxix_fr_map["Current Weapon XP +10000"] = "XP Arme Actuelle +10000";
    level.maxix_fr_map["Current Weapon XP +2500"] = "XP Arme Actuelle +2500";
    level.maxix_fr_map["Current Weapon XP +500"] = "XP Arme Actuelle +500";
    level.maxix_fr_map["Cyan Classes (^5)"] = "Classes Cyan (^5)";
    level.maxix_fr_map["Cyan Marker FX"] = "FX Balise Cyan";
    level.maxix_fr_map["Cyber Cyan"] = "Cyan Cyber";
    level.maxix_fr_map["Cyber Cyan/Purple (^5/^6)"] = "Cyber Cyan/Violet (^5/^6)";
    level.maxix_fr_map["Cycle ESP Color"] = "Changer Couleur ESP";
    level.maxix_fr_map["Cycle Primary Next"] = "Arme Suivante";
    level.maxix_fr_map["Cycle Primary Previous"] = "Arme Precedente";
    level.maxix_fr_map["DYNAMIC"] = "DYNAMIQUE";
    level.maxix_fr_map["Damage Direction"] = "Indicateur Degats";
    level.maxix_fr_map["Deadeye"] = "Oeil de Lynx";
    level.maxix_fr_map["Debug Tools"] = "Outils Debug";
    level.maxix_fr_map["Delete Last Marker"] = "Suppr. Derniere Balise";
    level.maxix_fr_map["Desaturation 0.0"] = "Desaturation 0.0";
    level.maxix_fr_map["Desaturation 0.5"] = "Desaturation 0.5";
    level.maxix_fr_map["Desaturation 1.0"] = "Desaturation 1.0";
    level.maxix_fr_map["Detect Explosives"] = "Detection Explosifs";
    level.maxix_fr_map["Difficulty: Hardened"] = "Difficulte: Commando";
    level.maxix_fr_map["Difficulty: Recruit"] = "Difficulte: Recrue";
    level.maxix_fr_map["Difficulty: Regular"] = "Difficulte: Seconde Cl.";
    level.maxix_fr_map["Difficulty: Veteran"] = "Difficulte: Veteran";
    level.maxix_fr_map["Disable All Air Modes"] = "Couper Tous Modes Vol";
    level.maxix_fr_map["Disable ESP & Cheats"] = "Desactiver ESP & Cheats";
    level.maxix_fr_map["Disable Noclip"] = "Desactiver Noclip";
    level.maxix_fr_map["Disable UFO Fly"] = "Desactiver Vol UFO";
    level.maxix_fr_map["Disable Weapon Mods"] = "Desactiver Mods Armes";
    level.maxix_fr_map["Disable Weapon Switch"] = "Bloquer Chang. Arme";
    level.maxix_fr_map["Drop Current Weapon"] = "Lacher Arme Actuelle";
    level.maxix_fr_map["Dvar Explorer"] = "Explorateur Dvars";
    level.maxix_fr_map["Dvar Preset Lab"] = "Labo Presets Dvars";
    level.maxix_fr_map["Dynamic Killstreak Arsenal"] = "Arsenal Series de Points";
    level.maxix_fr_map["ENEMY BOT ACTIONS >"] = "ACTIONS BOTS ENNEMIS >";
    level.maxix_fr_map["ENEMY BOTS >"] = "BOTS ENNEMIS >";
    level.maxix_fr_map["ENEMY PLAYER ACTIONS >"] = "ACTIONS ENNEMIS >";
    level.maxix_fr_map["ENEMY PLAYERS >"] = "JOUEURS ENNEMIS >";
    level.maxix_fr_map["ESP / WALLHACK & CHEATS >"] = "ESP / WALLHACK & CHEATS >";
    level.maxix_fr_map["Enable Weapon Switch"] = "Autoriser Chang. Arme";
    level.maxix_fr_map["End Game Vision"] = "Vision Fin de Partie";
}

maxix_init_fr_part_2()
{
    level.maxix_fr_map["Enemy Compass"] = "Ennemis sur Radar";
    level.maxix_fr_map["English (Default)"] = "Anglais (Par defaut)";
    level.maxix_fr_map["Entity Manager"] = "Gestion Entites";
    level.maxix_fr_map["Exo Jetpack (Hold Jump)"] = "Jetpack Exo (Maint. Saut)";
    level.maxix_fr_map["Explosion Damage x0.5"] = "Degats Explosion x0.5";
    level.maxix_fr_map["Explosion Damage x1.0"] = "Degats Explosion x1.0";
    level.maxix_fr_map["Explosion Damage x1.5"] = "Degats Explosion x1.5";
    level.maxix_fr_map["Explosion Damage x2.0"] = "Degats Explosion x2.0";
    level.maxix_fr_map["Explosion Radius +50"] = "Rayon Explosion +50";
    level.maxix_fr_map["Explosion Radius -50"] = "Rayon Explosion -50";
    level.maxix_fr_map["Explosion Radius 100"] = "Rayon Explosion 100";
    level.maxix_fr_map["Explosion Radius 200"] = "Rayon Explosion 200";
    level.maxix_fr_map["Explosion Radius 300"] = "Rayon Explosion 300";
    level.maxix_fr_map["Explosion Radius 500"] = "Rayon Explosion 500";
    level.maxix_fr_map["Explosion Radius x2"] = "Rayon Explosion x2";
    level.maxix_fr_map["Explosive Bullets"] = "Balles Explosives";
    level.maxix_fr_map["Explosive Damage +0.5"] = "Degats Explosifs +0.5";
    level.maxix_fr_map["Explosive Damage -0.5"] = "Degats Explosifs -0.5";
    level.maxix_fr_map["Explosive Damage x2"] = "Degats Explosifs x2";
    level.maxix_fr_map["Extra Ammo"] = "Munitions Supp.";
    level.maxix_fr_map["Extra Equipment"] = "Equipement Supp.";
    level.maxix_fr_map["FLICK"] = "FLICK RAPIDE";
    level.maxix_fr_map["FOV 100"] = "Champ de Vision 100";
    level.maxix_fr_map["FOV 110 (ProMod)"] = "FOV 110 (ProMod)";
    level.maxix_fr_map["FOV 120 (Max)"] = "FOV 120 (Max)";
    level.maxix_fr_map["FOV 15 DEGREES"] = "FOV 15 DEGRES";
    level.maxix_fr_map["FOV 180 DEGREES"] = "FOV 180 DEGRES";
    level.maxix_fr_map["FOV 30 DEGREES"] = "FOV 30 DEGRES";
    level.maxix_fr_map["FOV 60 DEGREES"] = "FOV 60 DEGRES";
    level.maxix_fr_map["FOV 80"] = "Champ de Vision 80";
    level.maxix_fr_map["FOV 90"] = "Champ de Vision 90";
    level.maxix_fr_map["FOV 90 DEGREES"] = "FOV 90 DEGRES";
    level.maxix_fr_map["FOV Presets"] = "Reglages FOV";
    level.maxix_fr_map["FOV SETTINGS >"] = "REGLAGE FOV AIMBOT >";
    level.maxix_fr_map["FUN & POWERS >"] = "FUN & POUVOIRS >";
    level.maxix_fr_map["FX Asset Browser"] = "Navigateur FX";
    level.maxix_fr_map["FX Effects Lab"] = "Labo Effets FX";
    level.maxix_fr_map["Fall Damage Protection"] = "Anti Degats Chute";
    level.maxix_fr_map["Fast Offhand"] = "Lancer Rapide";
    level.maxix_fr_map["Fast Reload"] = "Tour de Passe-Passe";
    level.maxix_fr_map["Fast Restart Match"] = "Relance Rapide (Fast)";
    level.maxix_fr_map["Fast Sprint Recovery"] = "Reprise Sprint Rapide";
    level.maxix_fr_map["Faster Regeneration"] = "Regeneration Rapide";
    level.maxix_fr_map["Film Tweaks Toggle"] = "Activer Filtres Film";
    level.maxix_fr_map["Fire Time"] = "Cadence de Tir";
    level.maxix_fr_map["Forward 100"] = "Avancer +100";
    level.maxix_fr_map["Forward 250"] = "Avancer +250";
    level.maxix_fr_map["Forward Burst"] = "Propulsion Avant";
    level.maxix_fr_map["Francais (French)"] = "Francais (Actif)";
    level.maxix_fr_map["Freeze / Unfreeze Enemies"] = "Geler / Degeler Ennemis";
    level.maxix_fr_map["Freeze ALL Player Controls"] = "Geler TOUS Joueurs";
    level.maxix_fr_map["Freeze Group"] = "Geler Groupe";
    level.maxix_fr_map["Friendly Names"] = "Noms des Allies";
    level.maxix_fr_map["Full Map Restart"] = "Relance Complete Map";
    level.maxix_fr_map["Full Weapon Report"] = "Rapport Complet Arme";
    level.maxix_fr_map["Fullbright Toggle"] = "Mode Fullbright";
    level.maxix_fr_map["GAMEPLAY"] = "GAMEPLAY";
    level.maxix_fr_map["GAMETYPES"] = "MODES DE JEU";
    level.maxix_fr_map["GPS Jammer"] = "Brouilleur GPS";
    level.maxix_fr_map["Give All Specialist Perks"] = "Donner 16 Atouts Spec.";
    level.maxix_fr_map["Give Jugg Minigun"] = "Donner Minigun Mastod.";
    level.maxix_fr_map["Give Jugg Riot Shield"] = "Donner Bouclier Mastod.";
    level.maxix_fr_map["Give K.E.M. Strike (Nuke)"] = "Donner Frappe K.E.M.";
    level.maxix_fr_map["Give MAAWS Launcher"] = "Donner Lance-Roq. MAAWS";
    level.maxix_fr_map["Give MK32 Grenade Launcher"] = "Donner Lance-Gren. MK32";
    level.maxix_fr_map["Give Max Ammo"] = "Munitions Maximum";
    level.maxix_fr_map["Give Max Ammo To All"] = "Munitions Max (Tout)";
    level.maxix_fr_map["Give Start Ammo"] = "Munitions de Depart";
    level.maxix_fr_map["Give Start Ammo To All"] = "Munitions Depart (Tout)";
    level.maxix_fr_map["Give Weapon From Armory"] = "Donner Arme Armurerie";
    level.maxix_fr_map["Global Bot AI Flags"] = "Options IA Globales";
    level.maxix_fr_map["Goal: Follow Host"] = "Ordre: Suivre l'Hote";
    level.maxix_fr_map["Goal: Guard Current Position"] = "Ordre: Garder Position";
    level.maxix_fr_map["God Mode"] = "Mode Dieu (Invincible)";
    level.maxix_fr_map["God Mode ALL Players OFF"] = "Mode Dieu TOUS OFF";
    level.maxix_fr_map["God Mode ALL Players ON"] = "Mode Dieu TOUS ON";
    level.maxix_fr_map["God Mode Group OFF"] = "Mode Dieu Groupe OFF";
    level.maxix_fr_map["God Mode Group ON"] = "Mode Dieu Groupe ON";
    level.maxix_fr_map["Gold & Red (^3/^1)"] = "Or & Rouge (^3/^1)";
    level.maxix_fr_map["Gold Tactical"] = "Or Tactique";
    level.maxix_fr_map["Gravity 300"] = "Gravite 300";
    level.maxix_fr_map["Gravity 400"] = "Gravite 400";
    level.maxix_fr_map["Gravity 500"] = "Gravite 500";
    level.maxix_fr_map["Gravity 600"] = "Gravite 600";
    level.maxix_fr_map["Gravity 650"] = "Gravite 650";
    level.maxix_fr_map["Gravity 800"] = "Gravite 800";
    level.maxix_fr_map["Gravity 800 / Normal"] = "Gravite 800 / Normale";
    level.maxix_fr_map["Gravity Control"] = "Controle Gravite";
    level.maxix_fr_map["Green Classes (^2)"] = "Classes Vertes (^2)";
    level.maxix_fr_map["Green Marker FX"] = "FX Balise Verte";
    level.maxix_fr_map["Grenades DISABLED"] = "Grenades DESACTIVEES";
    level.maxix_fr_map["Grenades ENABLED"] = "Grenades ACTIVEES";
    level.maxix_fr_map["Gun Offset Default (0)"] = "Decalage Arme (Defaut)";
    level.maxix_fr_map["Gun Offset Forward (+1.5)"] = "Decalage Arme (+1.5)";
    level.maxix_fr_map["HUD / Radar"] = "HUD / Radar";
    level.maxix_fr_map["HUD / Radar Controls"] = "Controles HUD / Radar";
    level.maxix_fr_map["HUMAN PLAYERS ONLY"] = "HUMAINS UNIQUEMENT";
    level.maxix_fr_map["Hardline"] = "Determination";
    level.maxix_fr_map["Heal ALL Players"] = "Soigner TOUS Joueurs";
    level.maxix_fr_map["Heal Group"] = "Soigner Groupe";
    level.maxix_fr_map["Heal Target"] = "Soigner Cible";
    level.maxix_fr_map["Heal To Max"] = "Soigner au Max";
    level.maxix_fr_map["Health Info"] = "Info Sante";
    level.maxix_fr_map["Health Overdrive 250"] = "Sante Boost 250";
    level.maxix_fr_map["Host Join Allies"] = "Hote -> Allies";
    level.maxix_fr_map["Host Join Axis"] = "Hote -> Axe";
    level.maxix_fr_map["Host Join Spectators"] = "Hote -> Spectateur";
    level.maxix_fr_map["Ice White"] = "Blanc Glace";
    level.maxix_fr_map["Inactivity 300 Seconds"] = "Inactivite 300 Secondes";
    level.maxix_fr_map["Inactivity Disabled"] = "Anti-AFK Desactive";
    level.maxix_fr_map["Incog"] = "Incognito";
    level.maxix_fr_map["Infinite Ammo"] = "Munitions Infinies";
    level.maxix_fr_map["Instant Suicide / Respawn"] = "Respawn Instantane";
    level.maxix_fr_map["Invert Filter"] = "Inverser Couleurs";
    level.maxix_fr_map["Invisibility (Hide/Show)"] = "Invisibilite (On/Off)";
    level.maxix_fr_map["JUMP EDITOR"] = "EDITEUR SAUT";
    level.maxix_fr_map["Join Allies"] = "Rejoindre Allies";
    level.maxix_fr_map["Join Axis"] = "Rejoindre Axe";
    level.maxix_fr_map["Jump / Super Jump"] = "Saut / Super Saut";
    level.maxix_fr_map["Jump Impulse 450"] = "Impulsion Saut 450";
    level.maxix_fr_map["Jump Impulse 650"] = "Impulsion Saut 650";
    level.maxix_fr_map["Jump Impulse 850"] = "Impulsion Saut 850";
    level.maxix_fr_map["Jump Permission"] = "Autoriser Saut";
    level.maxix_fr_map["KILLSTREAKS"] = "SERIES";
    level.maxix_fr_map["Kill All Enemies"] = "Eliminer Tous Ennemis";
    level.maxix_fr_map["Knockback +250"] = "Recul +250";
    level.maxix_fr_map["Knockback -250"] = "Recul -250";
    level.maxix_fr_map["Knockback 0"] = "Recul 0";
    level.maxix_fr_map["Knockback 1000"] = "Recul 1000";
    level.maxix_fr_map["Knockback 1500"] = "Recul 1500";
    level.maxix_fr_map["Knockback 2000"] = "Recul 2000";
    level.maxix_fr_map["Knockback 500"] = "Recul 500";
    level.maxix_fr_map["Knockback x2"] = "Recul / Projection x2";
    level.maxix_fr_map["LANGUAGE"] = "LANGUE";
    level.maxix_fr_map["LEGIT / ASSISTED"] = "LEGIT / ASSISTE";
    level.maxix_fr_map["LOADOUT"] = "CLASSES";
    level.maxix_fr_map["LOWEST HEALTH"] = "SANTE LA PLUS BASSE";
    level.maxix_fr_map["Laser Sight Toggle"] = "Viseur Laser Force";
    level.maxix_fr_map["Lightweight"] = "Poids Leger";
    level.maxix_fr_map["List Bots"] = "Lister Bots";
    level.maxix_fr_map["Lives +1"] = "Vies +1";
    level.maxix_fr_map["Lives -1"] = "Vies -1";
    level.maxix_fr_map["MATCH"] = "PARTIE";
    level.maxix_fr_map["MAX Current Weapon XP"] = "MAX XP Arme Actuelle";
    level.maxix_fr_map["MORE BOT CONTROLS >"] = "PLUS CONTROLES BOT >";
    level.maxix_fr_map["MORE COMBAT PRESETS >"] = "PLUS PRESETS COMBAT >";
    level.maxix_fr_map["MORE PERKS"] = "PLUS D'ATOUTS";
    level.maxix_fr_map["MORE PERKS II >"] = "PLUS D'ATOUTS II >";
    level.maxix_fr_map["MORE PERKS III >"] = "PLUS D'ATOUTS III >";
    level.maxix_fr_map["MORE PERKS IV >"] = "PLUS D'ATOUTS IV >";
    level.maxix_fr_map["MORE PERKS V >"] = "PLUS D'ATOUTS V >";
    level.maxix_fr_map["MORE PRESTIGES 7-12 >"] = "PLUS PRESTIGES 7-12 >";
    level.maxix_fr_map["MOVEMENT"] = "MOUVEMENT";
    level.maxix_fr_map["Map / Gametype"] = "Map / Mode de Jeu";
    level.maxix_fr_map["Map / Gametype Info"] = "Info Map / Mode";
    level.maxix_fr_map["Map Teleport Tools"] = "Outils Teleportation Map";
    level.maxix_fr_map["Marathon"] = "Marathon";
    level.maxix_fr_map["Max Dropped Weapons 32"] = "Max Armes au Sol 32";
    level.maxix_fr_map["Maximum"] = "Maximum";
    level.maxix_fr_map["Maximum Ammo"] = "Munitions Max";
}

maxix_init_fr_part_3()
{
    level.maxix_fr_map["Metal Impact FX"] = "FX Impact Metal";
    level.maxix_fr_map["Minimum"] = "Minimum";
    level.maxix_fr_map["Model Asset"] = "Modele 3D";
    level.maxix_fr_map["Moon Gravity Mode"] = "Mode Gravite Lunaire";
    level.maxix_fr_map["More Damage"] = "Plus de Degats";
    level.maxix_fr_map["Most Deaths = 0"] = "Max Morts = 0";
    level.maxix_fr_map["Most XP = 10000"] = "Max XP = 10000";
    level.maxix_fr_map["Most XP = MAX"] = "Max XP = MAX";
    level.maxix_fr_map["Move To Spectators"] = "Passer Spectateur";
    level.maxix_fr_map["Multi-Jump (Air Jump)"] = "Multi-Saut (Sauts Air)";
    level.maxix_fr_map["NEXT PAGE >"] = "PAGE SUIVANTE >";
    level.maxix_fr_map["NO KILLSTREAKS AVAILABLE"] = "AUCUNE SERIE DISPONIBLE";
    level.maxix_fr_map["NO WEAPONS FOUND"] = "AUCUNE ARME TROUVEE";
    level.maxix_fr_map["Neon Green"] = "Vert Neon";
    level.maxix_fr_map["No Fall Damage"] = "Sans Degats de Chute";
    level.maxix_fr_map["No Player Target"] = "Hors Ciblage";
    level.maxix_fr_map["No Target (Bots Ignore)"] = "Invisible aux Bots";
    level.maxix_fr_map["No preview available"] = "Aucun apercu disponible";
    level.maxix_fr_map["Noclip / UFO Fly"] = "Noclip / Vol UFO";
    level.maxix_fr_map["Normal Speed 1.0x"] = "Vitesse Normale 1.0x";
    level.maxix_fr_map["OTHER"] = "AUTRES";
    level.maxix_fr_map["One-Shot Kill Bullets"] = "Balles 1-Tir Mortel";
    level.maxix_fr_map["Open Player Manager"] = "Ouvrir Gestion Joueurs";
    level.maxix_fr_map["Oracle ESP (All Players)"] = "Wallhack Oracle (Tous)";
    level.maxix_fr_map["Oracle ESP (Enemies Red)"] = "Wallhack Oracle (Ennemis)";
    level.maxix_fr_map["Orange MAXIX"] = "Orange MAXIX";
    level.maxix_fr_map["Orange MAXIX (Default)"] = "Orange MAXIX (Defaut)";
    level.maxix_fr_map["Owned Weapons"] = "Armes Possedees";
    level.maxix_fr_map["PERKS"] = "ATOUTS";
    level.maxix_fr_map["PLAYERS"] = "JOUEURS";
    level.maxix_fr_map["PREDICTIVE"] = "PREDICTIF";
    level.maxix_fr_map["PRESTIGE EDITOR"] = "EDITEUR PRESTIGE";
    level.maxix_fr_map["PRO VISUALS >"] = "VISUELS PRO >";
    level.maxix_fr_map["PROGRESSION ENGINE >"] = "MOTEUR PROGRESSION >";
    level.maxix_fr_map["Personality: CQB"] = "Style: Combat Rapproche";
    level.maxix_fr_map["Personality: Camper"] = "Style: Campeur";
    level.maxix_fr_map["Personality: Default"] = "Style: Defaut";
    level.maxix_fr_map["Personality: Run & Gun"] = "Style: Rush";
    level.maxix_fr_map["Place Marker At Entity"] = "Balise sur Entite";
    level.maxix_fr_map["Place Marker At Vehicle"] = "Balise sur Vehicule";
    level.maxix_fr_map["Player Actions"] = "Actions sur Joueur";
    level.maxix_fr_map["Player Details"] = "Details du Joueur";
    level.maxix_fr_map["Player Name"] = "Nom du Joueur";
    level.maxix_fr_map["Player Status"] = "Statut Joueur";
    level.maxix_fr_map["Position Info"] = "Info Position";
    level.maxix_fr_map["Prestige Editor >"] = "Editeur Prestige >";
    level.maxix_fr_map["Print Bot Count"] = "Nombre de Bots";
    level.maxix_fr_map["Print Connected Players"] = "Lister Joueurs Connectes";
    level.maxix_fr_map["Print Entity Details"] = "Details Entite";
    level.maxix_fr_map["Print Extended Target Report"] = "Rapport Complet Cible";
    level.maxix_fr_map["Print Loadout Details"] = "Afficher Details Classe";
    level.maxix_fr_map["Print Marker Count"] = "Compter Balises";
    level.maxix_fr_map["Print Match Details"] = "Afficher Details Partie";
    level.maxix_fr_map["Print Node Details"] = "Details Noeud";
    level.maxix_fr_map["Print Player / Entity Counts"] = "Compter Joueurs/Entites";
    level.maxix_fr_map["Print Position"] = "Afficher Position";
    level.maxix_fr_map["Print Spawner Details"] = "Details Spawner";
    level.maxix_fr_map["Print Vehicle Details"] = "Details Vehicule";
    level.maxix_fr_map["Print Velocity"] = "Afficher Vitesse";
    level.maxix_fr_map["Print Weapon Details"] = "Afficher Details Arme";
    level.maxix_fr_map["Profile Backup / Restore >"] = "Sauvegarde / Restauration >";
    level.maxix_fr_map["Profile Report"] = "Rapport du Profil";
    level.maxix_fr_map["Protection Settings"] = "Reglages Protection";
    level.maxix_fr_map["Purple Classes (^6)"] = "Classes Violettes (^6)";
    level.maxix_fr_map["Quick Swap"] = "Changement Rapide";
    level.maxix_fr_map["Quickdraw"] = "Bonne Gachette";
    level.maxix_fr_map["RAGE"] = "RAGE (360)";
    level.maxix_fr_map["RANK EDITOR"] = "EDITEUR RANG";
    level.maxix_fr_map["RANK EDITOR >"] = "EDITEUR RANG >";
    level.maxix_fr_map["REFRESH LIST"] = "ACTUALISER LISTE";
    level.maxix_fr_map["RENDERING"] = "RENDU GRAPHIQUE";
    level.maxix_fr_map["Rainbow All 10 Classes"] = "Arc-en-Ciel (10 Classes)";
    level.maxix_fr_map["Random Team Spawn"] = "Spawn Aleatoire Equipe";
    level.maxix_fr_map["Read Current Prestige"] = "Lire Prestige Actuel";
    level.maxix_fr_map["Read Current Rank"] = "Lire Rang Actuel";
    level.maxix_fr_map["Read Current Weapon XP"] = "Lire XP Arme Actuelle";
    level.maxix_fr_map["Read Current XP"] = "Lire XP Actuel";
    level.maxix_fr_map["Red Classes (^1)"] = "Classes Rouges (^1)";
    level.maxix_fr_map["Refill All Ammo"] = "Recharger Toutes Armes";
    level.maxix_fr_map["Refill Current Ammo"] = "Recharger Arme Actuelle";
    level.maxix_fr_map["Refresh Available Killstreaks"] = "Actualiser les Series";
    level.maxix_fr_map["Refresh Menu HUD"] = "Rafraichir HUD Menu";
    level.maxix_fr_map["Refresh Player List"] = "Actualiser Liste Joueurs";
    level.maxix_fr_map["Refresh Vehicle Data"] = "Actualiser Vehicules";
    level.maxix_fr_map["Reset Current Weapon XP"] = "Reset XP Arme Actuelle";
    level.maxix_fr_map["Reset Team Scores"] = "Reset Scores Equipes";
    level.maxix_fr_map["Respawn Delay +1"] = "Delai Respawn +1";
    level.maxix_fr_map["Respawn Delay -1"] = "Delai Respawn -1";
    level.maxix_fr_map["Restore"] = "Restaurer";
    level.maxix_fr_map["Restore ALL Player Modifications"] = "Restaurer TOUS Joueurs";
    level.maxix_fr_map["Restore Aim Settings"] = "Restaurer Aimbot";
    level.maxix_fr_map["Restore All"] = "Tout Reinitialiser";
    level.maxix_fr_map["Restore All MAXIX Changes"] = "Tout Reinitialiser";
    level.maxix_fr_map["Restore Base Vision"] = "Restaurer Vision Base";
    level.maxix_fr_map["Restore Bot AI Snapshot"] = "Restaurer IA Bot";
    level.maxix_fr_map["Restore Captured XP"] = "Restaurer XP Sauve";
    level.maxix_fr_map["Restore Combat Settings"] = "Restaurer Combat";
    level.maxix_fr_map["Restore Default Names"] = "Noms par Defaut";
    level.maxix_fr_map["Restore Dvar Lab"] = "Restaurer Labo Dvars";
    level.maxix_fr_map["Restore Filters"] = "Restaurer Filtres";
    level.maxix_fr_map["Restore Gravity"] = "Restaurer Gravite";
    level.maxix_fr_map["Restore Group Changes"] = "Restaurer Groupe";
    level.maxix_fr_map["Restore HUD Settings"] = "Restaurer HUD";
    level.maxix_fr_map["Restore Health Cap"] = "Restaurer Sante Max";
    level.maxix_fr_map["Restore Jump Height"] = "Restaurer Hauteur Saut";
    level.maxix_fr_map["Restore MAXIX Global Flags"] = "Restaurer Options Bots";
    level.maxix_fr_map["Restore Match Limits"] = "Restaurer Limites Partie";
    level.maxix_fr_map["Restore Match Rules"] = "Restaurer Regles Partie";
    level.maxix_fr_map["Restore Movement"] = "Restaurer Mouvement";
    level.maxix_fr_map["Restore Pro Visuals"] = "Restaurer Visuels Pro";
    level.maxix_fr_map["Restore Profile Snapshot"] = "Restaurer Snapshot Profil";
    level.maxix_fr_map["Restore Protection"] = "Restaurer Protection";
    level.maxix_fr_map["Restore Saved Loadout"] = "Restaurer Equipement";
    level.maxix_fr_map["Restore Self Powers"] = "Restaurer Pouvoirs";
    level.maxix_fr_map["Restore Speed"] = "Restaurer Vitesse";
    level.maxix_fr_map["Restore Target Controls"] = "Restaurer Controles Cible";
    level.maxix_fr_map["Restore Target Modifications"] = "Restaurer Cible";
    level.maxix_fr_map["Restore Visuals"] = "Restaurer Visuels";
    level.maxix_fr_map["Return Saved Position"] = "Retour Position Sauvee";
    level.maxix_fr_map["Return To Saved Position"] = "Retour Position Sauvee";
    level.maxix_fr_map["Round Limit +1"] = "Limite Manches +1";
    level.maxix_fr_map["Round Limit -1"] = "Limite Manches -1";
    level.maxix_fr_map["Royal Purple"] = "Violet Royal";
    level.maxix_fr_map["SELF"] = "SOI-MEME";
    level.maxix_fr_map["SMOOTH"] = "FLUIDE (SMOOTH)";
    level.maxix_fr_map["SNAP"] = "INSTANTANE (SNAP)";
    level.maxix_fr_map["SPECIAL WEAPON MODS >"] = "MODS D'ARMES SPECIAUX >";
    level.maxix_fr_map["STATUS: ACTIVE"] = "STATUT: ACTIF";
    level.maxix_fr_map["STATUS: AUTO"] = "STATUT: AUTO";
    level.maxix_fr_map["STATUS: CUSTOM"] = "STATUT: PERSO";
    level.maxix_fr_map["STATUS: INACTIVE"] = "STATUT: INACTIF";
    level.maxix_fr_map["STATUS: OFF"] = "STATUT: INACTIF";
    level.maxix_fr_map["STATUS: ON"] = "STATUT: ACTIF";
    level.maxix_fr_map["STATUS: PARTIAL"] = "STATUT: PARTIEL";
    level.maxix_fr_map["STATUS: READY"] = "STATUT: PRET";
    level.maxix_fr_map["SUPER SOLDIER (ALL ON)"] = "SUPER SOLDAT (TOUT ON)";
    level.maxix_fr_map["SV_CHEATS ALWAYS ON"] = "SV_CHEATS TOUJOURS ON";
    level.maxix_fr_map["Save Current Loadout"] = "Sauvegarder Equipement";
    level.maxix_fr_map["Save Current Position"] = "Sauver Position Actuelle";
    level.maxix_fr_map["Save Node Return Point"] = "Sauver Point Retour";
    level.maxix_fr_map["Save Position"] = "Sauver Position";
    level.maxix_fr_map["Save Profile Snapshot"] = "Sauver Snapshot Profil";
    level.maxix_fr_map["Save Vehicle Return Point"] = "Sauver Point Retour";
    level.maxix_fr_map["Scan & Browse Map Models"] = "Scanner Modeles Map";
    level.maxix_fr_map["Scavenger"] = "Pillard";
    level.maxix_fr_map["Score Limit +5"] = "Limite Score +5";
    level.maxix_fr_map["Score Limit -5"] = "Limite Score -5";
    level.maxix_fr_map["Semi-Automatic"] = "Semi-Automatique";
    level.maxix_fr_map["Server Diagnostics"] = "Diagnostic Serveur";
    level.maxix_fr_map["Set Custom Rank 100"] = "Rang Perso 100";
    level.maxix_fr_map["Set Custom Rank 1000"] = "Rang Perso 1000";
    level.maxix_fr_map["Set Custom Rank 500"] = "Rang Perso 500";
    level.maxix_fr_map["Set Custom Rank 999"] = "Rang Perso 999";
    level.maxix_fr_map["Set Prestige 0"] = "Mettre Prestige 0";
    level.maxix_fr_map["Set Prestige 1"] = "Mettre Prestige 1";
    level.maxix_fr_map["Set Prestige 10"] = "Mettre Prestige 10";
    level.maxix_fr_map["Set Prestige 11"] = "Mettre Prestige 11";
    level.maxix_fr_map["Set Prestige 12"] = "Mettre Prestige 12";
    level.maxix_fr_map["Set Prestige 2"] = "Mettre Prestige 2";
    level.maxix_fr_map["Set Prestige 3"] = "Mettre Prestige 3";
}

maxix_init_fr_part_4()
{
    level.maxix_fr_map["Set Prestige 4"] = "Mettre Prestige 4";
    level.maxix_fr_map["Set Prestige 5"] = "Mettre Prestige 5";
    level.maxix_fr_map["Set Prestige 6"] = "Mettre Prestige 6";
    level.maxix_fr_map["Set Prestige 7"] = "Mettre Prestige 7";
    level.maxix_fr_map["Set Prestige 8"] = "Mettre Prestige 8";
    level.maxix_fr_map["Set Prestige 9"] = "Mettre Prestige 9";
    level.maxix_fr_map["Set Rank 1"] = "Mettre Rang 1";
    level.maxix_fr_map["Set Rank 20"] = "Mettre Rang 20";
    level.maxix_fr_map["Set Rank 40"] = "Mettre Rang 40";
    level.maxix_fr_map["Set Rank 50"] = "Mettre Rang 50";
    level.maxix_fr_map["Set Rank 60 (MAX)"] = "Mettre Rang 60 (MAX)";
    level.maxix_fr_map["Set Target Health 100"] = "Sante Cible 100";
    level.maxix_fr_map["Set Target Health 150"] = "Sante Cible 150";
    level.maxix_fr_map["Set Target Health 250"] = "Sante Cible 250";
    level.maxix_fr_map["Set Unlock Points 5000"] = "Points Escouade = 5000";
    level.maxix_fr_map["Set XP 100000"] = "Mettre XP 100000";
    level.maxix_fr_map["Set XP 50000"] = "Mettre XP 50000";
    level.maxix_fr_map["Set XP MAX"] = "Mettre XP MAX";
    level.maxix_fr_map["Sharp Focus"] = "Concentration";
    level.maxix_fr_map["Silent Kill"] = "Elimination Silencieuse";
    level.maxix_fr_map["Slow Motion 0.25x"] = "Ralenti 0.25x";
    level.maxix_fr_map["Slow Motion 0.50x"] = "Ralenti 0.50x";
    level.maxix_fr_map["Spawn Bot x1"] = "Ajouter 1 Bot";
    level.maxix_fr_map["Spawn Bots x2"] = "Ajouter 2 Bots";
    level.maxix_fr_map["Spawn Bots x4"] = "Ajouter 4 Bots";
    level.maxix_fr_map["Spawn Bots x8"] = "Ajouter 8 Bots";
    level.maxix_fr_map["Spawn Marker Entity"] = "Creer Entite Balise";
    level.maxix_fr_map["Spawn Player Clone"] = "Cloner son Soldat";
    level.maxix_fr_map["Spawn Red Marker"] = "Placer Balise Rouge";
    level.maxix_fr_map["Spawn Silver Marker"] = "Placer Balise Argent";
    level.maxix_fr_map["Speed Control"] = "Vitesse Deplacement";
    level.maxix_fr_map["Speed x1.0"] = "Vitesse x1.0";
    level.maxix_fr_map["Speed x1.25"] = "Vitesse x1.25";
    level.maxix_fr_map["Speed x1.5"] = "Vitesse x1.5";
    level.maxix_fr_map["Speed x2.0"] = "Vitesse x2.0";
    level.maxix_fr_map["Sprint Permission"] = "Autoriser Sprint";
    level.maxix_fr_map["Stalker"] = "Traqueur";
    level.maxix_fr_map["Stats Editor >"] = "Editeur Statistiques >";
    level.maxix_fr_map["Stop Momentum"] = "Stopper Elan";
    level.maxix_fr_map["Strategy Level 0"] = "Strategie Niveau 0";
    level.maxix_fr_map["Strategy Level 1"] = "Strategie Niveau 1";
    level.maxix_fr_map["Strategy Level 2"] = "Strategie Niveau 2";
    level.maxix_fr_map["Super Jump Height 120"] = "Super Saut Hauteur 120";
    level.maxix_fr_map["Super Jump Height 160"] = "Super Saut Hauteur 160";
    level.maxix_fr_map["Super Jump Height 60"] = "Super Saut Hauteur 60";
    level.maxix_fr_map["Super Jump Height 80"] = "Super Saut Hauteur 80";
    level.maxix_fr_map["Super Melee Range"] = "Super Portee Couteau";
    level.maxix_fr_map["Surface Penetration"] = "Penetration Surfaces";
    level.maxix_fr_map["Switch To Primary"] = "Passer en Principale";
    level.maxix_fr_map["TARGET FILTER >"] = "FILTRE CIBLES >";
    level.maxix_fr_map["TARGET PART >"] = "ZONE VISEE >";
    level.maxix_fr_map["TARGET PRIORITY >"] = "PRIORITE CIBLES >";
    level.maxix_fr_map["TEAM BOT ACTIONS >"] = "ACTIONS BOTS EQUIPE >";
    level.maxix_fr_map["TEAM BOTS >"] = "BOTS EQUIPE >";
    level.maxix_fr_map["TEAM PLAYER ACTIONS >"] = "ACTIONS EQUIPE >";
    level.maxix_fr_map["TEAM PLAYERS >"] = "JOUEURS EQUIPE >";
    level.maxix_fr_map["THEMES"] = "THEMES";
    level.maxix_fr_map["TIME & LOBBY FUN >"] = "TEMPS & FUN LOBBY >";
    level.maxix_fr_map["TOOLS"] = "OUTILS";
    level.maxix_fr_map["TRACKING"] = "SUIVI (TRACKING)";
    level.maxix_fr_map["Take All Weapons"] = "Retirer Toutes Armes";
    level.maxix_fr_map["Take Current Weapon"] = "Retirer Arme Actuelle";
    level.maxix_fr_map["Target Perks"] = "Atouts de la Cible";
    level.maxix_fr_map["Team Administration"] = "Gestion Equipes & Relance";
    level.maxix_fr_map["Team Name"] = "Nom Equipe";
    level.maxix_fr_map["Teleport ALL Players To Me"] = "TP TOUS Joueurs sur Moi";
    level.maxix_fr_map["Teleport All Enemies To Me"] = "TP Tous Ennemis Devant";
    level.maxix_fr_map["Teleport Allies Spawn"] = "TP Spawn Allies";
    level.maxix_fr_map["Teleport Axis Spawn"] = "TP Spawn Axe";
    level.maxix_fr_map["Teleport Group To Me"] = "TP Groupe sur Moi";
    level.maxix_fr_map["Teleport Gun"] = "Pistolet Teleporteur";
    level.maxix_fr_map["Teleport Near Entity"] = "TP pres de l'Entite";
    level.maxix_fr_map["Teleport Near Node"] = "TP pres du Noeud";
    level.maxix_fr_map["Teleport Near Spawner"] = "TP pres du Spawner";
    level.maxix_fr_map["Teleport Near Vehicle"] = "TP pres du Vehicule";
    level.maxix_fr_map["Teleport Random Team Spawn"] = "TP Spawn Aleatoire";
    level.maxix_fr_map["Teleport Tools"] = "Outils Teleportation";
    level.maxix_fr_map["Thermal Vision OFF"] = "Vision Thermique OFF";
    level.maxix_fr_map["Thermal Vision Toggle"] = "Vision Thermique";
    level.maxix_fr_map["Third Person"] = "3eme Personne";
    level.maxix_fr_map["Throw Knife 0%"] = "Couteau Lancer 0%";
    level.maxix_fr_map["Throw Knife 25%"] = "Couteau Lancer 25%";
    level.maxix_fr_map["Throw Knife 50%"] = "Couteau Lancer 50%";
    level.maxix_fr_map["Throw Knife 75%"] = "Couteau Lancer 75%";
    level.maxix_fr_map["Throwback"] = "Renvoi Grenade";
    level.maxix_fr_map["Time Limit +1"] = "Limite Temps +1";
    level.maxix_fr_map["Time Limit -1"] = "Limite Temps -1";
    level.maxix_fr_map["Toggle Aim Assist"] = "Aide Visee Manette";
    level.maxix_fr_map["Toggle Aimbot"] = "Activer/Desact. Aimbot";
    level.maxix_fr_map["Toggle Allow Vote"] = "Autoriser Votes";
    level.maxix_fr_map["Toggle Bunny Hop Auto"] = "Bunny Hop Automatique";
    level.maxix_fr_map["Toggle Cautious"] = "Mode Prudent Bot";
    level.maxix_fr_map["Toggle Climb Anything"] = "Grimper Partout";
    level.maxix_fr_map["Toggle Disable Movement"] = "Bloquer Depl. Bot";
    level.maxix_fr_map["Toggle Disable Rotation"] = "Bloquer Rotation Bot";
    level.maxix_fr_map["Toggle Force Sprint"] = "Forcer Sprint Bot";
    level.maxix_fr_map["Toggle Grenade Objectives"] = "Grenades Objectifs";
    level.maxix_fr_map["Toggle No Enemy Search"] = "Stop Recherche Ennemis";
    level.maxix_fr_map["Toggle Noclip"] = "Activer/Desact. Noclip";
    level.maxix_fr_map["Toggle Path Traverse Wait"] = "Attente Trajet Bot";
    level.maxix_fr_map["Toggle Prefer Melee"] = "Preferer Melee Bot";
    level.maxix_fr_map["Toggle Rainbow Theme"] = "Theme Arc-en-Ciel";
    level.maxix_fr_map["Toggle Target Auto Heal"] = "Auto Soin Cible";
    level.maxix_fr_map["Toggle Target God Mode"] = "Mode Dieu Cible";
    level.maxix_fr_map["Toggle UFO Fly"] = "Activer/Desact. Vol UFO";
    level.maxix_fr_map["Turbo Speed 1.5x"] = "Vitesse Turbo 1.5x";
    level.maxix_fr_map["Turbo Speed 2.0x"] = "Vitesse Turbo 2.0x";
    level.maxix_fr_map["Two Primaries"] = "Surarmement";
    level.maxix_fr_map["UI / CLIENT"] = "INTERFACE / CLIENT";
    level.maxix_fr_map["UNFAIR / SILENT"] = "SILENCIEUX (UNFAIR)";
    level.maxix_fr_map["UNLOCK ALL PROFILE >"] = "TOUT DEBLOQUER PROFIL >";
    level.maxix_fr_map["Unfreeze ALL Player Controls"] = "Degeler TOUS Joueurs";
    level.maxix_fr_map["Unfreeze Group"] = "Degeler Groupe";
    level.maxix_fr_map["Unlimited Time & Score"] = "Temps & Score Illimites";
    level.maxix_fr_map["Unlock All Class Slots"] = "Debloquer Tous les Slots";
    level.maxix_fr_map["Up 100"] = "Monter +100";
    level.maxix_fr_map["VEHICLES"] = "VEHICULES";
    level.maxix_fr_map["VISUALS"] = "VISUELS";
    level.maxix_fr_map["Vehicle / Node Counts"] = "Nombre Vehicules/Noeuds";
    level.maxix_fr_map["Vehicle Manager"] = "Gestion Vehicules";
    level.maxix_fr_map["Vehicle Node Count"] = "Nombre Noeuds";
    level.maxix_fr_map["Vehicle Path Node Browser"] = "Noeuds Trajets Vehicules";
    level.maxix_fr_map["Vehicle Spawner Browser"] = "Spawners Vehicules";
    level.maxix_fr_map["Vehicle Spawner Count"] = "Nombre Spawners";
    level.maxix_fr_map["Vision Presets"] = "Modes de Vision";
    level.maxix_fr_map["WEAPONS"] = "ARMES";
    level.maxix_fr_map["WORLD"] = "MONDE";
    level.maxix_fr_map["Weapon Armory"] = "Armurerie Complete";
    level.maxix_fr_map["Weapon Class"] = "Classe d'Arme";
    level.maxix_fr_map["Weapon Intelligence"] = "Analyse de l'Arme";
    level.maxix_fr_map["Weapon Model"] = "Afficher Arme";
    level.maxix_fr_map["Weapon Tools"] = "Outils Armes";
    level.maxix_fr_map["Weapon Type"] = "Type d'Arme";
    level.maxix_fr_map["Weapon XP Editor >"] = "Editeur XP Armes >";
    level.maxix_fr_map["Win Limit +1"] = "Limite Victoires +1";
    level.maxix_fr_map["Win Limit -1"] = "Limite Victoires -1";
    level.maxix_fr_map["XP EDITOR"] = "EDITEUR XP";
    level.maxix_fr_map["XP EDITOR >"] = "EDITEUR XP >";
    level.maxix_fr_map["Yellow Classes (^3)"] = "Classes Jaunes (^3)";
    level.maxix_fr_map["AIMBOT"] = "AIMBOT";
    level.maxix_fr_map["ACCOUNT"] = "COMPTE & CLASSES";
    level.maxix_fr_map["WORLD & TOOLS"] = "MONDE & OUTILS";
    level.maxix_fr_map["Self Info & Powers >"] = "Infos & Pouvoirs >";
    level.maxix_fr_map["Restore Self"] = "Restaurer Soi-Meme";
    level.maxix_fr_map["Advanced Progression >"] = "Progression Avancee >";
    level.maxix_fr_map["Loadout & Weapon Tools >"] = "Classes & Outils Armes >";
    level.maxix_fr_map["Move Permissions >"] = "Permissions Mouv. >";
    level.maxix_fr_map["Combat Tuning >"] = "Reglages Combat >";
    level.maxix_fr_map["FX & Audio Browsers >"] = "Explorateurs FX/Audio >";
    level.maxix_fr_map["Debug & Diagnostics >"] = "Debug & Diag >";
    level.maxix_fr_map["ACCOUNT"] = "COMPTE";
    level.maxix_fr_map["WORLD/TOOLS"] = "OUTILS";
    level.maxix_fr_map["KILLSTREAKS"] = "STREAKS";
    level.maxix_fr_map["Rank 999 + Prestige 10"] = "Rang 999 + Prestige 10";
    level.maxix_fr_map["Unlock Points 5000"] = "5000 Pts Deblocage";
    level.maxix_fr_map["Advanced Profile >"] = "Profil Avance >";
    level.maxix_fr_map["No Recoil & Spread"] = "Zero Recul & Disp.";
    level.maxix_fr_map["Bottomless Clip"] = "Chargeur Infini";
    level.maxix_fr_map["WEAPON MODS >"] = "MODS ARMES >";
    level.maxix_fr_map["Loadout & Tools >"] = "Classes & Outils >";
    level.maxix_fr_map["Jugg Minigun"] = "Minigun Mastodonte";
    level.maxix_fr_map["MK32 Launcher"] = "Lance-Gren. MK32";
    level.maxix_fr_map["MAAWS Launcher"] = "Lance-Roq. MAAWS";
    level.maxix_fr_map["Jugg Riot Shield"] = "Bouclier Mastod.";
    level.maxix_fr_map["Oracle ESP (Enemies)"] = "Wallhack (Ennemis)";
    level.maxix_fr_map["Oracle ESP (All)"] = "Wallhack (Tous)";
    level.maxix_fr_map["Constant UAV / VSAT"] = "Radar UAV / VSAT";
    level.maxix_fr_map["One-Shot Kill"] = "1-Tir Mortel";
    level.maxix_fr_map["Kill Aura (220u)"] = "Aura Mortelle";
    level.maxix_fr_map["SUPER SOLDIER (ALL)"] = "SUPER SOLDAT (TOUT)";
    level.maxix_fr_map["Invisibility"] = "Invisibilite";
    level.maxix_fr_map["No Target (Bots)"] = "Invisible Bots";
    level.maxix_fr_map["Exo Jetpack"] = "Jetpack Exo";
    level.maxix_fr_map["Multi-Jump"] = "Multi-Saut";
    level.maxix_fr_map["Moon Gravity"] = "Gravite Lunaire";
    level.maxix_fr_map["Spawn Clone"] = "Creer Clone";
    level.maxix_fr_map["All Specialist Perks"] = "Tous les Atouts";
    level.maxix_fr_map["Instant Respawn"] = "Reapparition";
    level.maxix_fr_map["Restore Powers"] = "Restaurer Pouvoirs";
    level.maxix_fr_map["Super Jump >"] = "Super Saut >";
    level.maxix_fr_map["Speed Control >"] = "Vitesse >";
    level.maxix_fr_map["Gravity Control >"] = "Gravite >";
    level.maxix_fr_map["Teleport Tools >"] = "Teleportation >";
    level.maxix_fr_map["Move Perms >"] = "Permissions >";
    level.maxix_fr_map["Primary Info"] = "Info Principale";
    level.maxix_fr_map["Offhand Info"] = "Info Grenade";
    level.maxix_fr_map["Switch Primary"] = "Passer Princip.";
    level.maxix_fr_map["Next Primary"] = "Arme Suivante";
    level.maxix_fr_map["Prev Primary"] = "Arme Precedente";
    level.maxix_fr_map["Take Weapon"] = "Retirer Arme";
    level.maxix_fr_map["Start Ammo"] = "Munitions Depart";
    level.maxix_fr_map["Max Ammo"] = "Munitions Max";
    level.maxix_fr_map["Lock Switch"] = "Bloquer Change";
    level.maxix_fr_map["Unlock Switch"] = "Debloquer Change";
    level.maxix_fr_map["Weapon Stats >"] = "Stats Arme >";
    level.maxix_fr_map["Save Loadout"] = "Sauver Classe";
    level.maxix_fr_map["Restore Loadout"] = "Charger Classe";
    level.maxix_fr_map["Copy Player Loadout"] = "Copier Classe";
    level.maxix_fr_map["Start Ammo All"] = "Mun. Depart Tout";
    level.maxix_fr_map["Rainbow 10 Classes"] = "10 Classes RGB";
    level.maxix_fr_map["Cyber (^5/^6)"] = "Cyber (^5/^6)";
    level.maxix_fr_map["Unlock All Slots"] = "Debloquer Slots";
    level.maxix_fr_map["Default Names"] = "Noms Par Defaut";
    level.maxix_fr_map["Jump Height 60"] = "Saut Hauteur 60";
    level.maxix_fr_map["Jump Height 80"] = "Saut Hauteur 80";
    level.maxix_fr_map["Jump Height 120"] = "Saut Hauteur 120";
    level.maxix_fr_map["Jump Height 160"] = "Saut Hauteur 160";
    level.maxix_fr_map["CUSTOM JUMP EDITOR >"] = "EDITEUR SAUT >";
    level.maxix_fr_map["Restore Jump"] = "Restaurer Saut";
    level.maxix_fr_map["TP ALL To Me"] = "TP TOUS sur Moi";
    level.maxix_fr_map["God Mode ALL ON"] = "Dieu TOUS ON";
    level.maxix_fr_map["God Mode ALL OFF"] = "Dieu TOUS OFF";
    level.maxix_fr_map["Auto Heal ALL ON"] = "Soin TOUS ON";
    level.maxix_fr_map["Auto Heal ALL OFF"] = "Soin TOUS OFF";
    level.maxix_fr_map["Freeze ALL Players"] = "Geler TOUS";
    level.maxix_fr_map["Unfreeze ALL"] = "Degeler TOUS";
    level.maxix_fr_map["Restore ALL Players"] = "Restaurer TOUS";
    level.maxix_fr_map["Target God Mode"] = "Dieu Cible";
    level.maxix_fr_map["Target Auto Heal"] = "Soin Auto Cible";
    level.maxix_fr_map["Target Health 100"] = "Sante Cible 100";
    level.maxix_fr_map["Target Health 150"] = "Sante Cible 150";
    level.maxix_fr_map["Target Health 250"] = "Sante Cible 250";
    level.maxix_fr_map["Give Weapon Armory"] = "Donner Arme";
    level.maxix_fr_map["Restore Target"] = "Restaurer Cible";
    level.maxix_fr_map["Target Report"] = "Rapport Cible";
    level.maxix_fr_map["Cautious Mode"] = "Mode Prudent";
    level.maxix_fr_map["Prefer Melee"] = "Preferer Melee";
    level.maxix_fr_map["No Enemy Search"] = "Stop Recherche";
    level.maxix_fr_map["Path Traverse Wait"] = "Attente Trajet";
    level.maxix_fr_map["Grenade Objectives"] = "Grenades Obj.";
    level.maxix_fr_map["Goal: Guard Spot"] = "Garder Position";
    level.maxix_fr_map["ADVANCED AI >"] = "IA AVANCEE >";
    level.maxix_fr_map["Fast Restart"] = "Relance Rapide";
    level.maxix_fr_map["Full Map Restart"] = "Relance Map";
    level.maxix_fr_map["Match Rules >"] = "Regles Partie >";
    level.maxix_fr_map["Team Admin >"] = "Admin Equipes >";
    level.maxix_fr_map["Restore Limits"] = "Restaurer Lim.";
    level.maxix_fr_map["Slow-Mo 0.25x"] = "Ralenti 0.25x";
    level.maxix_fr_map["Slow-Mo 0.50x"] = "Ralenti 0.50x";
    level.maxix_fr_map["Normal 1.0x"] = "Vitesse 1.0x";
    level.maxix_fr_map["Turbo 1.5x"] = "Turbo 1.5x";
    level.maxix_fr_map["Turbo 2.0x"] = "Turbo 2.0x";
    level.maxix_fr_map["Unlimited Match"] = "Partie Illimitee";
    level.maxix_fr_map["TP Enemies To Me"] = "TP Ennemis Ici";
    level.maxix_fr_map["Freeze Enemies"] = "Geler Ennemis";
    level.maxix_fr_map["Give K.E.M. Nuke"] = "Donner Nuke KEM";
    level.maxix_fr_map["Map Teleports >"] = "Teleports Map >";
    level.maxix_fr_map["Bot Laboratory >"] = "Labo Bots >";
    level.maxix_fr_map["Entity Manager >"] = "Entites Map >";
    level.maxix_fr_map["Vehicle Manager >"] = "Vehicules >";
    level.maxix_fr_map["FX Effects Lab >"] = "Effets FX >";
    level.maxix_fr_map["FX / Audio >"] = "FX & Audio >";
    level.maxix_fr_map["Dvar Preset Lab >"] = "Labo Dvars >";
    level.maxix_fr_map["Dvar Explorer >"] = "Explor. Dvars >";
    level.maxix_fr_map["Debug & Diag >"] = "Debug & Diag >";
    level.maxix_fr_map["Restore All"] = "Tout Reinit.";
    level.maxix_fr_map["Return Position"] = "Retour Position";
    level.maxix_fr_map["TP Allies Spawn"] = "TP Spawn Allies";
    level.maxix_fr_map["TP Axis Spawn"] = "TP Spawn Axe";
    level.maxix_fr_map["TP Random Spawn"] = "TP Spawn Aleat.";
    level.maxix_fr_map["Profile Backup >"] = "Sauvegarde >";
    level.maxix_fr_map["CONFIRM UNLOCK ALL"] = "CONFIRMER UNLOCK";
    level.maxix_fr_map["Weapon Kills = 1000"] = "Kills Arme 1000";
    level.maxix_fr_map["Weapon Headshots 1000"] = "Tetes Arme 1000";
    level.maxix_fr_map["Weapon Hits = 1000"] = "Touches 1000";
    level.maxix_fr_map["Weapon Deaths = 0"] = "Morts Arme 0";
    level.maxix_fr_map["Weapon Details"] = "Details Arme";
    level.maxix_fr_map["Match Details"] = "Details Partie";
    level.maxix_fr_map["Loadout Details"] = "Details Classe";
    level.maxix_fr_map["Entity Counts"] = "Compteur Entites";
    level.maxix_fr_map["Force Sprint"] = "Sprint Force";
    level.maxix_fr_map["Disable Movement"] = "Bloquer Mouv.";
    level.maxix_fr_map["Disable Rotation"] = "Bloquer Rotat.";
    level.maxix_fr_map["Restore Bot Flags"] = "Restaurer Bots";
    level.maxix_fr_map["Restore Movement"] = "Restaurer Mouv.";
    level.maxix_fr_map["Rocket Gun (MAAWS)"] = "Arme Roquettes";
    level.maxix_fr_map["Grenade Gun (MK32)"] = "Arme Grenades MK32";
    level.maxix_fr_map["ProMod 1-Click Setup"] = "Pack ProMod 1-Clic";
    level.maxix_fr_map["Gun Forward (+1.5)"] = "Arme Avancee (+1.5)";
    level.maxix_fr_map["Gun Default (0)"] = "Arme Defaut (0)";
    level.maxix_fr_map["Pull Enemies Aim"] = "Attirer Ennemis";
}

/* --------------- PERMANENT PERSISTENCE (STATSGROUP_COMMON) ------------- */
// Shared with maxix_alien.gsc & maxix_ui/__init__.lua:
//   connectionIDChunkLow[0]  = 770000000 + lang*1000000 + mp_theme*10000 + alien_theme*100 + class_mode
//   connectionIDChunkHigh[0] = 780000000 + prestige_code*100000 + custom_rank
// Saved straight to disk by AlterWare `setPlayerDataInt` (LiveStorage_StatsWriteNeeded).

maxix_mp_theme_to_id(theme_name, is_rainbow)
{
    if (isDefined(is_rainbow) && is_rainbow) return 7;
    if (!isDefined(theme_name)) return 0;
    if (theme_name == "crimson") return 1;
    if (theme_name == "cyan") return 2;
    if (theme_name == "green") return 3;
    if (theme_name == "purple") return 4;
    if (theme_name == "gold") return 5;
    if (theme_name == "ice") return 6;
    if (theme_name == "rainbow") return 7;
    return 0;
}

maxix_mp_id_to_theme(tid)
{
    if (tid == 1) return "crimson";
    if (tid == 2) return "cyan";
    if (tid == 3) return "green";
    if (tid == 4) return "purple";
    if (tid == 5) return "gold";
    if (tid == 6) return "ice";
    if (tid == 7) return "rainbow";
    return "orange";
}

maxix_class_mode_to_id(mode)
{
    if (!isDefined(mode) || mode == "") return 0;
    if (mode == "rainbow") return 1;
    if (mode == "gold_red") return 2;
    if (mode == "cyber") return 3;
    if (mode == "red") return 4;
    if (mode == "green") return 5;
    if (mode == "yellow") return 6;
    if (mode == "cyan") return 7;
    if (mode == "purple") return 8;
    if (mode == "default") return 9;
    return 0;
}

maxix_id_to_class_mode(cid)
{
    if (cid == 1) return "rainbow";
    if (cid == 2) return "gold_red";
    if (cid == 3) return "cyber";
    if (cid == 4) return "red";
    if (cid == 5) return "green";
    if (cid == 6) return "yellow";
    if (cid == 7) return "cyan";
    if (cid == 8) return "purple";
    if (cid == 9) return "default";
    return "";
}

maxix_load_persistent_prefs()
{
    low = self getCommonPlayerData("connectionIDChunkLow", 0);
    if (isDefined(low) && low >= 770000000 && low < 780000000)
    {
        rem = low - 770000000;
        lang_id = int(rem / 1000000);
        rem = rem - (lang_id * 1000000);
        mp_tid = int(rem / 10000);
        rem = rem - (mp_tid * 10000);
        al_tid = int(rem / 100);
        cls_id = rem - (al_tid * 100);

        self.maxix_saved_alien_tid = al_tid;
        if (lang_id == 1) self.maxix_lang = "fr";
        else self.maxix_lang = "en";

        if (mp_tid == 7)
        {
            self.maxix_menu_theme = "orange";
            self.maxix_theme_rainbow_active = true;
        }
        else
        {
            self.maxix_menu_theme = maxix_mp_id_to_theme(mp_tid);
            self.maxix_theme_rainbow_active = false;
        }

        cls_mode = maxix_id_to_class_mode(cls_id);
        self.maxix_saved_class_mode = cls_mode;
        SetDvar("maxix_lang", self.maxix_lang);
        SetDvar("maxix_menu_theme", self.maxix_menu_theme);
        if (self.maxix_theme_rainbow_active) SetDvar("maxix_menu_rainbow", 1);
        else SetDvar("maxix_menu_rainbow", 0);
        if (cls_mode != "") SetDvar("maxix_class_mode", cls_mode);
    }
    else
    {
        saved_lang = getDvar("maxix_lang");
        if (isDefined(saved_lang) && saved_lang == "fr") self.maxix_lang = "fr";
        else self.maxix_lang = "en";

        saved_theme = getDvar("maxix_menu_theme");
        if (isDefined(saved_theme) && saved_theme != "") self.maxix_menu_theme = saved_theme;
        else self.maxix_menu_theme = "orange";
        self.maxix_theme_rainbow_active = (getDvarInt("maxix_menu_rainbow") == 1);
        self.maxix_saved_class_mode = getDvar("maxix_class_mode");
    }

    high = self getCommonPlayerData("connectionIDChunkHigh", 0);
    if (isDefined(high) && high >= 780000000 && high < 790000000)
    {
        rem = high - 780000000;
        prest_code = int(rem / 100000);
        cust_rank = rem - (prest_code * 100000);

        if (cust_rank > 60)
        {
            self.maxix_visual_rank_value = cust_rank;
            self.maxix_custom_rank_value = cust_rank;
            SetDvar("maxix_custom_rank", cust_rank);
        }
        else
        {
            SetDvar("maxix_custom_rank", 0);
        }
        if (prest_code > 0)
        {
            self.maxix_visual_prestige_value = prest_code - 1;
            self.maxix_custom_prestige_value = prest_code - 1;
            SetDvar("maxix_custom_prestige", prest_code - 1);
        }
    }
    else
    {
        saved_custom_rank = getDvarInt("maxix_custom_rank");
        if (saved_custom_rank > 0)
        {
            self.maxix_visual_rank_value = saved_custom_rank;
            self.maxix_custom_rank_value = saved_custom_rank;
        }
        saved_custom_prestige = getDvarInt("maxix_custom_prestige");
        if (saved_custom_prestige > 0)
        {
            self.maxix_visual_prestige_value = saved_custom_prestige;
            self.maxix_custom_prestige_value = saved_custom_prestige;
        }
    }
}

maxix_save_persistent_prefs()
{
    if (!self isHost()) return;

    al_tid = 0;
    cls_id = maxix_class_mode_to_id(self.maxix_saved_class_mode);
    low = self getCommonPlayerData("connectionIDChunkLow", 0);
    if (isDefined(low) && low >= 770000000 && low < 780000000)
    {
        rem = low - 770000000;
        old_l = int(rem / 1000000);
        rem = rem - (old_l * 1000000);
        old_m = int(rem / 10000);
        rem = rem - (old_m * 10000);
        al_tid = int(rem / 100);
        old_c = rem - (al_tid * 100);
        if (cls_id == 0 && old_c > 0 && (!isDefined(self.maxix_saved_class_mode) || self.maxix_saved_class_mode == ""))
            cls_id = old_c;
    }
    else if (isDefined(self.maxix_saved_alien_tid))
    {
        al_tid = self.maxix_saved_alien_tid;
    }

    lang_id = 0;
    if (isDefined(self.maxix_lang) && self.maxix_lang == "fr") lang_id = 1;
    mp_tid = maxix_mp_theme_to_id(self.maxix_menu_theme, self.maxix_theme_rainbow_active);

    packed_low = 770000000 + (lang_id * 1000000) + (mp_tid * 10000) + (al_tid * 100) + cls_id;

    cust_rank = 0;
    if (isDefined(self.maxix_visual_rank_value) && self.maxix_visual_rank_value > 60)
        cust_rank = self.maxix_visual_rank_value;
    else if (getDvarInt("maxix_custom_rank") > 60)
        cust_rank = getDvarInt("maxix_custom_rank");
    if (cust_rank > 99999) cust_rank = 99999;

    prest_code = 0;
    if (isDefined(self.maxix_visual_prestige_value) && self.maxix_visual_prestige_value >= 0)
    {
        pv = self.maxix_visual_prestige_value;
        if (pv > 98) pv = 98;
        prest_code = pv + 1;
    }

    packed_high = 780000000 + (prest_code * 100000) + cust_rank;

    self setCommonPlayerData("connectionIDChunkLow", 0, packed_low);
    self setCommonPlayerData("connectionIDChunkHigh", 0, packed_high);
    executecommand("setPlayerDataInt connectionIDChunkLow 0 " + packed_low);
    executecommand("setPlayerDataInt connectionIDChunkHigh 0 " + packed_high);

    SetDvar("maxix_lang", self.maxix_lang);
    SetDvar("maxix_menu_theme", self.maxix_menu_theme);
    executecommand("seta maxix_lang \"" + self.maxix_lang + "\"");
    executecommand("seta maxix_menu_theme \"" + self.maxix_menu_theme + "\"");
    if (self.maxix_theme_rainbow_active)
    {
        SetDvar("maxix_menu_rainbow", 1);
        executecommand("seta maxix_menu_rainbow \"1\"");
    }
    else
    {
        SetDvar("maxix_menu_rainbow", 0);
        executecommand("seta maxix_menu_rainbow \"0\"");
    }
    executecommand("seta maxix_custom_rank \"" + cust_rank + "\"");
    if (isDefined(self.maxix_saved_class_mode) && self.maxix_saved_class_mode != "")
        executecommand("seta maxix_class_mode \"" + self.maxix_saved_class_mode + "\"");
}


/* --------------------- HUD CLIP + BONUS MP ENGINES --------------------- */

maxix_clip_label(s, max_len)
{
    if (!isDefined(s)) return "";
    if (s.size <= max_len) return s;
    return GetSubStr(s, 0, max_len - 2) + "..";
}

maxix_quick_rank999_prestige10()
{
    self maxix_set_profile_prestige(10);
    self maxix_set_profile_rank(999);
    self iPrintLn("^5[MAXIX ACCOUNT]^7 Rank ^3999^7 + Prestige ^310^7 applied & permanently saved!");
}

maxix_toggle_norecoil()
{
    self.maxix_norecoil_active = !self.maxix_norecoil_active;
    if (self.maxix_norecoil_active)
    {
        self Player_RecoilScaleOn(0);
        self SetSpreadOverride(1);
        self iPrintLn("^5[MAXIX WEAPON]^7 No Recoil & No Spread ON!");
    }
    else
    {
        self Player_RecoilScaleOff();
        self ResetSpreadOverride();
        self iPrintLn("^5[MAXIX WEAPON]^7 No Recoil & No Spread OFF.");
    }
}

maxix_toggle_killaura()
{
    if (self.maxix_killaura_active)
    {
        self.maxix_killaura_active = false;
        self notify("maxix_stop_killaura");
        self iPrintLn("^5[MAXIX COMBAT]^7 Kill Aura OFF.");
        return;
    }
    self.maxix_killaura_active = true;
    self thread maxix_killaura_loop();
    self iPrintLn("^5[MAXIX COMBAT]^7 Kill Aura ON (auto-eliminates enemies within 220u)!");
}

maxix_killaura_loop()
{
    self endon("disconnect");
    self endon("maxix_stop_killaura");
    level endon("game_ended");

    for (;;)
    {
        if (isAlive(self) && isDefined(level.players))
        {
            for (i = 0; i < level.players.size; i++)
            {
                p = level.players[i];
                if (!isDefined(p) || p == self || !isAlive(p)) continue;
                if (level.teamBased && isDefined(self.team) && isDefined(p.team) && p.team == self.team) continue;
                if (Distance(self.origin, p.origin) <= 220)
                    p DoDamage(9999, p.origin, self, self);
            }
        }
        wait 0.20;
    }
}


maxix_toggle_rocket_gun()
{
    if (self.maxix_rocket_gun_active)
    {
        self.maxix_rocket_gun_active = false;
        self notify("maxix_stop_rocket_gun");
        self iPrintLn("^5[MAXIX WEAPON]^7 MAAWS Rocket Gun OFF.");
        return;
    }
    if (self.maxix_grenade_gun_active) self maxix_toggle_grenade_gun();
    self.maxix_rocket_gun_active = true;
    self thread maxix_magic_bullet_loop("iw6_maaws_mp", "maxix_stop_rocket_gun");
    self iPrintLn("^5[MAXIX WEAPON]^7 MAAWS Rocket Gun ON!");
}

maxix_toggle_grenade_gun()
{
    if (self.maxix_grenade_gun_active)
    {
        self.maxix_grenade_gun_active = false;
        self notify("maxix_stop_grenade_gun");
        self iPrintLn("^5[MAXIX WEAPON]^7 MK32 Grenade Gun OFF.");
        return;
    }
    if (self.maxix_rocket_gun_active) self maxix_toggle_rocket_gun();
    self.maxix_grenade_gun_active = true;
    self thread maxix_magic_bullet_loop("iw6_mk32_mp", "maxix_stop_grenade_gun");
    self iPrintLn("^5[MAXIX WEAPON]^7 MK32 Grenade Gun ON!");
}

maxix_magic_bullet_loop(proj_name, stop_notify)
{
    self endon("disconnect");
    self endon(stop_notify);
    level endon("game_ended");

    for (;;)
    {
        self waittill("weapon_fired");
        if (!isAlive(self) || self.maxix_menu_open) continue;
        eye = self getEye();
        if (!isDefined(eye)) eye = self.origin + (0, 0, 56);
        fwd = AnglesToForward(self GetPlayerAngles());
        start_pos = eye + (fwd * 32);
        end_pos = eye + (fwd * 8000);
        tr = BulletTrace(start_pos, end_pos, true, self);
        dest = end_pos;
        if (isDefined(tr) && isDefined(tr["position"])) dest = tr["position"];
        MagicBullet(proj_name, start_pos, dest, self);
    }
}

maxix_apply_promod_setup()
{
    self maxix_set_fov_preset(110);
    setDvar("cg_gun_x", "1.5");
    setDvar("cg_laserForceOn", 1);
    self.maxix_laser_active = true;
    if (!self.maxix_norecoil_active) self maxix_toggle_norecoil();
    self iPrintLn("^5[MAXIX PROMOD]^7 ProMod 1-Click active (FOV 110 + Gun +1.5 + Laser + No Recoil)!");
}

maxix_pull_enemies_to_aim()
{
    if (!isDefined(level.players)) return;
    eye = self getEye();
    if (!isDefined(eye)) eye = self.origin + (0, 0, 56);
    fwd = AnglesToForward(self GetPlayerAngles());
    tr = BulletTrace(eye, eye + (fwd * 4000), false, self);
    dest = self.origin + (fwd * 180) + (0, 0, 12);
    if (isDefined(tr) && isDefined(tr["position"])) dest = tr["position"] + (0, 0, 14);

    moved = 0;
    foreach (target in level.players)
    {
        if (!self maxix_is_enemy_player(target) || !isAlive(target)) continue;
        target SetOrigin(dest + ((moved % 3) * 32, int(moved / 3) * 32, 0));
        target SetVelocity((0, 0, 0));
        moved++;
    }
    self iPrintLn("^5[MAXIX MATCH]^7 Pulled " + moved + " enemies to crosshair!");
}
