module cpu
(
    input clkIn,      // o clock precisa ser modificado para que possa ser habilitado ou desabilitado
    input Habclk,
    input clk_load, // clk de carregamento de memoria 
    input rst,

    // controle externo da memoria de programa
    input [31:0] ADDR_Inst,
    input [31:0] Instrucoes,
    input WE_MemProg,    

    output [31:0] Mux_WB_Out,
    output [31:0] instruction_in_WB
);

    wire clk;
    assign clk = clkIn & Habclk;

    wire [31:0] PC_Addr;
    wire [31:0] instruction_memory_inst_out;
    wire [31:0] Reg_IF_ID_Out;          // instrução efetiva
    wire [31:0] sign_extender_inst_Out;
    wire [31:0] PC_Target;
    wire [31:0] Reg_File_RD1;
    wire [31:0] Reg_File_RD2;
    wire [31:0] A_ID_EX_Out;
    wire [31:0] B_ID_EX_Out;
    wire [31:0] IMM_ID_EX_Out;
    wire [37:0] CTRL_ID_EX_Out;
    wire [31:0] ALU_Out;
    wire [31:0] Mux_ALU_Op_B_Out;
    wire [31:0] data_memory_inst_Out;
    wire [31:0] ALU_x_FPU_EX_MEM_Out;
    wire [31:0] D_MEM_EX_MEM_Out;
    wire [31:0] CTRL_MEM_WB_Out;
    // wire [31:0] Mux_WB_Out;
    wire [31:0] Reg_File_F_RD1;
    wire [31:0] Reg_File_F_RD2;
    wire [31:0] fA_ID_EX_Out;
    wire [31:0] fB_ID_EX_Out;
    wire [31:0] Mux_fA_A_Out;
    wire [31:0] FPU_Out;
    wire [31:0] Mux_ALU_x_FPU_Out;
    wire [31:0] Mux_B_x_fB_Out;
    wire [31:0] fowarding_mux_FPU_Op_A_Out;
    wire [31:0] fowarding_mux_FPU_Op_B_Out;
    wire [31:0] fowarding_mux_ALU_Op_A_Out;
    wire [31:0] fowarding_mux_ALU_Op_B_Out;
    wire [31:0] CTRL_EX_MEM_Out;
    wire [31:0] MEM_Din_Out;
    wire [31:0] MEM_Addr_Out;
    wire [31:0] InstMemMuxOut;
    wire [31:0] ID_EX_Instruction_Out;
    wire [31:0] EX_MEM_Instruction_Out;
    wire [31:0] Reg_OP_Out;
    wire [31:0] S_Type_Fowarding_Out;

    wire [1:0] ImmSrc;
    wire [1:0] operand_a_sel;
    wire [1:0] operand_b_sel;

    wire [2:0] ALUControl_ID_EX;
    wire [2:0] type;

    wire RegWrite;
    wire PCSrc;
    wire ALUSrc_ID_EX;
    wire ResultSrc_ID_EX;
    wire MemWrite_ID_EX;
    wire zero;
    wire regReset;
    wire regResetOK;
    wire fWE_ID_EX;
    wire Mux_fA_FPU_ID_EX;
    wire Mux_ALU_FPU_ID_EX;
    wire Mux_LW_fLW_ID_EX;
    wire S_Type_Sel;

    wire [4:0] RD1;
    wire [4:0] A1_RegFile;
    wire [4:0] A2_RegFile;
    wire [4:0] FPU_Op_ID_EX;

    assign A1_RegFile = Reg_IF_ID_Out[19:15];
    assign A2_RegFile = Reg_IF_ID_Out[24:20];

    assign RD1 = Reg_IF_ID_Out[19:15];

    assign regResetOK = regReset & rst;

    assign type = CTRL_ID_EX_Out[15:13];


    //==========================================================
    //================IF_ID_Srtart==============================
    //==========================================================
    General_PC General_PC_inst
        (
            .clk(clk),
            .rst(rst),
            .PC_Target(PC_Target),
            .JumpFlag(CTRL_ID_EX_Out[12]),
            .zero(zero),

            .PC_Addr(PC_Addr),
            .regReset(regReset)
        );


    instruction_memory instruction_memory_inst
        (
            .clk(clk_load),
            .dataIn(Instrucoes),
            .we(WE_MemProg),
            .addr(InstMemMuxOut),
            .data(instruction_memory_inst_out)
        );

    mux InstMemMux
        (
            .a(PC_Addr),
            .b(ADDR_Inst),
            .sel(WE_MemProg),

            .out(InstMemMuxOut)
        );

    //==========================================================
    //================IF_ID_End=================================
    //==========================================================

    //==========================================================
    //================ID_EX_Start===============================
    //==========================================================


    sign_extender sign_extender_inst
        (
            .in(Reg_IF_ID_Out[31:7]),
            .typeMount(ImmSrc),   

            .out(sign_extender_inst_Out)
        );


    control control_inst
        (
            .op(Reg_IF_ID_Out[6:0]),
            .funct3(Reg_IF_ID_Out[14:12]),
            .funct7(Reg_IF_ID_Out[31:25]),

            .PCSrc(PCSrc),
            .ResultSrc(ResultSrc_ID_EX),
            .MemWrite(MemWrite_ID_EX),
            .ALUControl(ALUControl_ID_EX),
            .ALUSrc(ALUSrc_ID_EX),
            .ImmSrc(ImmSrc),
            .RegWrite(RegWrite),

            .fWE(fWE_ID_EX),
            .FPU_Op(FPU_Op_ID_EX),
            .Mux_fA_FPU(Mux_fA_FPU_ID_EX),
            .Mux_ALU_FPU(Mux_ALU_FPU_ID_EX),
            .Mux_LW_fLW(Mux_LW_fLW_ID_EX)
        );

    register_file register_file_X_inst
        (
            .clk(clk),
            .we3(CTRL_MEM_WB_Out[2]),
            .a1(A1_RegFile),
            .a2(A2_RegFile),
            .a3(CTRL_MEM_WB_Out[7:3]),
            .wd3(Mux_WB_Out),

            .rd1(Reg_File_RD1),
            .rd2(Reg_File_RD2)
        );

    register_file register_file_F_inst
        (
            .clk(clk),
            .we3(CTRL_MEM_WB_Out[8]),
            .a1(A1_RegFile),
            .a2(A2_RegFile),
            .a3(CTRL_MEM_WB_Out[7:3]),
            .wd3(Mux_WB_Out),

            .rd1(Reg_File_F_RD1),
            .rd2(Reg_File_F_RD2)
        );


    //==========================================================
    //================ID_EX_End=================================
    //==========================================================

    //==========================================================
    //================EX_MEM_Start==============================
    //==========================================================


    alu alu_inst
        (
            .a(fowarding_mux_ALU_Op_A_Out),
            .b(Mux_ALU_Op_B_Out),
            .op(CTRL_ID_EX_Out[5:3]),

            .out(ALU_Out),
            .zero(zero)
        );

    FPU FPU_Inst
        (
            .A(fowarding_mux_FPU_Op_A_Out),
            .B(fowarding_mux_FPU_Op_B_Out),
            .sel(CTRL_ID_EX_Out[20:16]), 
            
            .Result(FPU_Out)
        );

    mux Mux_ALU_Op_B
        (
            .a(fowarding_mux_ALU_Op_B_Out),
            .b(IMM_ID_EX_Out),
            .sel(CTRL_ID_EX_Out[2]),

            .out(Mux_ALU_Op_B_Out)
        );

    data_memory data_memory_inst
        (
            .clk(clk),
            .we(CTRL_EX_MEM_Out[1]),
            .addr(MEM_Addr_Out),
            .wd(MEM_Din_Out),
            .type(CTRL_EX_MEM_Out[11:9]),

            .rd(data_memory_inst_Out)
        );

    adder PC_Target_inst
        (
            .a(PC_Addr),
            .b(IMM_ID_EX_Out),

            .out(PC_Target)
        );

    mux Mux_fA_A
        (
            .a(fA_ID_EX_Out),
            .b(A_ID_EX_Out),
            .sel(CTRL_ID_EX_Out[23]), 

            .out(Mux_fA_A_Out)
        );

    mux Mux_ALU_x_FPU
        (
            .a(FPU_Out),
            .b(ALU_Out),
            .sel(CTRL_ID_EX_Out[22]), 

            .out(Mux_ALU_x_FPU_Out)
        );


    mux Mux_B_x_fB
        (
            .a(fB_ID_EX_Out),
            .b(B_ID_EX_Out), 
            .sel(CTRL_ID_EX_Out[21]), 

            .out(Mux_B_x_fB_Out)
        );


    forwarding_control forwarding_control_inst
        (
            .RegWrite_EXMEM(CTRL_EX_MEM_Out[2]),
            .RegWrite_MEMWB(CTRL_MEM_WB_Out[2]),
            .fRegWrite_EXMEM(CTRL_EX_MEM_Out[8]),
            .fRegWrite_MEMWB(CTRL_MEM_WB_Out[8]),
            .fRegWrite_IDEX(CTRL_ID_EX_Out[24]),
            .RegWrite_IDEX(CTRL_ID_EX_Out[6]),
            .ResultSrc(CTRL_EX_MEM_Out[0]),
            .rd_EXMEM(CTRL_EX_MEM_Out[7:3]),
            .rd_MEMWB(CTRL_MEM_WB_Out[7:3]),
            .rs1_IDEX(CTRL_ID_EX_Out[29:25]),
            .rs2_IDEX(CTRL_ID_EX_Out[34:30]),
            .OP_Type(Reg_OP_Out),

            .operand_a_sel(operand_a_sel),
            .operand_b_sel(operand_b_sel),
            .S_Type(S_Type_Sel)
        );



    // fowarding muxes
    mux4x1 fowarding_mux_FPU_Op_A
        (
            .a(Mux_fA_A_Out),
            .b(MEM_Addr_Out),
            .c(data_memory_inst_Out),
            .d(32'b0),
            .sel(operand_a_sel),    // operand_a_sel    2'b0

            .out(fowarding_mux_FPU_Op_A_Out)
        );


    mux4x1 fowarding_mux_FPU_Op_B
        (
            .a(fB_ID_EX_Out),
            .b(MEM_Addr_Out),
            .c(data_memory_inst_Out),
            .d(Mux_WB_Out),
            .sel(operand_b_sel),    // operand_b_sel    2'b0

            .out(fowarding_mux_FPU_Op_B_Out)
        );


    mux4x1 fowarding_mux_ALU_Op_A
        (
            .a(A_ID_EX_Out),
            .b(MEM_Addr_Out),
            .c(data_memory_inst_Out),
            .d(32'b0),
            .sel(operand_a_sel),    // operand_a_sel    2'b0

            .out(fowarding_mux_ALU_Op_A_Out)
        );


    mux4x1 fowarding_mux_ALU_Op_B
        (
            .a(B_ID_EX_Out),
            .b(MEM_Addr_Out),
            .c(data_memory_inst_Out),
            .d(Mux_WB_Out),
            .sel(operand_b_sel),    // operand_b_sel    2'b0

            .out(fowarding_mux_ALU_Op_B_Out)
        );

    mux S_Type_Fowarding
        (
            .a(Mux_B_x_fB_Out),
            .b(MEM_Addr_Out),
            .sel(S_Type_Sel),

            .out(S_Type_Fowarding_Out)
        );


    //==========================================================
    //================EX_MEM_End================================
    //==========================================================

    //==========================================================
    //================WB_Start==================================
    //==========================================================


    mux Mux_WB
        (
            .a(ALU_x_FPU_EX_MEM_Out),
            .b(D_MEM_EX_MEM_Out),
            .sel(CTRL_MEM_WB_Out[0]),

            .out(Mux_WB_Out)
        );


    //==========================================================
    //================WB_End====================================
    //==========================================================



    //==========================================================
    //================Registros_de_Estagios_Start===============
    //==========================================================

    reg_32 Reg_IF_ID
        (
            .clk(clk),
            .rst(rst),
            .D(instruction_memory_inst_out),

            .Out(Reg_IF_ID_Out)
        );

    reg_32 Reg_OP
        (
            .clk(clk),
            .rst(rst),
            .D({25'b0, Reg_IF_ID_Out[6:0]}),

            .Out(Reg_OP_Out)
        );

    //propagar a instrução ate o WB
    reg_32 ID_EX_Instruction
        (
            .clk(clk),
            .rst(rst),
            .D(Reg_IF_ID_Out),

            .Out(ID_EX_Instruction_Out)
        );

    reg_32 EX_MEM_Instruction
        (
            .clk(clk),
            .rst(rst),
            .D(ID_EX_Instruction_Out),

            .Out(EX_MEM_Instruction_Out)
        );

    reg_32 MEM_WB_Instruction
        (
            .clk(clk),
            .rst(rst),
            .D(EX_MEM_Instruction_Out),

            .Out(instruction_in_WB)
        );

    reg_32 A_ID_EX
        (
            .clk(clk),
            .rst(rst),
            .D(Reg_File_RD1),

            .Out(A_ID_EX_Out)
        );

    reg_32 B_ID_EX
        (
            .clk(clk),
            .rst(rst),
            .D(Reg_File_RD2),

            .Out(B_ID_EX_Out)
        );

    reg_32 fA_ID_EX
        (
            .clk(clk),
            .rst(rst),
            .D(Reg_File_F_RD1),

            .Out(fA_ID_EX_Out)
        );

    reg_32 fB_ID_EX
        (
            .clk(clk),
            .rst(rst),
            .D(Reg_File_F_RD2),

            .Out(fB_ID_EX_Out)
        );

    reg_32 IMM_ID_EX
        (
            .clk(clk),
            .rst(rst),
            .D(sign_extender_inst_Out),

            .Out(IMM_ID_EX_Out)
        );

    // os numeros na frente sao os bits da saida
    reg_32 #(.N(38)) CTRL_ID_EX
        (
            .clk(clk),
            .rst(regResetOK),
            .D({3'b0,
                Reg_IF_ID_Out[24:20],       // [34:30] - rs2
                Reg_IF_ID_Out[19:15],       // [29:25] - rs1
                fWE_ID_EX,                  // 24
                Mux_fA_FPU_ID_EX,           // 23  
                Mux_ALU_FPU_ID_EX,          // 22
                Mux_LW_fLW_ID_EX,           // 21
                FPU_Op_ID_EX[4:0],          // [20:16]
                Reg_IF_ID_Out[14:12],       // [15:13] - type da memoria
                PCSrc,                      // 12
                Reg_IF_ID_Out[11:7],        // [11:7] - rd
                RegWrite,                   // 6
                ALUControl_ID_EX[2:0],      // [5:3]
                ALUSrc_ID_EX,               // 2
                MemWrite_ID_EX,             // 1
                ResultSrc_ID_EX}),          // 0

            .Out(CTRL_ID_EX_Out)
        );

    reg_32 ALU_x_FPU_EX_MEM
        (
            .clk(clk),
            .rst(rst),
            .D(MEM_Addr_Out),

            .Out(ALU_x_FPU_EX_MEM_Out)
        );

    reg_32 D_MEM_EX_MEM
        (
            .clk(clk),
            .rst(rst),
            .D(data_memory_inst_Out),

            .Out(D_MEM_EX_MEM_Out)
        );

    reg_32 CTRL_EX_MEM
        (
            .clk(clk),
            .rst(rst),
            .D({21'b0, 
                CTRL_ID_EX_Out[15:13],      // [11:9] - type da memoria
                CTRL_ID_EX_Out[24],         // 8 - reg F write
                CTRL_ID_EX_Out[11:7],       // [7:3] - rd
                CTRL_ID_EX_Out[6],          // 2 - regwrite
                CTRL_ID_EX_Out[1],          // 1 - memwrite
                CTRL_ID_EX_Out[0]}),        // 0 - ResultSrc

            .Out(CTRL_EX_MEM_Out)
        );

    // os numeros na frente sao os bits da saida
    // codificação: {fWE_ID_EX, Registro_Destino[4:0], RegWrite, ResultSrc_ID_EX}
    reg_32 CTRL_MEM_WB
        (
            .clk(clk),
            .rst(rst),
            .D({CTRL_EX_MEM_Out}),

            .Out(CTRL_MEM_WB_Out)
        );

    reg_32 MEM_Din
        (
            .clk(clk),
            .rst(rst),
            .D(S_Type_Fowarding_Out),

            .Out(MEM_Din_Out)
        );


    reg_32 MEM_Addr
        (
            .clk(clk),
            .rst(rst),
            .D(Mux_ALU_x_FPU_Out),

            .Out(MEM_Addr_Out)
        );
    //==========================================================
    //================Registros_de_Estagios_End=================
    //==========================================================

endmodule