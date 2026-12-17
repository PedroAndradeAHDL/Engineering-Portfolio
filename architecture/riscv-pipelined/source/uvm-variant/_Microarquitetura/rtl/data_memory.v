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

        /*
        initial
            begin
                $readmemh("C:/Users/__Arsthon_Allow/Desktop/_Volatile_Dir/CI_digital/CPU/data.mem", mem);
            end
        */


/*
    always@(*)  // leitura assincrona
        begin
            case(type)
                3'b000:     // load sign byte
                    begin
                        rd [31:24] = {8{rd[7]}};
                        rd [23:16] = {8{rd[7]}};
                        rd [15:8] = {8{rd[7]}};
                        rd [7:0] = mem[index];
                    end
                3'b001:     // load sign half word
                    begin
                        rd [31:24] = {8{rd[7]}};
                        rd [23:16] = {8{rd[15]}};
                        rd [15:8] = mem[index + 1];
                        rd [7:0] = mem[index];
                    end
                3'b010:     // load word
                    begin
                        rd [31:24] = mem[index + 3];
                        rd [23:16] = mem[index + 2];
                        rd [15:8] = mem[index + 1];
                        rd [7:0] = mem[index];
                    end
                3'b100:     // load unsigned byte 
                    begin
                        rd [31:24] = 8'b0;
                        rd [23:16] = 8'b0;
                        rd [15:8] = 8'b0;
                        rd [7:0] = mem[index];
                    end
                3'b101:     // load unsigned half word
                    begin
                        rd [31:24] = 8'b0;
                        rd [23:16] = 8'b0;
                        rd [15:8] = mem[index + 1];
                        rd [7:0] = mem[index];
                    end
            endcase
        end
*/

/*
    // inicialização pras atividades 2 e 3
    initial
        begin
            // word 0 -> valor 0
            mem[0] = 8'h00;
            mem[1] = 8'h00;
            mem[2] = 8'h00;
            mem[3] = 8'h00;

            // word 1 -> valor 1
            mem[4] = 8'h01;
            mem[5] = 8'h00;
            mem[6] = 8'h00;
            mem[7] = 8'h00;

            // word 2 -> valor 2
            mem[8]  = 8'h02;
            mem[9]  = 8'h00;
            mem[10] = 8'h00;
            mem[11] = 8'h00;

            // word 3 -> valor 3
            mem[12] = 8'h03;
            mem[13] = 8'h00;
            mem[14] = 8'h00;
            mem[15] = 8'h00;

            // word 4 -> valor 4
            mem[16] = 8'h04;
            mem[17] = 8'h00;
            mem[18] = 8'h00;
            mem[19] = 8'h00;

            // word 5 -> valor 5
            mem[20] = 8'h05;
            mem[21] = 8'h00;
            mem[22] = 8'h00;
            mem[23] = 8'h00;

            // word 6 -> valor 6
            mem[24] = 8'h06;
            mem[25] = 8'h00;
            mem[26] = 8'h00;
            mem[27] = 8'h00;

            // word 7 -> valor 7
            mem[28] = 8'h07;
            mem[29] = 8'h00;
            mem[30] = 8'h00;
            mem[31] = 8'h00;

            // word 8 -> valor 8
            mem[32] = 8'h08;
            mem[33] = 8'h00;
            mem[34] = 8'h00;
            mem[35] = 8'h00;

            // word 9 -> valor 9
            mem[36] = 8'h09;
            mem[37] = 8'h00;
            mem[38] = 8'h00;
            mem[39] = 8'h00;
        end
*/
/*
    // inicialização pra atividade 5
    initial
        begin
            mem[0] = 32'h12;

            mem[1] = 32'h34;

            mem[2] = 32'h56;
            mem[3] = 32'h78;

            mem[4] = 32'h9A;
            mem[5] = 32'hBC;
            mem[6] = 32'hDE;
            mem[7] = 32'hF0;
        end
*/


/*
    initial
        begin
            // word 0: 0001199a
            mem[0] = 8'h9A;
            mem[1] = 8'h19;
            mem[2] = 8'h01;
            mem[3] = 8'h00;

            // word 1: 00028000
            mem[4] = 8'h00;
            mem[5] = 8'h80;
            mem[6] = 8'h02;
            mem[7] = 8'h00;

            // word 2: fffc4000
            mem[8]  = 8'h00;
            mem[9]  = 8'h40;
            mem[10] = 8'hFC;
            mem[11] = 8'hFF;

            // word 3: 00042000
            mem[12] = 8'h00;
            mem[13] = 8'h20;
            mem[14] = 8'h04;
            mem[15] = 8'h00;

            // word 4: 00000000
            mem[16] = 8'h00;
            mem[17] = 8'h00;
            mem[18] = 8'h00;
            mem[19] = 8'h00;

            // word 5: 00000000
            mem[20] = 8'h00;
            mem[21] = 8'h00;
            mem[22] = 8'h00;
            mem[23] = 8'h00;
        end
*/
endmodule