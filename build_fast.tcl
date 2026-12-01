# In Vivado, cancel the current run first, then source this file.
set build_root [file dirname [file normalize [info script]]]
foreach build_run {synth_1 impl_1} {
    if {[llength [get_runs -quiet $build_run]] != 1} {
        error "Expected run $build_run in the open project."
    }
    if {[string match -nocase *running* [get_property STATUS [get_runs $build_run]]]} {
        error "Cancel the running build and wait for it to stop, then source build_fast.tcl again."
    }
}
# Source a bare filename: Vivado's source wrapper can split substituted paths
# containing spaces. Restore the caller's directory even when setup fails.
set build_saved_dir [pwd]
cd $build_root
set build_setup_status [catch {source add_sources.tcl} build_setup_result build_setup_options]
cd $build_saved_dir
if {$build_setup_status} {
    return -options $build_setup_options $build_setup_result
}
catch {close_design}
reset_run synth_1

# Trade implementation effort for runtime, retaining the real 100 MHz clock.
# Do not use Flow_Quick, false paths or relaxed clocks to hide timing problems.
set_property strategy Flow_RuntimeOptimized [get_runs impl_1]
foreach build_run {synth_1 impl_1} {
    set build_properties [list_property [get_runs $build_run]]
    if {[lsearch -exact $build_properties INCREMENTAL_CHECKPOINT] >= 0} {
        set_property INCREMENTAL_CHECKPOINT {} [get_runs $build_run]
    }
    if {[lsearch -exact $build_properties AUTO_INCREMENTAL_CHECKPOINT] >= 0} {
        set_property AUTO_INCREMENTAL_CHECKPOINT 0 [get_runs $build_run]
    }
}
set_property STEPS.ROUTE_DESIGN.TCL.POST [file join $build_root report_build.tcl] [get_runs impl_1]
launch_runs impl_1 -to_step write_bitstream -jobs 2
puts "Build launched with Flow_RuntimeOptimized."
puts "After completion, inspect street_fighter_timing.rpt and street_fighter_utilization.rpt in the impl_1 run directory."
