module control
(
    input [6:0] op,
    input [2:0] funct3,         // define diretamente a operação da ALU
    input [6:0] funct7, 

    output reg PCSrc,
    output reg ResultSrc,
    output reg MemWrite,
    output reg [2:0] ALUControl,
    output reg ALUSrc,
    output reg [1:0] ImmSrc,    // tipo de montagem de imediato
    output reg RegWrite,

    // FPU
    output reg fWE,          // write enable do reg file F
    output reg [4:0] FPU_Op,    // operação da FPU
    output reg Mux_fA_FPU,      // sel do mux do operador A da FPU
    output reg Mux_ALU_FPU,     // sel do mux de saida de operação ALU x FPU
    output reg Mux_LW_fLW       // sel do mux do operador B que vai escrever na memoria
);

    always@(*)
        begin
            PCSrc = 1'b0;
            ResultSrc = 1'b0;
            MemWrite = 1'b0;
            ALUControl = 3'b0;
            ALUSrc = 1'b0;
            ImmSrc = 2'b0;
            RegWrite = 1'b0;

            // FPU operations
            fWE = 1'b0;
            FPU_Op = 5'b0;
            Mux_fA_FPU = 1'b0;
            Mux_ALU_FPU = 1'b1;         // padrao em 0 pois inicialmente sempre vinha da ALU, ja que nao tinh FPU
            Mux_LW_fLW = 1'b1;          // sempre 1 pelo mesmo motivo

            case(op)
                7'b0000011:         // I type
                    begin
                        RegWrite = 1'b1;
                        ALUSrc = 1'b1;
                        ResultSrc = 1'b1;
                    end
                7'b0010011:     // addi
                    begin
                        RegWrite = 1'b1;
                        ALUSrc = 1'b1;
                        ResultSrc = 1'b0;
                    end
                7'b0100011:         // S-type sw
                    begin
                        ImmSrc = 2'b01;
                        ALUSrc = 1'b1;
                        MemWrite = 1'b1;
                    end
                7'b0110011: // R-type
                    begin
                        RegWrite = 1'b1;

                        case (funct3)
                            3'b000: begin
                                // ADD / SUB (decidido pelo funct7)
                                if (funct7 == 7'b0100000)
                                    ALUControl = 3'b001; // SUB
                                else
                                    ALUControl = 3'b000; // ADD
                            end

                            3'b111: ALUControl = 3'b010; // AND
                            3'b110: ALUControl = 3'b011; // OR
                            3'b010: ALUControl = 3'b100; // SLT

                            default: ALUControl = 3'b000; // fallback seguro (ADD)
                        endcase
                    end
                7'b1100011:         // B-type
                    begin
                        ImmSrc = 2'b10;
                        PCSrc = 1'b1;
                        ALUControl = 3'b001;
                    end
                7'b1010011:             // R-type fcvt.s.w // cvt.w.s // fmv.w.x // fadd.s // fmul.s
                    begin
                        case(funct7)
                            7'b1101000:         // fcvt.s.w
                                begin
                                    FPU_Op = 5'b01110;
                                    fWE = 1'b1;
                                    Mux_ALU_FPU = 1'b0;
                                    Mux_fA_FPU = 1'b1;
                                end
                            7'b1100000:          // fcvt.w.s
                                begin
                                    FPU_Op = 5'b01111;
                                    RegWrite = 1'b1;
                                    Mux_ALU_FPU = 1'b0;
                                    Mux_fA_FPU = 1'b0;
                                end
                            7'b1111000:         // fmv.w.x
                                begin
                                    Mux_fA_FPU = 1'b1;
                                    fWE = 1'b1;
                                    Mux_ALU_FPU = 1'b0;
                                end
                            7'b0000000:         // fadd.s
                                begin
                                    FPU_Op = 5'b00100;
                                    fWE = 1'b1;
                                    Mux_ALU_FPU = 1'b0;
                                end
                            7'b0001000:         // fmul.s
                                begin
                                    FPU_Op = 5'b00110;
                                    fWE = 1'b1;
                                    Mux_ALU_FPU = 1'b0;
                                end
                        endcase
                    end
                7'b0100111:             // S-type fsw
                    begin
                        // Nao é necessario decodificar f3 pois nao ha mais instruções
                        // com esse opcode, mas, pra debug, tem quwe valer 3'b010

                        ImmSrc = 2'b01;
                        ALUSrc = 1'b1;
                        MemWrite = 1'b1;
                        Mux_LW_fLW = 1'b0;
                    end
                7'b0110111:             // U-type lui
                    begin
                        RegWrite = 1'b1;
                        ImmSrc = 2'b11;
                        ALUSrc = 1'b1;
                        ALUControl = 3'b101;        // by pass de B
                    end
            endcase
        end

endmodule 

