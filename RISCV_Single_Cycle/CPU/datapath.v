module datapath
(
    input clk,
    input rst,
    input PCSrc,
    input ResultSrc,
    input MemWrite,
    input [2:0] ALUControl,
    input ALUSrc,
    input [1:0] ImmSrc,
    input RegWrite,

    output [31:0] Instruction_Wire,
    output Zero_Wire,
    output [31:0] Result_Wire
);

    // wires
    wire [31:0] PCNext_Wire;
    wire [31:0] PC_Wire;
    wire [31:0] ImmExt_Wire;
    wire [31:0] PCTarget_WIre;
    wire [31:0] PCPlus4_Wire;
    wire [31:0] ScrA_Wire;
    wire [31:0] rd2_Wire;
    wire [31:0] ScrB_Wire;
    wire [31:0] ALUResult_Wire;
    wire [31:0] ReadData_Wire;


    pc_reg pc_reg_inst
        (
            .clk(clk),
            .rst(rst),
            .in(PCNext_Wire),

            .out(PC_Wire)
        );


    instruction_memory instruction_memory_inst
        (
            .addr(PC_Wire),

            .data(Instruction_Wire)
        );


    sign_extender sign_extender_inst
        (
            .in(Instruction_Wire[31:7]),
            .typeMount(ImmSrc),

            .out(ImmExt_Wire)
        );


    adder PC_Target_inst
        (
            .a(PC_Wire),
            .b(ImmExt_Wire),

            .out(PCTarget_WIre)
        );

    
    adder PCPlus4_inst
        (
            .a(PC_Wire),
            .b(32'b100),

            .out(PCPlus4_Wire)
        );


    mux PCSelect_inst
        (
            .a(PCPlus4_Wire),
            .b(PCTarget_WIre),
            .sel(PCSrc),

            .out(PCNext_Wire)
        );


    register_file register_file_inst
        (
            .clk(clk),
            .we3(RegWrite),
            .a1(Instruction_Wire[19:15]),
            .a2(Instruction_Wire[24:20]),
            .a3(Instruction_Wire[11:7]),
            .wd3(Result_Wire),

            .rd1(ScrA_Wire),
            .rd2(rd2_Wire)
        );


    mux SourcerSelect_inst
        (
            .a(rd2_Wire),
            .b(ImmExt_Wire),
            .sel(ALUSrc),

            .out(ScrB_Wire)
        );


    alu alu_inst
        (
            .a(ScrA_Wire),
            .b(ScrB_Wire),
            .op(ALUControl),

            .out(ALUResult_Wire),
            .zero(Zero_Wire)
        );


    data_memory data_memory_inst
        (
            .clk(clk),
            .we(MemWrite),
            .addr(ALUResult_Wire),
            .wd(rd2_Wire),

            .rd(ReadData_Wire)
        );


    mux ResultMux_inst
        (
            .a(ALUResult_Wire),
            .b(ReadData_Wire),
            .sel(ResultSrc),

            .out(Result_Wire)
        );

endmodule 