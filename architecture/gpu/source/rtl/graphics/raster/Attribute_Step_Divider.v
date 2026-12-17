`timescale 1ns/1ps
// V08.5: divisor signed 84/67, dedicado a preparacao POR TRIANGULO.
// Quociente floor e resto euclidiano, inclusive para numerador negativo.
// V513: pula grupos de oito zeros a esquerda apos registrar |numerador|.
// 2 bits por ciclo, sem alterar quociente floor/resto euclidiano.
module Attribute_Step_Divider #(parameter integer VARIABLE_LATENCY=1, parameter integer NEGATE_INPUT=0)
    (
        input clk,
        input rst,
        input start,
        input signed [83:0] numerator,
        input [66:0] denominator,
        output reg signed [83:0] quotient,
        output reg [66:0] remainder,
        output busy,
        output reg done,
        output reg div_by_zero
    );
        reg running;
        reg finalizing;
        reg normalizing;
        reg negative;
        reg [5:0] cycles;
        reg [83:0] dividend_shift;
        reg [83:0] quotient_shift;
        reg [67:0] remainder_acc;
        reg [66:0] denominator_reg;

        // Coarse leading-zero normalization with disjoint one-hot enables.
        // The final group is 4 bits (84 is not a multiple of 8).
        wire [10:0] norm_select;
        assign norm_select[0]=(dividend_shift[83:76]!=8'd0);
        assign norm_select[1]=(dividend_shift[83:76]==8'd0) && (dividend_shift[75:68]!=8'd0);
        assign norm_select[2]=(dividend_shift[83:68]==16'd0) && (dividend_shift[67:60]!=8'd0);
        assign norm_select[3]=(dividend_shift[83:60]==24'd0) && (dividend_shift[59:52]!=8'd0);
        assign norm_select[4]=(dividend_shift[83:52]==32'd0) && (dividend_shift[51:44]!=8'd0);
        assign norm_select[5]=(dividend_shift[83:44]==40'd0) && (dividend_shift[43:36]!=8'd0);
        assign norm_select[6]=(dividend_shift[83:36]==48'd0) && (dividend_shift[35:28]!=8'd0);
        assign norm_select[7]=(dividend_shift[83:28]==56'd0) && (dividend_shift[27:20]!=8'd0);
        assign norm_select[8]=(dividend_shift[83:20]==64'd0) && (dividend_shift[19:12]!=8'd0);
        assign norm_select[9]=(dividend_shift[83:12]==72'd0) && (dividend_shift[11:4]!=8'd0);
        assign norm_select[10]=(dividend_shift[83:4]==80'd0);
        wire [5:0] skipped_pairs =
            ({6{norm_select[0]}} & 6'd0) |
            ({6{norm_select[1]}} & 6'd4) |
            ({6{norm_select[2]}} & 6'd8) |
            ({6{norm_select[3]}} & 6'd12) |
            ({6{norm_select[4]}} & 6'd16) |
            ({6{norm_select[5]}} & 6'd20) |
            ({6{norm_select[6]}} & 6'd24) |
            ({6{norm_select[7]}} & 6'd28) |
            ({6{norm_select[8]}} & 6'd32) |
            ({6{norm_select[9]}} & 6'd36) |
            ({6{norm_select[10]}} & 6'd40);
        wire [83:0] normalized_dividend =
            ({84{norm_select[0]}} & (dividend_shift << 0)) |
            ({84{norm_select[1]}} & (dividend_shift << 8)) |
            ({84{norm_select[2]}} & (dividend_shift << 16)) |
            ({84{norm_select[3]}} & (dividend_shift << 24)) |
            ({84{norm_select[4]}} & (dividend_shift << 32)) |
            ({84{norm_select[5]}} & (dividend_shift << 40)) |
            ({84{norm_select[6]}} & (dividend_shift << 48)) |
            ({84{norm_select[7]}} & (dividend_shift << 56)) |
            ({84{norm_select[8]}} & (dividend_shift << 64)) |
            ({84{norm_select[9]}} & (dividend_shift << 72)) |
            ({84{norm_select[10]}} & (dividend_shift << 80));

        // Radix-4 restoring: 0 <= remainder < D, trial < 4D.
        // Three extended subtracts in parallel; borrow selects the digit.
        reg [68:0] denominator3;
        wire [68:0] d1={2'b0,denominator_reg};
        wire [68:0] d2={1'b0,denominator_reg,1'b0};
        wire [68:0] trial={remainder_acc[66:0],dividend_shift[83:82]};
        (* keep = "true" *) wire [69:0] diff1={1'b0,trial}-{1'b0,d1};
        (* keep = "true" *) wire [69:0] diff2={1'b0,trial}-{1'b0,d2};
        (* keep = "true" *) wire [69:0] diff3={1'b0,trial}-{1'b0,denominator3};
        wire ge1=!diff1[69],ge2=!diff2[69],ge3=!diff3[69];
        wire [1:0] digit=ge3 ? 2'd3 : ge2 ? 2'd2 : ge1 ? 2'd1 : 2'd0;
        wire [67:0] r2_next=ge3 ? diff3[67:0] : ge2 ? diff2[67:0] : ge1 ? diff1[67:0] : trial[67:0];
        wire [83:0] q_next={quotient_shift[81:0],digit};
        wire [83:0] dividend_next={dividend_shift[81:0],2'b0};
        wire signed [83:0] q_pos = $signed(quotient_shift);
        wire signed [83:0] q_floor = negative ?
                           ((remainder_acc == 68'd0) ? -q_pos : (-q_pos-84'sd1)) : q_pos;
        wire [66:0] r_euclid = negative && (remainder_acc != 68'd0) ?
                               (denominator_reg-remainder_acc[66:0]) : remainder_acc[66:0];
        assign busy = running;

        always @(posedge clk or negedge rst)
        begin
            if (!rst)
            begin
                running <= 1'b0;
                finalizing <= 1'b0;
                normalizing <= 1'b0;
                negative <= 1'b0;
                cycles <= 6'd0;
                dividend_shift <= 84'd0;
                quotient_shift <= 84'd0;
                remainder_acc <= 68'd0;
                denominator_reg <= 67'd1;
                denominator3 <= 69'd3;
                quotient <= 84'sd0;
                remainder <= 67'd0;
                done <= 1'b0;
                div_by_zero <= 1'b0;
            end
            else
            begin
                done <= 1'b0;
                if (start && !running)
                begin
                    // NEGATE_INPUT is used only by AS: its signed 67-bit F << 16
                    // fits in 84 bits even after negation. Magnitude is unchanged.
                    negative <= NEGATE_INPUT ? (!numerator[83] && numerator!=0) : numerator[83];
                    dividend_shift <= numerator[83] ? -numerator : numerator;
                    quotient_shift <= 84'd0;
                    remainder_acc <= 68'd0;
                    denominator_reg <= (denominator == 67'd0) ? 67'd1 : denominator;
                    denominator3 <= {2'b0,denominator}+{1'b0,denominator,1'b0};
                    cycles <= 6'd0;
                    div_by_zero <= (denominator == 67'd0);
                    if (denominator == 67'd0)
                    begin
                        quotient <= 84'sd0;
                        remainder <= 67'd0;
                        done <= 1'b1;
                    end
                    else
                    begin
                        running <= 1'b1;
                        normalizing <= (VARIABLE_LATENCY!=0);
                    end
                end
                else if (normalizing)
                begin
                    normalizing <= 1'b0;
                    dividend_shift <= normalized_dividend;
                    cycles <= skipped_pairs;
                    // Zero tem quociente e resto nulos, sem iteracoes.
                    if (dividend_shift==84'd0)
                        finalizing <= 1'b1;
                end
                else if (finalizing)
                begin
                    running <= 1'b0;
                    finalizing <= 1'b0;
                    quotient <= q_floor;
                    remainder <= r_euclid;
                    done <= 1'b1;
                end
                else if (running)
                begin
                    dividend_shift <= dividend_next;
                    quotient_shift <= q_next;
                    remainder_acc <= r2_next;
                    if (cycles == 6'd41)
                    begin
                        finalizing <= 1'b1;
                    end
                    else
                        cycles <= cycles + 5'd1;
                end
            end
        end
endmodule
