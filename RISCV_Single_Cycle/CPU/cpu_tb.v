`timescale 1ns/1ps
module cpu_tb();

    reg clk;
    reg rst;

    reg clk2;

    wire [31:0] Result_Wire;

    integer cnt;

    cpu DUT
        (
            .clk(clk),
            .rst(rst),
            
            .Result_Wire(Result_Wire)
        );

    initial clk = 0;
    always #5 clk = ~clk;

    initial clk2 = 0;

    always @(negedge clk)
    #2.5 clk2 <= 1'b1;

    always @(posedge clk)
    #2.5 clk2 <= 1'b0;



    initial
        begin
            cnt = 0;
            rst = 1; #1 rst = 0; #1 rst = 1;

            #250 $stop;
        end

    always@(posedge clk2)
        begin
            cnt <= cnt + 1;

            case(cnt)
                0: 
                    begin
                        if(Result_Wire == 6) $display("Instrução 01: Ok\n");
                        else $display("Instrução 01: Erro\n");
                    end
                1: 
                    begin
                        if(Result_Wire == 32'h400) $display("Instrução 02: Ok\n");
                        else $display("Instrução 02: Erro\n");
                    end
                2: 
                    begin
                        if(Result_Wire == 32'h800) $display("Instrução 03: Ok\n");
                        else $display("Instrução 03: Erro\n");
                    end
                3: 
                    begin
                        if(Result_Wire == 32'h1000) $display("Instrução 04: Ok\n");
                        else $display("Instrução 04: Erro\n");
                    end
                4: 
                    begin
                        if(Result_Wire == 32'h2000) $display("Instrução 05: Ok\n");
                        else $display("Instrução 05 Erro\n");
                    end
                5: 
                    begin
                        if(Result_Wire == 32'h2004) $display("Instrução 06: Ok\n");
                        else $display("Instrução 06 Erro\n");
                    end
                6: 
                    begin
                        if(Result_Wire == 32'ha) $display("Instrução 07: Ok\n");
                        else $display("Instrução 07: Erro\n");
                    end
                7: 
                    begin
                        // if(Result_Wire == 12) $display("Instrução 08: Ok\n");
                        // else $display("Instrução 08: Erro\n");
                    end
                8: 
                    begin
                        if(Result_Wire == 32'ha) $display("Instrução 09: Ok\n");
                        else $display("Instrução 09: Erro\n");
                    end
                9: 
                    begin
                        if(Result_Wire == 32'h200c) $display("Instrução 10: Ok\n");
                        else $display("Instrução 10: Erro\n");
                    end
                10: 
                    begin
                        if(Result_Wire == 32'he) $display("Instrução 11: Ok\n");
                        else $display("Instrução 11: Erro\n");
                    end

                11: 
                    begin
                        if(Result_Wire == 32'hffffffff) $display("Instrução 12: Ok\n");
                        else $display("Instrução 12: Erro\n");
                    end
                12: 
                    begin
                        if(Result_Wire == 32'h29a) $display("Instrução 13: Ok\n");
                        else $display("Instrução 13: Erro\n");
                    end
                13: 
                    begin
                        if(Result_Wire == 32'h2) $display("Instrução 14: Ok\n");
                        else $display("Instrução 14: Erro\n");
                    end
                14: 
                    begin
                        if(Result_Wire == 32'h0) $display("Instrução 15: Ok\n");
                        else $display("Instrução 15: Erro\n");
                    end
                15: 
                    begin
                        if(Result_Wire == 32'h1) $display("Instrução 16: Ok\n");
                        else $display("Instrução 16: Erro\n");
                    end
                16: 
                    begin
                        if(Result_Wire == 32'h00000000) $display("Instrução 17: Ok\n");
                        else $display("Instrução 17: Erro\n");
                    end
                17: cnt = 0;    // zera pq aqui é o beq, reseta o programa
            endcase
        end

endmodule



/*
add wave /*
add wave /DUT/datapath_inst/*
run -all

add wave /*
run -all
*/