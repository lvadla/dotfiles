lazygit-sidepanel-wider() {
    _lazygit_sidepanel_step 0.10
}

lazygit-sidepanel-narrower() {
    _lazygit_sidepanel_step -0.10
}

_lazygit_sidepanel_step() {
    local config_dir
    config_dir=$(lazygit --print-config-dir) || return
    STEP="$1" perl -i -p "$config_dir/adjust-sidepanel-width.pl" "$config_dir/config.yml"
}
