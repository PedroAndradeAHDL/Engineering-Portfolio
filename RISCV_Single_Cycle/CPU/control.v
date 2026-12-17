module control
(
    input [6:0] op,
    input [2:0] funtc3,         // define diretamente a operação da ALU
    input funct7,               // aparentemente sem uso nesta aplicação
    input zero,

    output reg PCSrc,
    output reg ResultSrc,
    output reg MemWrite,
    output reg [2:0] ALUControl,
    output reg ALUSrc,
    output reg [1:0] ImmSrc,
    output reg RegWrite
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

            case(op)
                7'b0000011:         // I type
                    begin
                        RegWrite = 1'b1;
                        ALUSrc = 1'b1;

                        if(funtc3 == 3'b001) ResultSrc = 1'b0;  //addi
                        else ResultSrc = 1'b1;
                            
                    end
                7'b0100011:         // sw
                    begin
                        ImmSrc = 2'b01;
                        ALUSrc = 1'b1;
                        MemWrite = 1'b1;
                    end
                7'b0110011:         // R-type
                    begin
                        RegWrite = 1'b1;
                        ALUControl = funtc3;
                    end
                7'b1100011:         // B-type
                    begin
                        if(zero)
                            begin
                                ImmSrc = 2'b10;
                                PCSrc = 1'b1;
                                ALUControl = 3'b001;
                            end else
                                    begin
                                        PCSrc = 1'b0;
                                        ResultSrc = 1'b0;
                                        MemWrite = 1'b0;
                                        ALUControl = 3'b0;
                                        ALUSrc = 1'b0;
                                        ImmSrc = 2'b0;
                                        RegWrite = 1'b0;                                            
                                    end
                    end
            endcase
        end

endmodule 

