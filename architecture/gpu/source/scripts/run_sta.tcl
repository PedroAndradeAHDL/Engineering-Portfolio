# Post-fit certification of timing coverage at the requested frequency.
# Uses the actual SDC already used during Fitter. Does NOT recompile.
package require ::quartus::project
package require ::quartus::sta
if {[llength $argv]!=2} {error "Usage: quartus_sta -t run_sta.tcl PROJECT OUTDIR"}
lassign $argv project out
set out [file normalize $out]
file mkdir $out
set rows 0
set negative 0
set missing 0
proc bus {n lo hi} {
    set a {}; for {set i $lo} {$i<=$hi} {incr i} {lappend a [format {%s[%d]} $n $i]}; return $a
}
proc exact_ports {names} {
    set p [get_ports $names]
    if {[get_collection_size $p]!=[llength $names]} {error "Port coverage: $names"}; return $p
}
proc check_path {fd dir corner group pin type detail args} {
    global rows negative missing
    incr rows
    set paths [get_timing_paths -npaths 1 -$type {*}$args]
    if {[get_collection_size $paths]==0} {
        incr missing
        puts $fd "$corner,$group,$pin,$type,NO_PATH,,,,"
        return
    }
    foreach_in_collection p $paths {
        set slack [get_path_info $p -slack]
        if {![string is double -strict $slack]} {error "non-numeric slack $slack"}
        if {$slack<0} {incr negative}
        set from [get_node_info [get_path_info $p -from] -name]
        set to [get_node_info [get_path_info $p -to] -name]
        set rel [get_path_info $p -clock_relationship]
        puts $fd "$corner,$group,$pin,$type,OK,$slack,$rel,\"$from\",\"$to\""
    }
    if {$detail} {report_timing -$type -npaths 12 -nworst 1 -detail full_path -show_routing -file [file join $dir ${group}_${type}.rpt] {*}$args}
}

# V570.1: prove first-stage exceptions are effective and second stages remain timed.
proc check_boot_swap_cdc {fd dir corner} {
    foreach spec {
    {BOOT {Scene_Render_System:u_demo|Asset_System:Gen_BootSystem.u_boot_system|Asset_Bootloader:u_boot|boot_done} {Scene_Render_System:u_demo|Asset_System:Gen_BootSystem.u_boot_system|g_boot_cdc.done_meta} {Scene_Render_System:u_demo|Asset_System:Gen_BootSystem.u_boot_system|g_boot_cdc.done_sync}}
    {SWAP {Scene_Render_System:u_demo|GPU:u_gpu|SSRAM_Framebuffer_System:u_external_video|SSRAM_Framebuffer_Engine:u_engine|swap_ack_toggle} {Scene_Render_System:u_demo|GPU:u_gpu|SSRAM_Framebuffer_System:u_external_video|Framebuffer_Write_Port:u_gpu_fb_port|ack_meta} {Scene_Render_System:u_demo|GPU:u_gpu|SSRAM_Framebuffer_System:u_external_video|Framebuffer_Write_Port:u_gpu_fb_port|ack_sync}}
    } {
        lassign $spec label src dst sync
        set a [get_registers -nowarn $src]
        set b [get_registers -nowarn [list $dst]]
        set c [get_registers -nowarn [list $sync]]
        if {[get_collection_size $a]!=1 || [get_collection_size $b]!=1 || [get_collection_size $c]!=1} {
            error "BOOT/SWAP: cannot uniquely identify synchronizer $label (including second stage)"
        }
        foreach type {setup hold} {
            set exempt [get_timing_paths -$type -npaths 1 -from $a -to $b]
            if {[get_collection_size $exempt]!=0} {error "CDC $label first stage still timed ($type)"}
            set paths [get_timing_paths -$type -npaths 1 -from $b -to $c]
            if {[get_collection_size $paths]!=1} {error "CDC $label second stage not timed ($type)"}
            foreach_in_collection p $paths {
                set slack [get_path_info $p -slack]
                if {![string is double -strict $slack] || $slack<0} {error "CDC $label second stage violation: $slack"}
                puts $fd "$corner,$label,$type,0,$slack"
            }
            report_timing -$type -npaths 1 -detail full_path -from $b -to $c -file [file join $dir CDC_${label}_${type}.rpt]
        }
    }
    flush $fd
}

# SW17 is asynchronous; its two-stage synchronizer's internal path must be timed.
proc check_profile_switch {dir corner} {
    set b [get_registers -nowarn {*VGA_HUD:u_vga_hud|profile_meta}]
    set c [get_registers -nowarn {*VGA_HUD:u_vga_hud|profile_sync}]
    set a [get_ports SW17]
    if {[get_collection_size $a]!=1 || [get_collection_size $b]!=1 || [get_collection_size $c]!=1} {error "SW17 CDC endpoints missing/ambiguous"}
    foreach type {setup hold} {
        if {[get_collection_size [get_timing_paths -$type -npaths 1 -from $a -to $b]]!=0} {error "SW17 first stage not exempt"}
        set paths [get_timing_paths -$type -npaths 1 -from $b -to $c]
        if {[get_collection_size $paths]!=1} {error "SW17 second stage not timed"}
        foreach_in_collection p $paths {
            set slack [get_path_info $p -slack]
            if {![string is double -strict $slack] || $slack<0} {error "SW17 second stage violation $slack"}
        }
        report_timing -$type -npaths 1 -detail full_path -from $b -to $c -file [file join $dir CDC_SW17_${type}.rpt]
    }
    puts "PROFILE_SW17_SECOND_STAGE_PASS=$corner"
}

proc check_bench_switch {dir corner} {
    set b [get_registers -nowarn {*Boot_Mode_Select:u_boot_mode|mode_meta}]
    set c [get_registers -nowarn {*Boot_Mode_Select:u_boot_mode|mode_sync}]
    set a [get_ports SW16]
    if {[get_collection_size $a]!=1 || [get_collection_size $b]!=1 || [get_collection_size $c]!=1} {error "SW16 CDC endpoints missing/ambiguous"}
    foreach type {setup hold} {
        if {[get_collection_size [get_timing_paths -$type -npaths 1 -from $a -to $b]]!=0} {error "SW16 first stage not exempt"}
        set paths [get_timing_paths -$type -npaths 1 -from $b -to $c]
        if {[get_collection_size $paths]!=1} {error "SW16 second stage not timed"}
        foreach_in_collection p $paths {
            set slack [get_path_info $p -slack]
            if {![string is double -strict $slack] || $slack<0} {error "SW16 second stage violation $slack"}
        }
        report_timing -$type -npaths 1 -detail full_path -from $b -to $c -file [file join $dir CDC_SW16_${type}.rpt]
    }
    puts "BENCH_SW16_SECOND_STAGE_PASS=$corner"
}

proc run {} {
    global project out rows negative missing
    project_open $project -revision $project
    create_timing_netlist
    # Read project SDC AND HDL-embedded IP constraints, matching native STA.
    # DCFIFO first-stage Gray pointer exceptions are provided by Intel IP.
    read_sdc
    update_timing_netlist
    set ctrlname {}; set extname {}; set rxname {}; set slowname {}; set vganames {}
    foreach_in_collection c [get_clocks *] {
        set n [get_clock_info $c -name]
        if {[regexp {\|u_altpll\|.*\|clk\[4\]$} $n]} {lappend ctrlname $n}
        if {[regexp {\|u_altpll\|.*\|clk\[1\]$} $n]} {lappend extname $n}
        if {[regexp {\|u_altpll\|.*\|clk\[0\]$} $n]} {lappend rxname $n}
        if {[regexp {\|u_gpu_pll\|.*\|clk\[0\]$} $n]} {lappend slowname $n}
        if {[regexp {\|u_gpu_pll\|.*\|clk\[[23]\]$} $n]} {
            lappend vganames $n
            if {abs([get_clock_info $c -period]-25.000)>0.05} {error "Expected VGA clock 40 MHz"}
        }
    }
    if {$project eq "_GPU" && [llength $vganames]!=2} {error "VGA clock coverage $vganames"}
    if {[llength $ctrlname]!=1 || [llength $extname]!=1 || [llength $rxname]!=1 || [llength $slowname]!=1} {error "PLL clock coverage $ctrlname / $extname"}
    set ctrl [get_clocks $ctrlname]
    set ext [get_clocks $extname]
    set rx [get_clocks $rxname]
    set slow [get_clocks $slowname]
    set pad [get_clocks SSRAM_CLK_PAD]
    set target_period [expr {1000.0/110.0}]
    if {[get_collection_size $pad]!=1} {error "forwarded clock absent"}
    foreach col [list $ctrl $ext $pad $rx] {
        foreach_in_collection c $col {
            set period [get_clock_info $c -period]
            puts "CLOCK [get_clock_info $c -name] PERIOD=$period WAVEFORM=[get_clock_info $c -waveform]"
            if {abs($period-$target_period)>0.02} {error "Expected 110 MHz, got period $period"}
        }
    }
    # Verify actual synthesized PLL phase, not only requested defparam.
    set cw {};set ew {};set pw {};set rw {}
    foreach_in_collection c $ctrl {set cw [get_clock_info $c -waveform]}
    foreach_in_collection c $ext {set ew [get_clock_info $c -waveform]}
    foreach_in_collection c $pad {set pw [get_clock_info $c -waveform]}
    foreach_in_collection c $rx {set rw [get_clock_info $c -waveform]}
    foreach_in_collection c $slow {
        if {abs([get_clock_info $c -period]-(1000.0/60.0))>0.05} {error "Expected GPU clock 60 MHz"}
    }
    set shift [expr {fmod([lindex $ew 0]-[lindex $cw 0]+3*$target_period,$target_period)}]
    set rxshift [expr {fmod([lindex $rw 0]-[lindex $cw 0]+3*$target_period,$target_period)}]
    set high [expr {fmod([lindex $cw 1]-[lindex $cw 0]+3*$target_period,$target_period)}]
    set padshift [expr {fmod([lindex $pw 0]-[lindex $cw 0]+3*$target_period,$target_period)}]
    puts "ACTUAL_PHASE_NS=$shift RX_PHASE_NS=$rxshift CONTROLLER_HIGH_NS=$high PAD_PHASE_NS=$padshift"
    # Nominal TX->pad 8.409 ns, RX 7.500 ns. Check quantization,
    # edge ordering and forwarded clock; actual slacks below remain mandatory.
    set rx_interval [expr {$target_period+$rxshift-$shift}]
    puts "RX_INTERVAL_NS=$rx_interval"
    if {$shift<8.16 || $shift>8.65 || abs($rxshift-7.5)>0.25 || $rx_interval<7.65 || $rx_interval>8.75 || abs($padshift-$shift)>0.05 || abs($high-$target_period/2)>0.20} {error "PLL phase/duty outside SSRAM protocol budget"}
    set an [bus FS_ADDR 2 20]
    set dn [bus FS_DQ 0 31]
    set cn [concat {SSRAM0_CE_N SSRAM1_CE_N SSRAM_ADSC_N SSRAM_WE_N SSRAM_OE_N SSRAM_ADV_N} [bus SSRAM_BE 0 3]]
    set fd [open [file join $out caminhos.csv] w]
    puts $fd "corner,group,pin,check,status,slack_ns,relationship_ns,from,to"
    if {$project eq "_GPU"} {
        set cdcfd [open [file join $out cdc_second_stage.csv] w]
        puts $cdcfd "corner,chain,check,first_stage_timed_paths,second_stage_slack_ns"
    }
    foreach spec {{SLOW_85 slow 85} {SLOW_0 slow 0} {FAST_0 fast 0}} {
        lassign $spec corner model temp
        set_operating_conditions -model $model -temperature $temp -voltage 1200
        update_timing_netlist
        set dir [file join $out $corner]; file mkdir $dir
        if {$project eq "_GPU"} {check_boot_swap_cdc $cdcfd $dir $corner; check_profile_switch $dir $corner; check_bench_switch $dir $corner}
        report_clocks -file [file join $dir clocks.rpt]
        report_sdc -file [file join $dir applied_sdc.rpt]
        report_ucp -file [file join $dir unconstrained.rpt]
        report_clock_fmax_summary -file [file join $dir fmax.rpt]
        # Diagnostico adicional CDC. Nao mascara violacoes; ALL permanece obrigatorio.
        if {[catch {report_clock_transfers -file [file join $dir clock_transfers.rpt]} msg]} {
            puts "OPTIONAL_CLOCK_TRANSFERS: $msg"
        }
        foreach type {setup hold} {
            check_path $fd $dir $corner ALL ALL $type 1
            check_path $fd $dir $corner INTERNAL_MEM ALL $type 1 -from_clock $ctrl -to_clock $ctrl
            check_path $fd $dir $corner RX_TRANSFER ALL $type 1 -from_clock $rx -to_clock $ctrl
            check_path $fd $dir $corner SLOW_LOGIC ALL $type 1 -from_clock $slow -to_clock $slow
            foreach {group names} [list TX_ADDR $an TX_DQ $dn TX_CTRL $cn RX_DQ $dn] {
                set p [exact_ports $names]
                if {$group eq "RX_DQ"} {set args [list -from $p -to_clock $rx]} else {set args [list -from_clock $ctrl -to $p]}
                check_path $fd $dir $corner $group ALL $type 1 {*}$args
                foreach name $names {
                    set p [exact_ports [list $name]]
                    if {$group eq "RX_DQ"} {set args [list -from $p -to_clock $rx]} else {set args [list -from_clock $ctrl -to $p]}
                    check_path $fd $dir $corner $group $name $type 0 {*}$args
                }
            }
        }
        # Async reset release must also meet recovery/removal on timed paths.
        foreach type {recovery removal} {
            check_path $fd $dir $corner RESET_ALL ALL $type 1
        }
        flush $fd
    }
    close $fd
    if {$project eq "_GPU"} {close $cdcfd}
    delete_timing_netlist
    project_close
}
set rc 0
if {[catch {run} message opts]} {puts "FATAL $message";puts [dict get $opts -errorinfo];set rc 2;catch {delete_timing_netlist};catch {project_close}}
if {$rows!=612 || $negative!=0 || $missing!=0} {set rc 2}
# 606 setup/hold checks + 6 recovery/removal checks = 612.
set s [open [file join $out STATUS_TCL.txt] w]
puts $s "ROWS=$rows\nNEGATIVE=$negative\nMISSING=$missing\nEXIT=$rc\nCENARIO_PCB_HIPOTETICO_NAO_SIGNOFF_ELETRICO"
close $s
puts "ROWS=$rows NEGATIVE=$negative MISSING=$missing EXIT=$rc"
exit $rc
