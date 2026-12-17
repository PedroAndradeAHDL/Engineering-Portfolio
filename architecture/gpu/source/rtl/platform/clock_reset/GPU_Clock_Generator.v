`timescale 1ns/1ps
// V5.4.3: PLL de memoria (c4 TX, c1 externo, c0 RX) e PLL GPU/VGA.
// Mesma referencia CLOCK_50, sem PLL em cascata. RX e TX com fases independentes.
module GPU_Clock_Generator
    (
        input inclk0,
        input reset_n,
        output c0,
        output c1,
        output c2,
        output c3,
        output c4,
        output rx_clk,
        output locked
    );
`ifdef FPGA_HARDWARE
        wire [4:0] pll_clks, gpu_clks;
        wire mem_locked, gpu_locked;
        altpll u_altpll
            (
                .inclk({1'b0, inclk0}), .areset(!reset_n),
                .clk(pll_clks), .locked(mem_locked)
            );
        altpll u_gpu_pll
            (
                .inclk({1'b0, inclk0}), .areset(!reset_n),
                .clk(gpu_clks), .locked(gpu_locked)
            );
        assign c0 = gpu_clks[0];
        assign c1 = pll_clks[1];
        assign c2 = gpu_clks[2];
        assign c3 = gpu_clks[3];
        assign c4 = pll_clks[4];
        assign rx_clk = pll_clks[0];
        assign locked = mem_locked && gpu_locked;
        defparam
            u_altpll.operation_mode = "NORMAL",
            u_altpll.pll_type = "AUTO",
            u_altpll.compensate_clock = "CLK0",
            u_altpll.inclk0_input_frequency = 20000,
            u_altpll.clk0_multiply_by = 11,
            u_altpll.clk0_divide_by = 5,
            u_altpll.clk0_duty_cycle = 50,
            u_altpll.clk0_phase_shift = "7500",
            u_altpll.clk1_multiply_by = 11,
            u_altpll.clk1_divide_by = 5,
            u_altpll.clk1_duty_cycle = 50,
            u_altpll.clk1_phase_shift = "8409",
            u_altpll.clk4_multiply_by = 11,
            u_altpll.clk4_divide_by = 5,
            u_altpll.clk4_duty_cycle = 50,
            u_altpll.clk4_phase_shift = "0",
            u_altpll.intended_device_family = "Cyclone IV GX",
            u_gpu_pll.operation_mode = "NORMAL",
            u_gpu_pll.pll_type = "AUTO",
            u_gpu_pll.compensate_clock = "CLK0",
            u_gpu_pll.inclk0_input_frequency = 20000,
            u_gpu_pll.clk0_multiply_by = 6,
            u_gpu_pll.clk0_divide_by = 5,
            u_gpu_pll.clk0_duty_cycle = 50,
            u_gpu_pll.clk0_phase_shift = "0",
            u_gpu_pll.clk2_multiply_by = 4,
            u_gpu_pll.clk2_divide_by = 5,
            u_gpu_pll.clk2_duty_cycle = 50,
            u_gpu_pll.clk2_phase_shift = "0",
            u_gpu_pll.clk3_multiply_by = 4,
            u_gpu_pll.clk3_divide_by = 5,
            u_gpu_pll.clk3_duty_cycle = 50,
            u_gpu_pll.clk3_phase_shift = "12500",
            u_gpu_pll.intended_device_family = "Cyclone IV GX";
`else
        // Modelo funcional: frequencias/fases, sem simular jitter nem lock real.
        reg sim_gpu_clk;
        reg sim_vga_clk;
        reg sim_mem_clk;
        reg sim_ssram_clk;
        reg sim_rx_clk;
        reg sim_locked;
        reg [5:0] lock_count;
        assign c0 = sim_gpu_clk;
        assign c1 = sim_ssram_clk;
        assign c2 = sim_vga_clk;
        assign c3 = ~sim_vga_clk;
        assign c4 = sim_mem_clk;
        assign rx_clk = sim_rx_clk;
        assign locked = sim_locked;
        initial
            begin
                sim_gpu_clk = 1'b0;
                sim_vga_clk = 1'b0;
                sim_mem_clk = 1'b0;
                sim_locked = 1'b0;
                lock_count = 6'd0;
            end
        always #8.333 sim_gpu_clk = ~sim_gpu_clk;  // 60 MHz (1 ps rounding)
        always #12.500 sim_vga_clk = ~sim_vga_clk;  // 40 MHz
        always #4.545 sim_mem_clk = ~sim_mem_clk;  // 110 MHz
        initial
            begin
                sim_ssram_clk = 1'b0;
                #8.409;
                forever #4.545 sim_ssram_clk = ~sim_ssram_clk;
            end
        initial
            begin
                sim_rx_clk = 1'b0;
                #7.500;
                forever #4.545 sim_rx_clk = ~sim_rx_clk;
            end
        always @(posedge inclk0 or negedge reset_n)
            begin
                if (!reset_n)
                    begin
                        sim_locked <= 1'b0;
                        lock_count <= 6'd0;
                    end
                else if (lock_count < 6'd31)
                    begin
                        lock_count <= lock_count + 6'd1;
                    end
                else
                    begin
                        sim_locked <= 1'b1;
                    end
            end
`endif
endmodule
