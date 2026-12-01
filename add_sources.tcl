# Run in an open Vivado project: source /path/to/repo/add_sources.tcl
set sprite_root [file dirname [file normalize [info script]]]

# These pins target the user's Nexys A7-100T / Nexys 4 DDR, not a Virtex-7.
# Clear a conflicting board selection before changing the device.
set sprite_part xc7a100tcsg324-1
if {[get_property PART [current_project]] ne $sprite_part} {
    puts "Correcting project FPGA to $sprite_part (Nexys A7-100T / Nexys 4 DDR)."
    set_property board_part {} [current_project]
    set_property part $sprite_part [current_project]
}

set sprite_sources [list \
    [file join $sprite_root street_fighter_top.v] \
    [file join $sprite_root street_fighter_core.v] \
    [file join $sprite_root arena_video.v] \
    [file join $sprite_root fighter_sprites.v] \
    [file join $sprite_root assets chun_li.mem] \
    [file join $sprite_root assets chun_li_palette.mem]]
# Fail here instead of silently building fighters with empty artwork.
foreach sprite_source $sprite_sources {
    if {![file exists $sprite_source] || [file size $sprite_source] == 0} {
        error "Required source missing or empty: $sprite_source. Copy the entire project folder, including assets."
    }
}
# Replace old imported copies in the project so Vivado builds these revisions.
# remove_files only removes project references, never files from disk.
foreach sprite_source $sprite_sources {
    foreach sprite_old [get_files -quiet *[file tail $sprite_source]] {
        if {[file normalize $sprite_old] ne [file normalize $sprite_source]} {
            remove_files [list $sprite_old]
        }
    }
}
add_files -norecurse $sprite_sources
add_files -fileset constrs_1 -norecurse [list [file join $sprite_root fighter.xdc]]
foreach sprite_mem {chun_li.mem chun_li_palette.mem} {
    set_property file_type {Memory Initialization Files} [get_files *$sprite_mem]
}
set_property top top [current_fileset]
update_compile_order -fileset sources_1
puts "Project part: [get_property PART [current_project]]"
puts "Sprite ROMs: [get_files *chun_li*.mem]"
puts "Sources ready. Reset synthesis, then generate the bitstream again."
