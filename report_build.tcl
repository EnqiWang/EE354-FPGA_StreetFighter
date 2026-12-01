# Runs inside the implemented design after routing. Reports stay in impl_1.
report_timing_summary -report_unconstrained -file street_fighter_timing.rpt
report_utilization -file street_fighter_utilization.rpt
report_route_status -file street_fighter_routing.rpt
set build_worst_path [get_timing_paths -quiet -max_paths 1]
if {[llength $build_worst_path]} {
    set build_slack [get_property SLACK $build_worst_path]
    puts "Street Fighter worst setup slack: $build_slack ns"
    if {$build_slack < 0} {
        puts "WARNING: Timing is not met. Inspect street_fighter_timing.rpt before using this build."
    }
}
