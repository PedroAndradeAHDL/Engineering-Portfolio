// ======================================================
// Forwarding Unit para pipeline RISC-V
// Responsável por selecionar a origem dos operandos
// para evitar data hazards
// ======================================================
module forwarding_control 
(
    // Entradas: informações dos estágios do pipeline
    input wire RegWrite_EXMEM , // Hab. escrita no EX/MEM
    input wire RegWrite_MEMWB , // Hab. escrita no MEM/WB
    input wire fRegWrite_EXMEM , // Hab. escrita float no EX/MEM
    input wire fRegWrite_MEMWB , // Hab. escrita float no MEM/WB
    input wire fRegWrite_IDEX , // Hab. escrita float no ID/EX
    input wire RegWrite_IDEX , // Hab. escrita float no ID/EX
    input wire ResultSrc , 
    input wire [4:0] rd_EXMEM ,// Reg. destino no EX/MEM
    input wire [4:0] rd_MEMWB ,// Reg. destino no MEM/WB
    input wire [4:0] rs1_IDEX ,// Reg. fonte 1 no ID/EX
    input wire [4:0] rs2_IDEX ,// Reg. fonte 2 no ID/EX
    input wire [6:0] OP_Type,
    // Saídas: seletores de mux para operandos
    output reg [1:0] operand_a_sel ,// Seletor para op.A
    output reg [1:0] operand_b_sel, // Seletor para op.B
    output reg S_Type
);

    // --------------------------------------------------
    // Codificação dos seletores:
    // 2'b00 -> Dado do register file (sem forwarding)
    // 2'b01 -> Dado do estágio EX/MEM
    // 2'b10 -> Dado do estágio MEM/WB
    // --------------------------------------------------

    always @(*) 
        begin
            // Valores padrão
            operand_a_sel = 2'b00;
            operand_b_sel = 2'b00;
            S_Type = 1'b0;
            
            if(OP_Type == 7'b0100011)
                begin
                    if(rs2_IDEX == rd_EXMEM) S_Type = 1'b1;
                end
                else
                    begin
                        // Forwarding para rs1 (operando A)
                        if(((fRegWrite_IDEX || RegWrite_IDEX) && (fRegWrite_EXMEM || RegWrite_EXMEM)) && rd_EXMEM != 0 && (rd_EXMEM == rs1_IDEX) && ResultSrc) begin operand_a_sel = 2'b10; end// caso loadn and use
                        else if ((RegWrite_EXMEM || fRegWrite_EXMEM) && rd_EXMEM != 0 && (rd_EXMEM == rs1_IDEX)) begin operand_a_sel = 2'b01; end// do EX/MEM
                        else if ((RegWrite_MEMWB || fRegWrite_MEMWB) && rd_MEMWB != 0 && (rd_MEMWB == rs1_IDEX)) begin operand_a_sel = 2'b10; end// do MEM/WB


                        // Forwarding para rs2 (operando B)
                        if ((RegWrite_EXMEM || fRegWrite_EXMEM) && rd_EXMEM != 0 && (rd_EXMEM == rs2_IDEX)) begin operand_b_sel = 2'b01; end// do EX/MEM
                        else if (RegWrite_MEMWB && rd_MEMWB != 0 && (rd_MEMWB == rs2_IDEX)) begin operand_b_sel = 2'b10; end // do MEM/WB
                        else if ((RegWrite_MEMWB || fRegWrite_MEMWB) && rd_MEMWB != 0 && (rd_MEMWB == rs2_IDEX)) begin operand_b_sel = 2'b11; end // do MEM/WB
                    end
        end

endmodule