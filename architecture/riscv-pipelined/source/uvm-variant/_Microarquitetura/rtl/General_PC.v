module General_PC
(
    input clk,
    input rst,

    input JumpFlag,
    input zero,

    input [31:0] PC_Target,
    
    output [31:0] PC_Addr,
    output regReset
);

    wire [31:0] mux_inst_out;
    wire [31:0] PC_Plus_4;

    wire PCSrc;

    assign PCSrc = JumpFlag & zero;

    pc_reg pc_reg_inst
        (
            .clk(clk),
            .rst(rst),
            .in(mux_inst_out),
            .PCSrc(PCSrc),
            .regReset(regReset),

            .out(PC_Addr)
        );

    mux mux_inst
        (
            .a(PC_Plus_4),
            .b(PC_Target),
            .sel(PCSrc),

            .out(mux_inst_out)
        );

    adder adder_inst
        (
            .a(32'b100),
            .b(PC_Addr),

            .out(PC_Plus_4)
        );

endmodule 