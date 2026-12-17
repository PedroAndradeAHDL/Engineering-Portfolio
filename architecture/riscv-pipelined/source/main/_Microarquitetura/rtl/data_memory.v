module data_memory
(
    input clk,
    input we,
    input [31:0] addr,
    input [31:0] wd,
    input [2:0] type,

    output reg [31:0] rd
);

    reg [7:0] mem [0:511];     //512 posições de 8 bits/1 byte
                                // 64 words completas possiveis
                                // permite byte a byte, mas nao sera implementado

    wire [8:0] index;
    wire [7:0] byte1;
    wire [7:0] byte2;
    wire [7:0] byte3;
    wire [7:0] byte4;

    wire [7:0] ReadByte1;
    wire [7:0] ReadByte2;
    wire [7:0] ReadByte3;
    wire [7:0] ReadByte4;

    assign index = addr [8:0];

    // endereço mais baixo recebe o LSB
    assign byte4 = wd[31:24];
    assign byte3 = wd[23:16];
    assign byte2 = wd[15:8];
    assign byte1 = wd[7:0];

    assign ReadByte4 = mem[index+3];
    assign ReadByte3 = mem[index+2];
    assign ReadByte2 = mem[index+1];
    assign ReadByte1 = mem[index];

    always@(posedge clk)
        begin
            if(we)  //escrevendo
                begin
                    case(type)
                        3'b000:     // store byte
                            begin
                                mem[index] <= byte1;                                
                            end
                        3'b001:     // store half word
                            begin
                                mem[index] <= byte1;
                                mem[index + 1] <= byte2;                              
                            end
                        3'b010:     // store word
                            begin                            
                                mem[index] <= byte1;
                                mem[index + 1] <= byte2;
                                mem[index + 2] <= byte3;
                                mem[index + 3] <= byte4;
                            end
                    endcase


                end
        end

    always @(*)  // leitura assincrona
        begin
            case(type)
                3'b000: // LB
                    rd = {{24{mem[index][7]}}, ReadByte1};

                3'b001: // LH
                    rd = {{16{mem[index+1][7]}}, ReadByte2, ReadByte1};

                3'b010: // LW
                    rd = {ReadByte4, ReadByte3, ReadByte2, ReadByte1};

                3'b100: // LBU
                    rd = {24'b0, ReadByte1};

                3'b101: // LHU
                    rd = {16'b0, ReadByte2, ReadByte1};
                default: rd = 32'b0;
            endcase
        end


endmodule