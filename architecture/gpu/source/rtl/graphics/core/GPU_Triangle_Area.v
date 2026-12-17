// Soma orientada da area, separada do top estrutural.
// Cálculo auxiliar da área do triângulo
module GPU_Triangle_Area
    (
        input signed [64:0] C_AB,
        input signed [64:0] C_BC,
        input signed [64:0] C_CA,
        output signed [66:0] area
    );

        assign area = $signed({{2{C_AB[64]}},C_AB}) +
                      $signed({{2{C_BC[64]}},C_BC}) +
                      $signed({{2{C_CA[64]}},C_CA});

endmodule
