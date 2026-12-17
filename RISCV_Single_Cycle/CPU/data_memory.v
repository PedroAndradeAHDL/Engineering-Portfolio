module data_memory
(
    input clk,
    input we,
    input [31:0] addr,
    input [31:0] wd,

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

    assign index = addr [8:0];

    // endereço mais baixo recebe o LSB
    assign byte4 = wd[31:24];
    assign byte3 = wd[23:16];
    assign byte2 = wd[15:8];
    assign byte1 = wd[7:0];

    always@(posedge clk)
        begin
            if(we)  //escrevendo
                begin
                    mem[index] <= byte1;
                    mem[index + 1] <= byte2;
                    mem[index + 2] <= byte3;
                    mem[index + 3] <= byte4;
                end
        end

    always@(*)  // leitura assincrona
        begin
            rd [31:24] = mem[index + 3];
            rd [23:16] = mem[index + 2];
            rd [15:8] = mem[index + 1];
            rd [7:0] = mem[index];
        end

endmodule