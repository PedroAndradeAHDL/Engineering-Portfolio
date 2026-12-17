module cpu
(
    input clk,
    input rst,

    output [31:0] Result_Wire
);

    // wires
    wire PCSrc;
    wire ResultSrc;
    wire MemWrite;
    wire [2:0] ALUControl;
    wire ALUSrc;
    wire [1:0] ImmSrc;
    wire RegWrite;
    wire Zero_Wire;

    wire [31:0] Instruction_Wire;

    control control_inst
        (
            .op(Instruction_Wire[6:0]),
            .funtc3(Instruction_Wire[14:12]),
            .funct7(Instruction_Wire[30]),
            .zero(Zero_Wire),

            .PCSrc(PCSrc),
            .ResultSrc(ResultSrc),
            .MemWrite(MemWrite),
            .ALUControl(ALUControl),
            .ALUSrc(ALUSrc),
            .ImmSrc(ImmSrc),
            .RegWrite(RegWrite)
        );


    datapath datapath_inst
        (
            .clk(clk),
            .rst(rst),
            .PCSrc(PCSrc),
            .ResultSrc(ResultSrc),
            .MemWrite(MemWrite),
            .ALUControl(ALUControl),
            .ALUSrc(ALUSrc),
            .ImmSrc(ImmSrc),
            .RegWrite(RegWrite),

            .Instruction_Wire(Instruction_Wire),
            .Zero_Wire(Zero_Wire),
            .Result_Wire(Result_Wire)
        );

endmodule