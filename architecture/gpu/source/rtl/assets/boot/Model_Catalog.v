// Entradas GPUA de 4 palavras x32, offsets logicos no arquivo GPUA.
// Catalogo V532: IDs 0..20, Tifa arredondada no ID 3.
module Model_Catalog
#(parameter integer ENABLE_BENCHMARK=0)
(
    input [4:0] model_id,
    input benchmark_mode,
    input [1:0] field_id,
    output [19:0] descriptor_addr,
    output model_id_valid
);
    wire [19:0] logical_addr = 20'd4 + {13'd0,model_id,2'b00} + {18'd0,field_id};
    wire valid_addr;
    assign model_id_valid = (model_id < (((ENABLE_BENCHMARK != 0) && benchmark_mode) ? 5'd10 : 5'd25)) && valid_addr;
    Asset_Address_Map u_asset_map
    (
        .logical_word(logical_addr),.physical_word(descriptor_addr),.valid(valid_addr)
    );
endmodule
