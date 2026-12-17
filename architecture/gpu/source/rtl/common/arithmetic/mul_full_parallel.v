// V08.4 — cada instancia implementa uma multiplicacao INDEPENDENTE.
// O '*' infere multiplicadores dedicados/DSP (sem Booth iterativo nem mux temporal).
// Entrada capturada em start, produto exato signed registrado nessa borda.
module mul_full_parallel #(
    parameter integer WIDTH = 32,
    parameter integer PIPE_SPLIT = 0
)(
    input clk,
    input rst,
    input start,
    input signed [WIDTH-1:0] a,
    input signed [WIDTH-1:0] b,
    output reg signed [2*WIDTH-1:0] full_product,
    output reg done,
    output busy
);
    generate
        if (PIPE_SPLIT && WIDTH==34)
        begin : Gen_Split
            wire signed [17:0] alo={1'b0,a[16:0]}, ahi={a[33],a[33:17]};
            wire signed [17:0] blo={1'b0,b[16:0]}, bhi={b[33],b[33:17]};
            reg signed [35:0] p00,p01,p10,p11;
            reg signed [67:0] pair_lo,pair_hi;
            reg v1,v2;
            wire signed [67:0] w00={{32{p00[35]}},p00};
            wire signed [67:0] w01={{32{p01[35]}},p01};
            wire signed [67:0] w10={{32{p10[35]}},p10};
            wire signed [67:0] w11={{32{p11[35]}},p11};
            assign busy=v1 || v2 || done;
            always @(posedge clk or negedge rst)
            begin
                if(!rst)
                begin
                    p00<=0;p01<=0;p10<=0;p11<=0;
                    pair_lo<=0;pair_hi<=0;v1<=0;v2<=0;done<=0;full_product<=0;
                end
                else
                begin
                    v1<=start;v2<=v1;done<=v2;
                    if(start)
                    begin
                        p00<=alo*blo;p01<=alo*bhi;p10<=ahi*blo;p11<=ahi*bhi;
                    end
                    if(v1)
                    begin
                        pair_lo<=w00+(w01<<<17);
                        pair_hi<=(w10<<<17)+(w11<<<34);
                    end
                    if(v2) full_product<=pair_lo+pair_hi;
                end
            end
        end
        else
        begin : Gen_Original
            assign busy = done;
            always @(posedge clk or negedge rst)
            begin
                if (!rst)
                begin
                    full_product <= 0;
                    done <= 1'b0;
                end
                else
                begin
                    done <= start;
                    if (start) full_product <= a * b;
                end
            end
        end
    endgenerate
endmodule
