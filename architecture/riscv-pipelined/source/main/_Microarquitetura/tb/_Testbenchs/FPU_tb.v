module FPU_tb();

    reg [31:0] A;
    reg [31:0] B;
    reg [4:0] sel;

    wire [31:0] Result;

    integer erros = 0;

    FPU DUT 
        (
            .A(A),
            .B(B),
            .sel(sel),

            .Result(Result)
        );

    initial 
        begin
            // valores simples
            A = 32'h3F800000; // 1.0
            B = 32'h40000000; // 2.0

            // 0: A
            sel = 0; #1;
            if (Result != A) erros = erros + 1;

            // 1: B
            sel = 1; #1;
            if (Result != B) erros = erros + 1;

            // 2: ~A
            sel = 2; #1;
            if (Result != {~A[31], A[30:0]}) erros = erros + 1;

            // 3: ~B
            sel = 3; #1;
            if (Result != {~B[31], B[30:0]}) erros = erros + 1;

            // 4: A+B = 3.0
            sel = 4; #1;
            if (Result != 32'h40400000) erros = erros + 1;

            // 5: A-B = -1.0
            sel = 5; #1;
            if (Result != 32'hBF800000) erros = erros + 1;

            // 6: A*B = 2.0
            sel = 6; #1;
            if (Result != 32'h40000000) erros = erros + 1;

            // A < B → res3 = 1

            // 7: min → A
            sel = 7; #1;
            if (Result != A) erros = erros + 1;

            // 8: max → B
            sel = 8; #1;
            if (Result != B) erros = erros + 1;

            // 9: eq → 0
            sel = 9; #1;
            if (Result != 0) erros = erros + 1;

            // 10: lt → 1
            sel = 10; #1;
            if (Result != 1) erros = erros + 1;

            // 11: le → 1
            sel = 11; #1;
            if (Result != 1) erros = erros + 1;

            // 12 e 13 → A
            sel = 12; #1;
            if (Result != A) erros = erros + 1;

            sel = 13; #1;
            if (Result != A) erros = erros + 1;

            // 14 e 15 (só roda, sem checar)
            sel = 14; #1;
            sel = 15; #1;

            // resultado final
            if (erros == 0)
                $display("Sem erros");
            else
                $display("Quantdade de erros: %0d erros", erros);

            $stop;
        end

endmodule