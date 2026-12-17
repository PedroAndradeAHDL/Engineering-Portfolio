# V5.4.1 -- constraints applied DURING fitting, not only post-fit.
# Same SDC for full GPU and minimal SSRAM_PHY_TEST.
# Board delay assumption (NOT characterized): clock and data traces 0..1 ns,
# additional independent 0.5 ns margin. ISSI -200 Rev Q page 17.
# TX uses memory PLL c4 rising edge, RX memory PLL c0 rising edge, c1 external.
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_pll_clocks
set mem_c1 {}
foreach_in_collection c [get_clocks *] {
    set n [get_clock_info $c -name]
    if {[regexp {\|u_altpll\|.*\|clk\[1\]$} $n]} {lappend mem_c1 $n}
}
if {[llength $mem_c1] != 1} {error "SSRAM: PLL c1 not uniquely found: $mem_c1"}
set mem_source [get_pins [list [lindex $mem_c1 0]]]
if {[get_collection_size $mem_source] != 1} {error "SSRAM: PLL c1 pin missing"}
create_generated_clock -name SSRAM_CLK_PAD -source $mem_source -divide_by 1 [get_ports {SSRAM_CLK}]
derive_clock_uncertainty
set mem_tx {SSRAM0_CE_N SSRAM1_CE_N SSRAM_ADSC_N SSRAM_WE_N SSRAM_OE_N SSRAM_ADV_N}
for {set i 2} {$i<=20} {incr i} {lappend mem_tx [format {FS_ADDR[%d]} $i]}
for {set i 0} {$i<4} {incr i} {lappend mem_tx [format {SSRAM_BE[%d]} $i]}
set mem_dq {}
for {set i 0} {$i<32} {incr i} {lappend mem_dq [format {FS_DQ[%d]} $i]}
set mem_tx_ports [get_ports [concat $mem_tx $mem_dq]]
set mem_rx_ports [get_ports $mem_dq]
if {[get_collection_size $mem_tx_ports] != 61 || [get_collection_size $mem_rx_ports] != 32} {error "SSRAM: IO port coverage mismatch"}
# TX: 1.4+1+0.5 / -0.4-1-0.5. OE async is constrained conservatively
# for control scheduling, not claimed as a synchronous SRAM setup spec.
set_output_delay -clock SSRAM_CLK_PAD -max 2.900 $mem_tx_ports
set_output_delay -clock SSRAM_CLK_PAD -min -1.900 $mem_tx_ports
# RX: 3.1+1+1+0.5 / 1.5-0.5.
set_input_delay -clock SSRAM_CLK_PAD -max 5.600 $mem_rx_ports
set_input_delay -clock SSRAM_CLK_PAD -min 1.000 $mem_rx_ports
# No broad false paths. Shared Flash access is handled by protocol wait cycles;
# SSRAM constraints conservatively cover the same physical FFs. VGA/KEY/Flash
# asynchronous device timing and electrical contention are NOT signed off here.

# V542: common asynchronous reset is permitted to enter ONLY reset-release
# synchronizers. Their downstream registered release and all D inputs remain timed.
# Intel DCFIFO write_aclr_synch/read_aclr_synch are ON.
set reset_clear_count 0
foreach_in_collection p [get_pins -hierarchical *] {
    set pn [get_pin_info $p -name]
    if {[regexp {\|(wr_release|rd_release|sync_ff)\[[0-9]+\]\|clrn$} $pn] ||
        [regexp {\|u_fifo\|.*\|(wraclr|rdaclr)\|[^|]+\|clrn$} $pn]} {
        set_false_path -to $p
        incr reset_clear_count
        puts "ASYNC RESET SYNC CLEAR ONLY: $pn"
    }
}
puts "RESET_SYNC_CLEAR_COUNT=$reset_clear_count"
# If tool naming differs, do not silently mask other paths: STA may fail.

# V560: two single-bit level CDCs (two flop chains in RTL). Only the
# asynchronous source-to-first-D path is exempted; meta-to-sync remains timed.
# Minimal PHY project has neither chain; no wildcard clock-domain cut.
set video_cdc_count 0
foreach {src dst} { {*|VGA_FIFO_Controller:u_vga|flush_request} {*|SSRAM_Framebuffer_Engine:u_engine|flush_meta} {*|SSRAM_Framebuffer_Engine:u_engine|front_valid} {*|VGA_FIFO_Controller:u_vga|front_valid_meta} } {
    set a [get_registers -nowarn $src]
    set b [get_registers -nowarn $dst]
    if {[get_collection_size $a]==1 && [get_collection_size $b]==1} {
        set_false_path -from $a -to $b
        incr video_cdc_count
    } elseif {[get_collection_size $a]!=0 || [get_collection_size $b]!=0} {
        error "VIDEO CDC ambiguous or missing: $src -> $dst"
    }
}
puts "VIDEO_CDC_FIRST_STAGE_COUNT=$video_cdc_count"


# V570.1: explicit single-bit CDC protocols; only source -> first-stage D.
# boot_done is a sticky level; swap_ack_toggle changes once per accepted swap.
# V590 FIX02: swap_ack_toggle and front_bank are preserved separately.
# Constrain only the actual swap acknowledgement source, not the front-bank state.
# Do not cut the meta->sync path or any complete clock domains.
set boot_swap_cdc_count 0
foreach spec {
    {BOOT {Scene_Render_System:u_demo|Asset_System:Gen_BootSystem.u_boot_system|Asset_Bootloader:u_boot|boot_done} {Scene_Render_System:u_demo|Asset_System:Gen_BootSystem.u_boot_system|g_boot_cdc.done_meta} {Scene_Render_System:u_demo|Asset_System:Gen_BootSystem.u_boot_system|g_boot_cdc.done_sync}}
    {SWAP {Scene_Render_System:u_demo|GPU:u_gpu|SSRAM_Framebuffer_System:u_external_video|SSRAM_Framebuffer_Engine:u_engine|swap_ack_toggle} {Scene_Render_System:u_demo|GPU:u_gpu|SSRAM_Framebuffer_System:u_external_video|Framebuffer_Write_Port:u_gpu_fb_port|ack_meta} {Scene_Render_System:u_demo|GPU:u_gpu|SSRAM_Framebuffer_System:u_external_video|Framebuffer_Write_Port:u_gpu_fb_port|ack_sync}}
} {
    lassign $spec label src dst sync
    set a [get_registers -nowarn $src]
    set b [get_registers -nowarn [list $dst]]
    set na [get_collection_size $a]
    set nb [get_collection_size $b]
    if {$na==0 && $nb==0} {continue}
    if {$nb!=1 || $na!=1} {
        error "BOOT/SWAP CDC ambiguous or missing: $label $na -> $nb"
    }
    set_false_path -from $a -to $b
    incr boot_swap_cdc_count
    puts "BOOT/SWAP CDC FIRST STAGE ONLY: $label ($na source names) -> $dst"
}
puts "BOOT_SWAP_CDC_FIRST_STAGE_COUNT=$boot_swap_cdc_count"

# V510: SW17 is a mechanical asynchronous input. Only its first D is exempt.
set prof_sw [get_ports SW17]
set prof_meta [get_registers -nowarn {*VGA_HUD:u_vga_hud|profile_meta}]
if {[get_collection_size $prof_sw]!=1 || [get_collection_size $prof_meta]!=1} {
    error "Profiler SW17 CDC endpoint missing/ambiguous"
}
set_false_path -from $prof_sw -to $prof_meta
puts "PROFILE_SW17_FIRST_STAGE_COUNT=1"

# V517: only the asynchronous first-stage D is exempt.
set bench_sw [get_ports SW16]
set bench_meta [get_registers -nowarn {*Boot_Mode_Select:u_boot_mode|mode_meta}]
if {[get_collection_size $bench_sw]!=1 || [get_collection_size $bench_meta]!=1} {error "SW16 CDC endpoint missing/ambiguous"}
set_false_path -from $bench_sw -to $bench_meta
puts "BENCH_SW16_FIRST_STAGE_COUNT=1"
