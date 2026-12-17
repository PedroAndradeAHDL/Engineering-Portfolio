`timescale 1ns/1ps
module Button_ShortLong_TB;

    reg clk30;
    reg clk40;
    reg clk60;
    reg pll_locked;
    reg key3_n;
    wire axis_pulse;
    wire long_reset;
    wire reset_async_n;
    wire reset_gpu_n;
    wire reset_vga_n;
    wire reset_mem_n;
    integer axis_count;
    integer reset_count;
    reg prev_reset;

    // Reduzimos o limiar SOMENTE no testbench para ser rapido.
    Button_ShortLong #(.LONG_PRESS_CYCLES(25)) dut
    (
        .clk(clk30), .rst_n(pll_locked), .button_n(key3_n),
        .short_pulse(axis_pulse), .long_reset_hold(long_reset)
    );
    assign reset_async_n = pll_locked && !long_reset;

    Reset_Synchronizer u_gpu
    (
        .clk(clk30), .rst_n_async(reset_async_n), .rst_n(reset_gpu_n)
    );
    Reset_Synchronizer u_vga
    (
        .clk(clk40), .rst_n_async(reset_async_n), .rst_n(reset_vga_n)
    );
    Reset_Synchronizer u_mem
    (
        .clk(clk60), .rst_n_async(reset_async_n), .rst_n(reset_mem_n)
    );

    initial clk30 = 1'b0;
    always #5 clk30 = !clk30;
    initial clk40 = 1'b0;
    always #3.75 clk40 = !clk40;
    initial clk60 = 1'b0;
    always #2.5 clk60 = !clk60;

    always @(posedge clk30)
    begin
        if (pll_locked)
        begin
            if (axis_pulse)
                axis_count = axis_count + 1;
            if (prev_reset && !reset_async_n)
                reset_count = reset_count + 1;
            prev_reset = reset_async_n;
        end
        else
            prev_reset = 1'b0;
    end

    task clocks30;
        input integer n;
        integer j;
        begin
            for (j=0; j<n; j=j+1)
                @(negedge clk30);
        end
    endtask

    task must;
        input condition;
        input [255:0] desc;
        begin
            if (!condition)
            begin
                $display("FAIL_KEY3 %s axis=%0d reset=%0d long=%b gpu=%b vga=%b mem=%b",
                         desc,axis_count,reset_count,long_reset,reset_gpu_n,reset_vga_n,reset_mem_n);
                $stop;
            end
        end
    endtask

    task short_press;
        begin
            @(negedge clk30); key3_n = 1'b0;
            clocks30(8);
            must(!long_reset && reset_async_n && axis_count==0, "short press asserted reset or toggled early");
            @(negedge clk30); key3_n = 1'b1;
            clocks30(7);
            must(axis_count==1 && !long_reset && reset_async_n, "short release did not toggle exactly once");
        end
    endtask

    initial
    begin
        pll_locked = 1'b0;
        key3_n = 1'b1;
        axis_count = 0;
        reset_count = 0;
        prev_reset = 1'b0;
        clocks30(5);
        must(!reset_gpu_n && !reset_vga_n && !reset_mem_n, "reset before PLL lock");
        pll_locked = 1'b1;
        clocks30(7);
        must(reset_gpu_n && reset_vga_n && reset_mem_n, "startup reset release");
        short_press();
        must(reset_count==0, "short press erroneously caused reset");
        // Dois toques curtos consecutivos produzem exatamente dois pulsos.
        @(negedge clk30); key3_n=1'b0;
        clocks30(7);
        @(negedge clk30); key3_n=1'b1;
        clocks30(7);
        must(axis_count==2 && reset_count==0, "second short press");
        // Pressionamento longo: 1 reset, zero toggles adicionais.
        @(negedge clk30); key3_n=1'b0;
        clocks30(45);
        must(long_reset && !reset_async_n, "long press did not assert reset");
        must(!reset_gpu_n && !reset_vga_n && !reset_mem_n, "three clock domains not reset");
        must(axis_count==2, "long press generated axis toggle");
        clocks30(10);
        must(long_reset && axis_count==2, "long reset was not held");
        @(negedge clk30); key3_n=1'b1;
        clocks30(8);
        must(!long_reset && reset_async_n, "long reset did not release");
        must(reset_gpu_n && reset_vga_n && reset_mem_n, "three clock domains did not recover");
        must(axis_count==2, "long release generated spurious short pulse");
        // Depois do reset longo, o controle deve continuar funcionando.
        @(negedge clk30); key3_n=1'b0;
        clocks30(7);
        @(negedge clk30); key3_n=1'b1;
        clocks30(7);
        must(axis_count==3, "short press after long reset");
        $display("PASS_KEY3_SHORT_LONG axis_pulses=%0d domains=3 long_reset=PASS",axis_count);
        $stop;
    end
endmodule
