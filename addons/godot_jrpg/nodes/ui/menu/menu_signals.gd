class_name MenuSignals extends Resource

# --- Open menus ---
signal open_menu_items_emitted
signal open_menu_skills_emitted
signal open_menu_equip_emitted
signal open_menu_status_emitted
signal open_menu_save_emitted

# --- Player menu ---
signal menu_player_selected(player: Player)

# --- Save menu ---
signal save_old_file_emitted
signal save_new_file_emitted

# --- Skills menu ---
signal skill_clicked
signal skill_changed
signal menu_skills_player_selected(player: Player)
