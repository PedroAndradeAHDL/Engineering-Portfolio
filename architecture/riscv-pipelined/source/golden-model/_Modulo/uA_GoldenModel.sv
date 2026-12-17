module uA_GoldenModel
(
    input [31:0] instruction,
    input clk,

    output reg [31:0] WriteBack
);

    // banco de registro
    reg [31:0] registerX [0:31];
    reg [31:0] registerF [0:31];
    reg [7:0] DataMem [0:511];

    //geral:
    wire [6:0] op;
    wire [2:0] f3;
    wire [4:0] rs1;

    assign op = instruction [6:0];
    assign f3 = instruction [14:12];
    assign rs1 = instruction [19:15]; //A1 reg file

    //especifico:

    wire [4:0] rs2_SRB_Type;
    wire [4:0] rd_IR_Type;
    wire [6:0] f7_R_Type;
    wire [2:0] MemoryType;

    assign rs2_SRB_Type = instruction [24:20];    //A2 regfile
    assign rd_IR_Type = instruction [11:7];   //RD regfile
    assign f7_R_Type = instruction [31:25];
    assign MemoryType = instruction [11:9];


    //extend
    wire [24:0] inExtend;
    wire [31:0] imm_I_Type;
    wire [31:0] imm_S_Type;
    wire [31:0] imm_B_Type;
    wire [31:0] imm_U_Type_LUI;

    assign inExtend = instruction [31:7];

    assign imm_I_Type = {{20{inExtend[24]}}, inExtend[24:13]};
    assign imm_S_Type = {{20{inExtend[24]}}, inExtend[24:18], inExtend[4:0]};
    assign imm_B_Type = {{20{inExtend[24]}}, inExtend[0], inExtend[23:18], inExtend[4:1], 1'b0};
    assign imm_U_Type_LUI = {inExtend[24:5], 12'b0};



    always@(posedge clk)
        begin
            case(op)
                //lw
                7'b0000011: 
                    begin
                        case(f3)
                            //lb
                            3'b000:
                                begin 
                                    registerX[rd_IR_Type] = {{24{DataMem[registerX[rs1] + imm_I_Type][7]}}, DataMem[registerX[rs1] + imm_I_Type]};
                                    WriteBack = {{24{DataMem[registerX[rs1] + imm_I_Type][7]}}, DataMem[registerX[rs1] + imm_I_Type]};
                                end 
                            //lh
                            3'b001: 
                                begin
                                    registerX[rd_IR_Type] = {{16{DataMem[registerX[rs1] + imm_I_Type + 1][7]}}, DataMem[registerX[rs1] + imm_I_Type + 1], DataMem[registerX[rs1] + imm_I_Type]};
                                    WriteBack = {{16{DataMem[registerX[rs1] + imm_I_Type + 1][7]}}, DataMem[registerX[rs1] + imm_I_Type + 1], DataMem[registerX[rs1] + imm_I_Type]};
                                end
                            //lw
                            3'b010: 
                                begin
                                    registerX[rd_IR_Type] = {DataMem[registerX[rs1] + imm_I_Type + 3], DataMem[registerX[rs1] + imm_I_Type + 2], DataMem[registerX[rs1] + imm_I_Type + 1], DataMem[registerX[rs1] + imm_I_Type]};
                                    WriteBack = {DataMem[registerX[rs1] + imm_I_Type + 3], DataMem[registerX[rs1] + imm_I_Type + 2], DataMem[registerX[rs1] + imm_I_Type + 1], DataMem[registerX[rs1] + imm_I_Type]};
                                end
                            //lbu
                            3'b100: 
                                begin
                                    registerX[rd_IR_Type] = {24'b0, DataMem[registerX[rs1] + imm_I_Type]};
                                    WriteBack = {24'b0, DataMem[registerX[rs1] + imm_I_Type]};
                                end
                            //lhu
                            3'b101: 
                                begin
                                    registerX[rd_IR_Type] = {16'b0, DataMem[registerX[rs1] + imm_I_Type + 1], DataMem[registerX[rs1] + imm_I_Type]};
                                    WriteBack = {16'b0, DataMem[registerX[rs1] + imm_I_Type + 1], DataMem[registerX[rs1] + imm_I_Type]};
                                end
                        endcase
                    end
                //addi
                7'b0010011: 
                    begin
                        registerX[rd_IR_Type] = registerX[rs1] + imm_I_Type;
                        WriteBack = registerX[rs1] + imm_I_Type;
                    end
                //sw
                7'b0100011: 
                    begin
                        case(f3)
                            //sb
                            3'b000: DataMem[registerX[rs1] + imm_S_Type] = registerX[rs2_SRB_Type][7:0];
                            //sh
                            3'b001:
                                begin
                                    DataMem[registerX[rs1] + imm_S_Type] = registerX[rs2_SRB_Type][7:0];
                                    DataMem[(registerX[rs1] + imm_S_Type) + 1] = registerX[rs2_SRB_Type][15:8];
                                end
                            //sw
                            3'b010:
                                begin
                                    DataMem[registerX[rs1] + imm_S_Type] = registerX[rs2_SRB_Type][7:0];
                                    DataMem[(registerX[rs1] + imm_S_Type) + 1] = registerX[rs2_SRB_Type][15:8];
                                    DataMem[(registerX[rs1] + imm_S_Type) + 2] = registerX[rs2_SRB_Type][23:16];
                                    DataMem[(registerX[rs1] + imm_S_Type) + 3] = registerX[rs2_SRB_Type][31:24];
                                end
                        endcase
                    end
                //7'b1100011: nao precisa fazer validação do beq, so um print avisando
                //fsw
                7'b0100111:
                    begin
                        DataMem[registerF[rs1] + imm_S_Type] = registerF[rs2_SRB_Type][7:0];
                        DataMem[(registerF[rs1] + imm_S_Type) + 1] = registerF[rs2_SRB_Type][15:8];
                        DataMem[(registerF[rs1] + imm_S_Type) + 2] = registerF[rs2_SRB_Type][23:16];
                        DataMem[(registerF[rs1] + imm_S_Type) + 3] = registerF[rs2_SRB_Type][31:24];
                    end
                //lui
                7'b0110111:
                    begin
                        registerX[rd_IR_Type] = imm_U_Type_LUI;
                        WriteBack = imm_U_Type_LUI;
                    end
                //add, sub, and, or, xor, slt
                7'b0110011:
                    begin
                        case(f3)
                            //add
                            3'b000: 
                                begin
                                    registerX[rd_IR_Type] = registerX[rs1] + registerX[rs2_SRB_Type];
                                    WriteBack = registerX[rs1] + registerX[rs2_SRB_Type];
                                end
                            //sub
                            3'b001: 
                                begin
                                    registerX[rd_IR_Type] = registerX[rs1] - registerX[rs2_SRB_Type];
                                    WriteBack = registerX[rs1] - registerX[rs2_SRB_Type];
                                end
                            //and 
                            3'b010: 
                                begin
                                    registerX[rd_IR_Type] = registerX[rs1] & registerX[rs2_SRB_Type];
                                    WriteBack = registerX[rs1] & registerX[rs2_SRB_Type];
                                end
                            //or
                            3'b011: 
                                begin
                                    registerX[rd_IR_Type] = registerX[rs1] | registerX[rs2_SRB_Type];
                                    WriteBack = registerX[rs1] | registerX[rs2_SRB_Type];
                                end
                            //slt
                            3'b100: 
                                begin
                                    registerX[rd_IR_Type] = ($signed(registerX[rs1]) < $signed(registerX[rs2_SRB_Type])) ? 32'b1 : 32'b0;
                                    WriteBack = ($signed(registerX[rs1]) < $signed(registerX[rs2_SRB_Type])) ? 32'b1 : 32'b0;
                                end
                        endcase
                    end
//fcvt.s.w, fcvt.w.s, fmv.w.x, fadd.s, fmul.s
7'b1010011:
begin
    case(f7_R_Type)

        // fcvt.s.w
        7'b1101000:
        begin
            registerF[rd_IR_Type] <= int2fp_func(
                registerX[rs1]
            );

            WriteBack <= int2fp_func(
                registerX[rs1]
            );
        end

        // fcvt.w.s
        7'b1100000:
        begin
            registerX[rd_IR_Type] <= fp2int_func(
                registerF[rs1]
            );

            WriteBack <= fp2int_func(
                registerF[rs1]
            );
        end

        // fmv.w.x
        7'b1111000:
        begin
            registerF[rd_IR_Type] <= registerX[rs1];
            WriteBack <= registerX[rs1];
        end

        // fadd.s
        7'b0000000:
        begin
            registerF[rd_IR_Type] <= fp_add_func(
                registerF[rs1],
                registerF[rs2_SRB_Type]
            );

            WriteBack <= fp_add_func(
                registerF[rs1],
                registerF[rs2_SRB_Type]
            );
        end

        // fmul.s
        7'b0001000:
        begin
            registerF[rd_IR_Type] <= fp_mul_func(
                registerF[rs1],
                registerF[rs2_SRB_Type]
            );

            WriteBack <= fp_mul_func(
                registerF[rs1],
                registerF[rs2_SRB_Type]
            );
        end

        default:
        begin
            WriteBack <= 32'h0;
        end

    endcase
end
            endcase

            //hardwired 0
            registerX[0] = 32'b0;
            registerF[0] = 32'b0;
    end




function automatic [31:0] int2fp_func;
    input [31:0] A;

    reg [31:0] abs;
    reg sign;
    reg [22:0] mout;
    reg [7:0] eout;
    reg [7:0] num_zeros;

    begin

        abs = (A[31]) ? ((~A)+32'd1) : A;

        if(abs[30:0] == 0)
        begin
            eout = 0;
            mout = 0;
            sign = 0;
            num_zeros = 0;
        end
        else
        begin
            casez(abs[30:0])
                31'b1??????????????????????????????: num_zeros = 8'd0;
                31'b01?????????????????????????????: num_zeros = 8'd1;
                31'b001????????????????????????????: num_zeros = 8'd2;
                31'b0001???????????????????????????: num_zeros = 8'd3;
                31'b00001??????????????????????????: num_zeros = 8'd4;
                31'b000001?????????????????????????: num_zeros = 8'd5;
                31'b0000001????????????????????????: num_zeros = 8'd6;
                31'b00000001???????????????????????: num_zeros = 8'd7;
                31'b000000001??????????????????????: num_zeros = 8'd8;
                31'b0000000001?????????????????????: num_zeros = 8'd9;
                31'b00000000001????????????????????: num_zeros = 8'd10;
                31'b000000000001???????????????????: num_zeros = 8'd11;
                31'b0000000000001??????????????????: num_zeros = 8'd12;
                31'b00000000000001?????????????????: num_zeros = 8'd13;
                31'b000000000000001????????????????: num_zeros = 8'd14;
                31'b0000000000000001???????????????: num_zeros = 8'd15;
                31'b00000000000000001??????????????: num_zeros = 8'd16;
                31'b000000000000000001?????????????: num_zeros = 8'd17;
                31'b0000000000000000001????????????: num_zeros = 8'd18;
                31'b00000000000000000001???????????: num_zeros = 8'd19;
                31'b000000000000000000001??????????: num_zeros = 8'd20;
                31'b0000000000000000000001?????????: num_zeros = 8'd21;
                31'b00000000000000000000001????????: num_zeros = 8'd22;
                31'b000000000000000000000001???????: num_zeros = 8'd23;
                31'b0000000000000000000000001??????: num_zeros = 8'd24;
                31'b00000000000000000000000001?????: num_zeros = 8'd25;
                31'b000000000000000000000000001????: num_zeros = 8'd26;
                31'b0000000000000000000000000001???: num_zeros = 8'd27;
                31'b00000000000000000000000000001??: num_zeros = 8'd28;
                31'b000000000000000000000000000001?: num_zeros = 8'd29;
                31'b0000000000000000000000000000001: num_zeros = 8'd30;
                default: num_zeros = 8'd31;
            endcase

            mout = (abs[30:0] << num_zeros) >> 7;
            eout = 157 - num_zeros;
            sign = A[31];
        end

        int2fp_func = {sign,eout,mout};

    end
endfunction


function automatic [31:0] fp2int_func;
    input [31:0] A;

    reg [31:0] abs_int;
    reg [23:0] m;
    reg [7:0] e;

    begin

        m = {1'b1, A[22:0]};
        e = A[30:23];

        if (A[30:23] >= 127)
            abs_int = ((m << 7) >> (157 - e));
        else
            abs_int = 32'd0;

        fp2int_func =
            A[31] ?
            ((~abs_int) + 32'd1) :
            abs_int;

    end
endfunction


function automatic [31:0] fp_mul_func;
    input [31:0] iA;
    input [31:0] iB;

    reg A_s;
    reg [7:0] A_e;
    reg [22:0] A_f;

    reg B_s;
    reg [7:0] B_e;
    reg [22:0] B_f;

    reg oProd_s;

    reg [45:0] pre_prod_frac;
    reg [8:0] pre_prod_exp;

    reg [7:0] oProd_e;
    reg [22:0] oProd_f;

    reg underflow;

    begin

        A_s = iA[31];
        A_e = iA[30:23];
        A_f = {1'b1,iA[22:1]};

        B_s = iB[31];
        B_e = iB[30:23];
        B_f = {1'b1,iB[22:1]};

        oProd_s = A_s ^ B_s;

        pre_prod_frac = A_f * B_f;
        pre_prod_exp  = A_e + B_e;

        oProd_e =
            pre_prod_frac[45] ?
            (pre_prod_exp - 9'd126) :
            (pre_prod_exp - 9'd127);

        oProd_f =
            pre_prod_frac[45] ?
            pre_prod_frac[44:22] :
            pre_prod_frac[43:21];

        underflow = (pre_prod_exp < 9'h80);

        if (underflow)
            fp_mul_func = 32'b0;
        else if (B_e == 0)
            fp_mul_func = 32'b0;
        else if (A_e == 0)
            fp_mul_func = 32'b0;
        else
            fp_mul_func = {oProd_s,oProd_e,oProd_f};

    end
endfunction

function automatic [31:0] fp_add_func;
    input [31:0] a;
    input [31:0] b;

    reg        sign_a, sign_b;
    reg [7:0]  exp_a, exp_b, exp_r;
    reg [23:0] mant_a, mant_b;
    reg [24:0] mant_r;
    reg        sign_r;

    integer shift;
    integer i;

    begin

        sign_a = a[31];
        sign_b = b[31];

        exp_a = a[30:23];
        exp_b = b[30:23];

        mant_a = (exp_a == 0) ? 24'd0 : {1'b1, a[22:0]};
        mant_b = (exp_b == 0) ? 24'd0 : {1'b1, b[22:0]};

        // alinhamento

        if (exp_a > exp_b)
        begin
            shift  = exp_a - exp_b;
            mant_b = mant_b >> shift;
            exp_r  = exp_a;
        end
        else if (exp_b > exp_a)
        begin
            shift  = exp_b - exp_a;
            mant_a = mant_a >> shift;
            exp_r  = exp_b;
        end
        else
        begin
            exp_r = exp_a;
        end

        // soma/sub de mantissas

        if (sign_a == sign_b)
        begin
            mant_r = mant_a + mant_b;
            sign_r = sign_a;
        end
        else
        begin
            if (mant_a >= mant_b)
            begin
                mant_r = mant_a - mant_b;
                sign_r = sign_a;
            end
            else
            begin
                mant_r = mant_b - mant_a;
                sign_r = sign_b;
            end
        end

        // resultado zero

        if (mant_r == 0)
        begin
            fp_add_func = 32'd0;
        end
        else
        begin

            // overflow da mantissa

            if (mant_r[24])
            begin
                mant_r = mant_r >> 1;
                exp_r  = exp_r + 1;
            end
            else
            begin
                for(i = 0; i < 24; i = i + 1)
                begin
                    if ((mant_r[23] == 0) && (exp_r > 0))
                    begin
                        mant_r = mant_r << 1;
                        exp_r  = exp_r - 1;
                    end
                end
            end

            fp_add_func = {
                sign_r,
                exp_r,
                mant_r[22:0]
            };
        end

    end
endfunction

endmodule