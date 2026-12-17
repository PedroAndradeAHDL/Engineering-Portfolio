module instruction_memory
(
    input  [31:0] addr,
    output [31:0] data
);

    reg [31:0] mem [0:63];

    wire [31:0] addr_base;
    wire [5:0]  index;

    assign addr_base = addr - 32'h00001000; // base do programa
    assign index     = addr_base[7:2];      // word aligned

    assign data = mem[index];

    initial
    begin
        $readmemh(
            "C:\\Users\\__Arsthon_Allow\\Desktop\\_Volatile_Dir\\program.mem",
            mem
        );
    end

endmodule
