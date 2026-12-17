module instruction_memory
(
    input clk,
    input we,
    input  [31:0] dataIn,
    input  [31:0] addr,
    output [31:0] data
);

    reg [31:0] mem [0:127];

    wire [31:0] addr_base;
    wire [29:0]  index;

    //assign addr_base = addr - 32'h00001000; // base do programa
    assign addr_base = addr - 32'h0; // base do programa
    assign index     = addr_base[31:2];      // word aligned

    // leitura assincrona
    assign data = mem[index];

    // escrita sincrona
    always@(posedge clk)
        begin
            if(we) mem[index] <= dataIn;
        end
/*
    initial
    begin
        $readmemh("C:/Users/__Arsthon_Allow/Desktop/_Volatile_Dir/CI_digital/CPU/program.mem", mem);
    end
*/
endmodule
